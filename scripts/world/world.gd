extends Node
## Autoload "World": hält Inhalt und Zustand, lässt die Zeit vergehen.
## Alle Änderungen laufen über WorldRules / RumorSpread.

signal changed
## Neues Spiel: Kampf setzt Spieler zurück
signal game_reset
## Auftrag des lokalen Spielers hat sich geändert: status "started" oder "done"
signal quest_event(quest_id: String, status: String)
## Gegenstand gegessen: der Kampf (Host) heilt entsprechend
signal item_used(player_id: String, heal: int)
## Der Kampf (Host) kann Essen ablehnen, solange das Leben voll ist: Callable(player_id) -> bool
var can_heal := Callable()

## Spieler-ID des lokalen Spielers (Solo, und der Host im Koop). Die Welt selbst kennt viele Spieler.
const LOCAL_PLAYER_ID := "p1"

var content: WorldContent
var state := WorldState.new()
var extractor_mode := "llm"  # "llm" oder "rules" (Tests)
var play_log := PlayLog.new()
var save_enabled := false  # Tests (headless) fassen den echten Spielstand nicht an

var _clock := Timer.new()
var _follower := false
var _dirty := false
var _save_wait := 0.0
const SAVE_INTERVAL := 5.0


func _ready() -> void:
	content = WorldContent.load_default()
	extractor_mode = str(content.rules.get("extractor", "llm"))
	reset()
	save_enabled = DisplayServer.get_name() != "headless"
	if save_enabled:
		play_log.start()
		var saved := SaveGame.load_state()
		if saved != null:
			state = saved
			play_log.write("loaded save (%d events)" % state.events.size())
	Ecology.ensure(state, int(content.rules.get("day_ticks", 36)))
	add_child(_clock)
	_clock.timeout.connect(advance)
	_clock.start(float(content.rules.get("tick_seconds", 20)))


func reset() -> void:
	state = WorldState.new()
	# Im Spiel zufälliger Seed; in Tests bleibt er 1 (reproduzierbar)
	if DisplayServer.get_name() != "headless":
		state.seed = randi()
	state.set_initial_relations(content.rules.get("relations", {}))
	Ecology.ensure(state, int(content.rules.get("day_ticks", 36)))


## Spielstand löschen und von vorn beginnen (F10).
func new_game() -> void:
	_dirty = false
	if save_enabled:
		SaveGame.delete()
	reset()
	play_log.write("new game")
	game_reset.emit()
	changed.emit()


## Ein Takt: Gerüchte wandern einen Schritt.
## Tageszeit in Stunden (0..24): ein Tag dauert "day_ticks" Takte; Start 9 Uhr. Fließend zwischen den Takten.
func hour() -> float:
	var tick_len := float(content.rules.get("tick_seconds", 20))
	var fraction := clampf(1.0 - _clock.time_left / tick_len, 0.0, 1.0) if _clock.is_inside_tree() and not _clock.is_stopped() else 0.0
	return fmod(9.0 + (float(state.tick) + fraction) * 24.0 / float(content.rules.get("day_ticks", 36)), 24.0)


func advance() -> void:
	if _follower:
		return
	var before := state.events.size()
	RumorSpread.tick(state, content)
	_report(before)
	changed.emit()  # Natur wächst jeden Takt (Darstellung liest state.flora)


## Einziger Eingang für Änderungen durch Spieler (später: Befehle übers Netz).
## cmd = {"cmd": "<name>", ...}; Rückgabe = Ergebnis als Dictionary (z. B. {"line": "..."} beim Zuruf).
## Der Absender (player_id) kommt vom Aufrufer, nie aus dem Befehl selbst.
func apply(player_id: String, cmd: Dictionary) -> Dictionary:
	match str(cmd.get("cmd", "")):
		"tell":
			player_tells(player_id, str(cmd["npc"]), cmd["claim"])
		"learn_name":
			learn_player_name(player_id, str(cmd["npc"]), str(cmd["name"]))
		"begin_encounter":
			begin_encounter(player_id, str(cmd["npc"]))
		"note_said":
			note_said(player_id, str(cmd["npc"]), str(cmd["said"]))
		"trade":
			return trade(player_id, str(cmd["npc"]), str(cmd["deal"]), str(cmd["item"]), int(cmd["quantity"]), int(cmd.get("discount", 0)))
		"give":
			return give(player_id, str(cmd["to"]), str(cmd["item"]), int(cmd["quantity"]))
		"gift":
			return gift(player_id, str(cmd["npc"]), str(cmd["item"]), int(cmd["quantity"]))
		"use":
			return use(player_id, str(cmd["item"]))
		"promise":
			var before := state.events.size()
			var made := PromiseRules.make(state, content, player_id, str(cmd["npc"]), str(cmd["item"]), int(cmd["quantity"]))
			_report(before)
			return {"ok": made}
		"bark":
			return {"line": bark(player_id, str(cmd["npc"]))}
		_:
			push_warning("World.apply: unknown command " + str(cmd.get("cmd", "")))
	return {}


## Der Spieler erzählt "npc" etwas (bereits geprüft).
func player_tells(player_id: String, npc: String, claim: Dictionary) -> void:
	var before := state.events.size()
	var id := WorldRules.claim_id(state, claim["subject"], claim["predicate"], claim["negated"], player_id)
	WorldRules.tell(state, content, npc, player_id, id, player_id)
	_report(before)


