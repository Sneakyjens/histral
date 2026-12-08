extends Node
## Autoload "World": hält Inhalt und Zustand, lässt die Zeit vergehen.
## Alle Änderungen laufen über WorldRules / RumorSpread.

signal changed

const PLAYER_ID := "p1"

var content: WorldContent
var state := WorldState.new()
var extractor_mode := "llm"  # "llm" oder "rules" (Tests)
var play_log := PlayLog.new()
var save_enabled := false  # Tests (headless) fassen den echten Spielstand nicht an

var _clock := Timer.new()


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
	add_child(_clock)
	_clock.timeout.connect(advance)
	_clock.start(float(content.rules.get("tick_seconds", 20)))


func reset() -> void:
	state = WorldState.new()
	state.set_initial_relations(content.rules.get("relations", {}))


## Spielstand löschen und von vorn beginnen (F10).
func new_game() -> void:
	if save_enabled:
		SaveGame.delete()
	reset()
	play_log.write("new game")
	changed.emit()


## Ein Takt: Gerüchte wandern einen Schritt.
func advance() -> void:
	var before := state.events.size()
	RumorSpread.tick(state, content)
	_report(before)


## Der Spieler erzählt "npc" etwas (bereits geprüft).
func player_tells(npc: String, claim: Dictionary) -> void:
	var before := state.events.size()
	var id := WorldRules.claim_id(state, claim["subject"], claim["predicate"], claim["negated"], PLAYER_ID)
	WorldRules.tell(state, content, npc, PLAYER_ID, id, PLAYER_ID)
	_report(before)


func learn_player_name(npc: String, player_name: String) -> void:
	var before := state.events.size()
	WorldRules.learn_name(state, npc, PLAYER_ID, player_name)
	if state.events.size() > before:
		save()


func begin_encounter(npc: String) -> void:
	WorldRules.begin_encounter(state, npc, PLAYER_ID)
	save()


func note_said(npc: String, said: String) -> void:
	WorldRules.note_encounter(state, npc, PLAYER_ID, said)
	save()


## Zuruf im Vorbeigehen; leer, wenn der NPC nichts zu sagen hat.
func bark(npc: String) -> String:
	var chosen := NpcView.bark(state, content, npc, PLAYER_ID)
	if chosen.is_empty():
		return ""
	if chosen.has("claim"):
		WorldRules.mark_mentioned(state, npc, chosen["claim"])
		save()
	play_log.write(PlayLog.BARK + "%s %s" % [npc, chosen["key"]])
	return content.variant(chosen["key"], state.tick, chosen["values"])


func save() -> void:
	if save_enabled:
		SaveGame.save(state)


## Neue Ereignisse protokollieren, speichern und melden.
func _report(first_new: int) -> void:
	if state.events.size() == first_new:
		return
	for event: Dictionary in state.events.slice(first_new):
		play_log.write(PlayLog.EVENT + "%s %s -> %s %s %s" % [event["type"], event["actor"], event["target"], event["claim"], event["data"]])
	save()
	changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F9:  # Zeit vorspulen (zum Testen)
		advance()
	elif key.keycode == KEY_F10:  # neues Spiel
		new_game()
