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
## Mit Kräutern versorgt: der Kampf (Host) heilt die Person
signal tended(healer: String, patient: String, heal: int)
## Der Kampf (Host) sucht den nächsten Verletzten in Reichweite: Callable(player_id) -> Kennung oder ""
var find_patient := Callable()
## Der Kampf (Host) kann Essen ablehnen, solange das Leben voll ist: Callable(player_id) -> bool
var can_heal := Callable()

## Der Kampf (Host) weiß, wer am Boden liegt: Callable(player_id) -> bool
var is_down := Callable()

## Spieler-ID des lokalen Spielers (Solo, und der Host im Koop). Die Welt selbst kennt viele Spieler.
const LOCAL_PLAYER_ID := "p1"

const Firewood := preload("res://scripts/world/firewood.gd")
const Fieldwork := preload("res://scripts/world/fieldwork.gd")
var content: WorldContent
var state := WorldState.new()
var extractor_mode := "llm"  # "llm" oder "rules" (Tests)
var play_log := PlayLog.new()
var save_path := SaveGame.DEFAULT_PATH
var save_enabled := false  # Tests (headless) fassen den echten Spielstand nicht an

var _clock := Timer.new()
var _follower := false
var _solo_state: WorldState
var _in_menu := false
var _dirty := false
var _save_wait := 0.0
const SAVE_INTERVAL := 5.0


func _ready() -> void:
	content = WorldContent.load_default()
	extractor_mode = str(content.rules.get("extractor", "llm"))
	reset()
	save_enabled = DisplayServer.get_name() != "headless" and not AI.preview
	if save_enabled:
		play_log.start()
		var saved := SaveGame.load_state()
		if saved != null:
			state = saved
			WorldRules.reconcile_memory(state)
			play_log.write("loaded save (%d events)" % state.events.size())
	Ecology.ensure(state, int(content.rules.get("day_ticks", 36)))
	add_child(_clock)
	_clock.timeout.connect(advance)
	_clock.start(float(content.rules.get("tick_seconds", 20)))


func set_in_menu(active: bool) -> void:
	_in_menu = active
	_clock.paused = active


func reset() -> void:
	var previous := int(state.facts.get("harvest",-1))
	state = WorldState.new()
	# Im Spiel zufälliger Seed; in Tests bleibt er 1 (reproduzierbar)
	if _is_live():
		state.seed = randi()
	state.set_initial_relations(content.rules.get("relations", {}))
	Ecology.ensure(state, int(content.rules.get("day_ticks", 36)))
	WorldEvents.opening(state, content)
	if _is_live():
		WorldEvents.harvest(state,content,previous)


## Echtes Spiel oder Server. Tests und Bildläufe bleiben reproduzierbar.
func _is_live() -> bool:
	return (DisplayServer.get_name() != "headless" or ServerArgs.active()) and not AI.preview


## Eigener Server: eigener Spielstand mit Sicherungen, getrennt vom Solo-Tal.
## Falsch, wenn eine vorhandene Datei unlesbar ist. Dann lieber nicht starten als sie überschreiben.
func open_server_world(path: String) -> bool:
	save_path = path
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if FileAccess.file_exists(path):
		var saved := SaveGame.load_state(path)
		if saved == null:
			return false
		state = saved
		WorldRules.reconcile_memory(state)
		SaveGame.backup(path)
	else:
		reset()
	state.players = {}  # wer beim letzten Beenden da war, steht im Verzeichnis
	Ecology.ensure(state, int(content.rules.get("day_ticks", 36)))
	save_enabled = true
	save()
	flush_save()
	var hourly := Timer.new()
	add_child(hourly)
	hourly.timeout.connect(func() -> void: SaveGame.backup(save_path))
	hourly.start(3600.0)
	return true