func learn_player_name(player_id: String, npc: String, player_name: String) -> void:
	var before := state.events.size()
	WorldRules.learn_name(state, npc, player_id, player_name)
	_report(before)



func begin_encounter(player_id: String, npc: String) -> void:
	var before := state.events.size()
	WorldRules.begin_encounter(state, npc, player_id)
	_report(before)
	save()


func note_said(player_id: String, npc: String, said: String) -> void:
	WorldRules.note_encounter(state, npc, player_id, said)
	save()


## Zuruf im Vorbeigehen; leer, wenn der NPC nichts zu sagen hat.
func bark(player_id: String, npc: String) -> String:
	var chosen := NpcView.bark(state, content, npc, player_id)
	if chosen.is_empty():
		return ""
	if chosen.has("claim"):
		WorldRules.mark_mentioned(state, npc, chosen["claim"])
		save()
	play_log.write(PlayLog.BARK + "%s %s" % [npc, chosen["key"]])
	return content.variant(chosen["key"], state.tick, chosen["values"])


## Speichern wird gebündelt: höchstens alle SAVE_INTERVAL Sekunden und beim Beenden.
func save() -> void:
	if save_enabled:
		_dirty = true


func flush_save() -> void:
	if save_enabled and _dirty:
		_dirty = false
		SaveGame.save(state)


func _process(delta: float) -> void:
	_save_wait += delta
	if _save_wait >= SAVE_INTERVAL:
		_save_wait = 0.0
		flush_save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		flush_save()


## Neue Ereignisse protokollieren, speichern und melden.
func _report(first_new: int) -> void:
	_check_quests()
	if state.events.size() == first_new:
		return
	for event: Dictionary in state.events.slice(first_new):
		play_log.write(PlayLog.EVENT + "%s %s -> %s %s %s" % [event["type"], event["actor"], event["target"], event["claim"], event["data"]])
		if event["type"] == "quest_started" and event["actor"] == Net.local_player_id():
			quest_event.emit(event["data"]["quest"], "started")
	save()
	changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F9 and OS.is_debug_build():  # Zeit vorspulen (nur Entwickler-Builds)
		advance()


## Client im Koop: Zustand kommt vom Host (Schnappschuss), keine eigene Zeit, kein Speichern.
func set_follower(follower: bool) -> void:
	_follower = follower
	if follower:
		save_enabled = false
		_clock.stop()
	else:
		save_enabled = DisplayServer.get_name() != "headless"
		_clock.start(float(content.rules.get("tick_seconds", 20)))


func apply_snapshot(data: Dictionary) -> void:
	var restored := WorldState.from_dict(data)
	if restored == null:
		return
	var me := Net.local_player_id()
	var old: Dictionary = state.quests.get(me, {})
	state = restored
	for quest_id: String in state.quests.get(me, {}):
		var now := str(state.quests[me][quest_id]["status"])
		var was := str(old.get(quest_id, {}).get("status", ""))
		if now != was:
			quest_event.emit(quest_id, "done" if now == QuestRules.DONE else "started")
	changed.emit()


## Auftragstext für den Prompt von "npc" (nimmt angebotene Aufträge an, bedankt einmalig).
func quest_text(player_id: String, npc: String) -> String:
	var before := state.events.size()
	var text := QuestRules.prompt_text(state, content, npc, player_id)
	_report(before)
	return text


func _check_quests() -> void:
	for done: Dictionary in QuestRules.update_all(state, content):
		if done["player"] == Net.local_player_id():
			quest_event.emit(done["quest"], "done")


## Kauf/Verkauf mit einem NPC ("buy" oder "sell"). Gibt das Ergebnis von TradeRules zurück.
func trade(player_id: String, npc: String, deal: String, item: String, quantity: int, discount := 0) -> Dictionary:
	var before := state.events.size()
	var result: Dictionary
	match deal:
		"buy":
			result = TradeRules.buy(state, content, player_id, npc, item, quantity, discount)
		"sell":
			result = TradeRules.sell(state, content, player_id, npc, item, quantity)
		_:
			result = {"ok": false, "reason": "invalid"}
	_report(before)
	return result


## Spieler gibt einem anderen Spieler etwas ("coins" oder Gegenstand).
func give(from_id: String, to_id: String, item: String, quantity: int) -> Dictionary:
	var before := state.events.size()
	var result := TradeRules.give(state, content, from_id, to_id, item, quantity)
	_report(before)
	return result


## Geschenk an einen NPC (hebt seine Wertschätzung).
func gift(player_id: String, npc: String, item: String, quantity: int) -> Dictionary:
	var before := state.events.size()
	var result := TradeRules.gift(state, content, player_id, npc, item, quantity)
	_report(before)
	return result


## Spieler isst etwas (Brot, Fisch): Gegenstand weg, Heilung über das Signal.
func use(player_id: String, item: String) -> Dictionary:
	if can_heal.is_valid() and not can_heal.call(player_id):
		return {"ok": false, "reason": "full_health"}
	var before := state.events.size()
	var result := TradeRules.use(state, content, player_id, item)
	_report(before)
	if result["ok"]:
		item_used.emit(player_id, int(result["heal"]))
	return result


## Münzen als Beute oder Belohnung (z. B. Kampf); meldet die Änderung.
func reward_coins(player_id: String, amount: int, reason: String) -> void:
	var before := state.events.size()
	TradeRules.add_coins(state, content, player_id, amount)
	state.add_event("loot", player_id, "", "", -1, {"coins": amount, "reason": reason})
	_report(before)