## Ein Gast betritt das Tal. Liefert, was von ihm gespeichert ist.
func character_joined(id: String, display_name: String) -> Dictionary:
	if not state.roster.has(id):
		state.roster[id] = {}
		# Neue begegnen dem Dorf wie jeder Neuankömmling
		var first: Dictionary = content.rules.get("relations", {})
		for npc: String in first:
			if first[npc].has(LOCAL_PLAYER_ID):
				for key: String in first[npc][LOCAL_PLAYER_ID]:
					state.set_relation(npc, id, key, int(first[npc][LOCAL_PLAYER_ID][key]))
	var record: Dictionary = state.roster[id]
	record["name"] = display_name
	record["seen"] = state.tick
	save()
	return record


func character_left(id: String) -> void:
	if state.roster.has(id):
		state.roster[id].merge(state.players.get(id, {}), true)
		state.roster[id]["seen"] = state.tick
	state.players.erase(id)
	save()


## Neue Welt ab dem ersten Takt.
func new_game() -> void:
	if _follower:
		return
	reset()
	_clock.start()
	save()
	flush_save()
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
	if _follower or _in_menu:
		return
	var before := state.events.size()
	RumorSpread.tick(state, content)
	Winter.tick(state, content, _present())
	_report(before)
	changed.emit()  # Natur wächst jeden Takt (Darstellung liest state.flora)


## Einziger Eingang für Änderungen durch Spieler (später: Befehle übers Netz).
## cmd = {"cmd": "<name>", ...}; Rückgabe = Ergebnis als Dictionary (z. B. {"line": "..."} beim Zuruf).
## Der Absender (player_id) kommt vom Aufrufer, nie aus dem Befehl selbst.
func apply(player_id: String, cmd: Dictionary) -> Dictionary:
	match str(cmd.get("cmd", "")):
		"gather":
			if _follower or _in_menu or not cmd.get("tree") is int:
				return {"ok":false}
			var before := state.events.size()
			if not Firewood.gather(state,content,player_id,_position_of(player_id),cmd.tree):
				return {"ok":false}
			_report(before)
			return {"ok":true}
		"build":
			if _follower or _in_menu:
				return {"ok": false}
			var before := state.events.size()
			var given := Projects.give(state, content, player_id, str(cmd.get("project", "")), _position_of(player_id))
			_report(before)
			return {"ok": given}
		"winter_gift":
			if _follower or _in_menu:
				return {"ok": false}
			var before := state.events.size()
			var given := Winter.give(state, content, player_id, _position_of(player_id), _name_of(player_id), str(cmd.get("item", "")))
			_report(before)
			return {"ok": given}
		"draw_water":
			if _follower or _in_menu:
				return {}
			var before := state.events.size()
			var key := player_id+":well"
			state.facts[key] = int(state.facts.get(key,0))+1
			var witnesses := []
			for npc in get_tree().get_nodes_in_group("npcs"):
				if npc is StaticBody3D and npc.global_position.distance_to(Terrain3D.WELL) < 3:
					witnesses.append(npc.npc_id())
					state.facts[player_id+":well:"+npc.npc_id()] = state.tick
			if state.facts.get(key+":tick",-1) != state.tick:
				state.facts[key+":tick"] = state.tick
				state.add_event("draw_water",player_id,"well","",-1,{"witnesses":witnesses})
				_report(before)
			else:
				save()
				changed.emit()
			return {"ok":true}
		"work":
			var before := state.events.size()
			var station := str(cmd.get("station",""))
			var task := str(cmd.get("task",""))
			var result: Dictionary
			if task.is_empty():
				result = _work(player_id,station)
			else:
				if _follower or _in_menu:
					return {"ok":false,"text":"Wait for the village."}
				result = Fieldwork.perform(state,content,player_id,station,task,str(cmd.get("site","")))
			if state.events.size() > before:
				_report(before)
			return result
		"check_scales":
			var key := player_id + ":scales"
			if not state.facts.has(key):
				state.facts[key] = true
				var before := state.events.size()
				state.add_event("inspected", player_id, "bram", "", -1, {"text": WorldRules.scale_clue(state)})
				_report(before)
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
		"tend":
			return tend(player_id)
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


## Wer gerade im Tal ist. Auf einem eigenen Server kann das niemand sein.
func _present() -> Array:
	if Net.is_online():
		return Net.players.values().map(func(entry: Dictionary) -> String: return entry["id"])
	return [] if ServerArgs.active() else [LOCAL_PLAYER_ID]


func _name_of(player_id: String) -> String:
	return str(state.roster[player_id]["name"]) if state.roster.has(player_id) else Net.local_name


## Der Entwickler ruft den Winter aus: F7 in Entwickler-Builds, auf dem Server eine Datei neben dem Spielstand.
## Kein Befehl für Spieler, deshalb nicht in apply().
func start_winter() -> bool:
	if _follower or _in_menu:
		return false
	var before := state.events.size()
	if not Winter.start(state, content, _present()):
		return false
	_report(before)
	return true


## Der Server hat keine Tastatur: Eine leere Datei "<Welt>.winter" ruft den Winter einmal aus.
func _watch_for_winter() -> void:
	var note := save_path.get_basename() + ".winter"
	if not FileAccess.file_exists(note):
		return
	if DirAccess.remove_absolute(note) != OK:
		return  # sonst würde dieselbe Datei später noch einmal gelten
	print("Winter announced." if start_winter() else "Winter not announced: nobody is in the valley, or it already came.")


## Wo diese Person gerade steht; unendlich weit weg, wenn sie nicht da ist
func _position_of(player_id: String) -> Vector3:
	if player_id == Net.local_player_id():
		var player := get_tree().get_first_node_in_group("player") as Node3D
		return player.global_position if player != null else Vector3.INF
	var sync := get_tree().get_first_node_in_group("player_sync") as PlayerSync
	var poses := sync.remote_poses() if sync else {}
	return poses[player_id].pos if poses.has(player_id) else Vector3.INF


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
		for id: String in state.players:
			if state.roster.has(id):
				state.roster[id].merge(state.players[id], true)  # auch nach einem Absturz am alten Ort
		_dirty = not SaveGame.save(state, save_path)
		if _dirty:
			push_warning("Could not save the valley. Will retry.")


func _process(delta: float) -> void:
	_save_wait += delta
	if _save_wait >= SAVE_INTERVAL:
		_save_wait = 0.0
		if ServerArgs.active():
			_watch_for_winter()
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
	if key.keycode == KEY_F7 and OS.is_debug_build():
		start_winter()


## Client im Koop: Zustand kommt vom Host (Schnappschuss), keine eigene Zeit, kein Speichern.
func set_follower(follower: bool) -> void:
	if follower == _follower:
		return
	_follower = follower
	if follower:
		flush_save()
		_solo_state = state
		state = WorldState.new()
		save_enabled = false
		_clock.stop()
	else:
		state = _solo_state
		_solo_state = null
		save_enabled = DisplayServer.get_name() != "headless" and not AI.preview
		_clock.start(float(content.rules.get("tick_seconds", 20)))
		changed.emit()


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


## Bestätigter Tausch zweier Spieler (nur aus Social, nie direkt vom Client).
func swap(a: String, b: String, from_a: Dictionary, from_b: Dictionary) -> Dictionary:
	var before := state.events.size()
	var result := TradeRules.swap(state, content, a, b, from_a, from_b)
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


## Ein Bündel Kräuter für die nächste verletzte Person, sonst für sich selbst.
func tend(player_id: String) -> Dictionary:
	if _follower or _in_menu or not find_patient.is_valid():
		return {"ok": false, "reason": "invalid"}
	if TradeRules.count(state, content, player_id, "herbs") < 1:
		return {"ok": false, "reason": "no_items"}
	var patient: String = find_patient.call(player_id)
	if patient.is_empty():
		return {"ok": false, "reason": "nobody_hurt"}
	var before := state.events.size()
	var heal := Skills.effect(state, content, player_id, "healing", "tend")
	var items: Dictionary = TradeRules.wallet(state, content, player_id)["items"]
	items["herbs"] = int(items["herbs"]) - 1
	if items["herbs"] == 0:
		items.erase("herbs")
	state.add_event("tend", player_id, patient, "", -1, {"heal": heal, "self": patient == player_id})
	tended.emit(player_id, patient, heal)
	_report(before)
	return {"ok": true, "reason": ""}


## Jemandem aufgeholfen: Ein Bündel Kräuter wird verbraucht, falls da. Gibt das zusätzliche Leben zurück.
func note_revive(helper: String, patient: String, health: int) -> int:
	if _follower:
		return 0
	var before := state.events.size()
	var items: Dictionary = TradeRules.wallet(state, content, helper)["items"]
	var extra := 0
	if int(items.get("herbs", 0)) > 0:
		extra = Skills.effect(state, content, helper, "healing", "tend")
		items["herbs"] = int(items["herbs"]) - 1
		if items["herbs"] == 0:
			items.erase("herbs")
	state.add_event("revive", helper, patient, "", -1, {"heal": health + extra, "herbs": extra > 0})
	_report(before)
	return extra


## Wer beim Kampf mitgeholfen hat, lernt auch daraus.
func note_assist(player_id: String) -> void:
	var before := state.events.size()
	state.add_event("assist", player_id, "", "", -1, {"reason": "kill"})
	_report(before)


## Der Leitwolf ist gefallen: Das Rudel zieht weg, der Hof atmet auf, das Dorf weiß, wer es war.
func pack_broken(pack: int, leader: String, helpers: Array) -> void:
	if _follower or helpers.is_empty():
		return
	var before := state.events.size()
	Fauna.pack_broken(state, content, pack, leader, helpers)
	_report(before)


## Münzen als Beute oder Belohnung (z. B. Kampf); meldet die Änderung.
func reward_coins(player_id: String, amount: int, reason: String) -> void:
	var before := state.events.size()
	TradeRules.add_coins(state, content, player_id, amount)
	state.add_event("loot", player_id, "", "", -1, {"coins": amount, "reason": reason})
	_report(before)


const LEDGER := "Mira’s delivery appears twice. The second weight is lower. The space for a witness is blank."


func _work(who: String, station: String) -> Dictionary:
	var line := ""
	var extra := 0
	match station:
		"Dairy":
			return {"ok": true, "text": Road.board(state, content)}
		"Mill":
			var key := who + ":ledger"
			if state.facts.has(key):
				return {"ok": true, "text": LEDGER}
			state.facts[key] = true
			line = LEDGER
		"Inn":
			if TradeRules.count(state, content, who, "grain") < 1:
				return {"ok": false, "text": "You need a sack of grain. Ask Bram outside the mill."}
			var items: Dictionary = TradeRules.wallet(state, content, who)["items"]
			items["grain"] -= 1
			if items["grain"] == 0:
				items.erase("grain")
			extra = Skills.extra(state, content, who, "baking", "work")
			items["bread"] = int(items.get("bread", 0)) + 1 + extra
			line = "You baked a loaf with one sack of grain. Eat it with Q, or take it to someone who needs it."
			if extra > 0:
				line = "You baked two loaves with one sack of grain. Your practice pays off."
		"Herbs":
			var key := who + ":herb_tick"
			var duration := int(content.rules.get("day_ticks", 36))
			if state.tick - int(state.facts.get(key, -duration)) < duration:
				return {"ok": false, "text": "The next bundle is still drying. Come back a day after your last visit."}
			state.facts[key] = state.tick
			var items: Dictionary = TradeRules.wallet(state, content, who)["items"]
			items["herbs"] = int(items.get("herbs", 0)) + 1
			line = "You take the bundle Elda left for travellers. Give it to a sick neighbour to help them recover."
		_:
			return {"ok": false, "text": ""}
	state.add_event("work", who, station, "", -1, {"text": line, "quantity": 1 + extra} if extra > 0 else {"text": line})
	return {"ok": true, "text": line}


## Höchstens ein Treffen pro Spieltag. "draft" ist ein Vorschlag des Modells für genau dieses Thema.
func well_meeting(draft := {}) -> bool:
	if _follower or _in_menu:
		return false
	var plans := preload("res://scripts/world/resident_plans.gd")
	var topic := plans.well_topic(state,content)
	if topic.is_empty():
		return false
	var exchange: Array = topic.lines
	if plans.same_topic(draft.get("topic",{}),topic):
		var words := plans.well_words(state,content,topic,draft.get("words",{}))
		if not words.is_empty():
			exchange = words
	var seq := state.add_event("well_talk","elda","mira","",topic.cause,{"exchange":exchange})
	state.facts["well:conversation"] = seq
	_report(seq)
	return true


## Eldas Entschluss nach dem Brunnengespräch. Geprüft wird der Bestand von jetzt.
func well_outcome(talk: int,action: String) -> bool:
	if _follower or _in_menu:
		return false
	var before := state.events.size()
	if not preload("res://scripts/world/bakery.gd").decide_after_talk(state,content,talk,action):
		return false
	_report(before)
	return true


## Tess bricht auf oder kommt an. Die Wege läuft der ResidentDirector.
func road_step(leaving: bool) -> void:
	if _follower or _in_menu:
		return
	var before := state.events.size()
	if leaving:
		Road.leave(state, content)
	else:
		Road.arrive(state, content)
	_report(before)
	if state.events.size() == before:
		save()
		changed.emit()


func herb_return() -> void:
	if _follower or _in_menu:
		return
	var before := state.events.size()
	preload("res://scripts/world/resident_plans.gd").record_return(state,content)
	if state.events.size()>before:
		_report(before)


func resident_arrived(id: String) -> bool:
	if _follower or _in_menu:
		return false
	var before := state.events.size()
	if not preload("res://scripts/world/resident_plans.gd").deliver(state,content,id):
		return false
	_report(before)
	return true


func reshape(plan: Dictionary) -> bool:
	var land := preload("res://scripts/world/land_changes.gd")
	if _follower or _in_menu or not land.valid(plan):
		return false
	for group in ["player","remote_avatar"]:
		for avatar in get_tree().get_nodes_in_group(group):
			if avatar is Node3D and Vector2(avatar.global_position.x,avatar.global_position.z).distance_to(land.SITES[plan.site]) < 14:
				return false
	var before := state.events.size()
	if not land.apply(state,plan):
		return false
	_report(before)
	return true


func adopt_pact(rule: Dictionary, cause: int) -> bool:
	if _follower or _in_menu:
		return false
	var before := state.events.size()
	if not preload("res://scripts/world/village_pacts.gd").adopt(state,content,rule,cause):
		return false
	_report(before)
	return true


func explore_positions(positions: Dictionary) -> void:
	if _follower or _in_menu:
		return
	var before := state.events.size()
	for who: String in positions:
		Skills.explore(state, content, who, positions[who])
	if state.events.size() > before:
		_report(before)


func survey_positions(positions: Dictionary) -> void:
	if _follower or _in_menu or state.landforms.is_empty():
		return
	var before := state.events.size()
	for who in positions:
		Fieldwork.survey(state,who,positions[who])
	if state.events.size() > before:
		_report(before)


func bakery_arrived(stop: String) -> void:
	if _follower or _in_menu:
		return
	var before := state.events.size()
	preload("res://scripts/world/bakery.gd").arrive(state,content,stop)
	if state.events.size() != before:
		_report(before)


func bakery_decision(action: String) -> void:
	if _follower or _in_menu:
		return
	var before := state.events.size()
	if preload("res://scripts/world/bakery.gd").decide(state,content,action):
		_report(before)
