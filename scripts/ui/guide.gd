class_name Guide
extends Control
## Geführter Einstieg und Auftragsliste im Bild. Die Hinweisstufe wird aus dem Weltzustand abgeleitet
## (Begegnungen, gesagte Sätze, erzählte Gerüchte), braucht also keinen eigenen Speicher
## und beginnt bei "Neues Spiel" von selbst von vorn.

var _heard := HudLabel.new(UiTheme.BODY, UiTheme.CHALK, HORIZONTAL_ALIGNMENT_LEFT, 560)
var _seen := 0
var _exchange := {}
var _seconds := 0.0
var _speaker: Node3D
var _voice_id := -1

const CARDS := 2  # mehr steht in der Chronik
var _hint := HudLabel.new(UiTheme.BODY, UiTheme.CHALK, HORIZONTAL_ALIGNMENT_CENTER, 600)
var _quests := HudLabel.new(UiTheme.BODY, UiTheme.CHALK, HORIZONTAL_ALIGNMENT_LEFT, 250)
var _action := ""
var _chronicle_opened := false
var _hint_age := 0.0
var _last_hint := ""
var _last_stage := -1
var _elapsed := 0.0
var _was_indoors := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_heard)
	_heard.signed = true
	_heard.add_to_group("hud_calm")
	_heard.place(Control.PRESET_CENTER_BOTTOM,Vector2(0,134))
	_seen = World.state.events.size()
	World.changed.connect(_overhear)
	World.game_reset.connect(_silence)
	add_child(_hint)
	_hint.place(Control.PRESET_CENTER_BOTTOM, Vector2(0, 65))
	_hint.auto_visible = false
	_hint.add_to_group("hud_calm")
	_quests.signed = true
	_quests.add_to_group("hud_calm")
	add_child(_quests)
	_quests.place(Control.PRESET_TOP_RIGHT, Vector2(24, 24))
	World.changed.connect(_refresh)
	World.game_reset.connect(func() -> void: _chronicle_opened = false)
	_refresh()


func _process(delta: float) -> void:
	# Entscheidend ist die offene Chronik. J allein öffnet sie im Gespräch nicht.
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	if not _chronicle_opened and journal != null and journal.visible and journal.get_meta("journal",true):
		_chronicle_opened = true
		_refresh()
	if not _exchange.is_empty():
		_listen(delta)
	_elapsed += delta
	var avatar := get_tree().get_first_node_in_group("player") as Node3D
	var inside: bool = avatar != null and avatar.indoors
	var action := _nearby_action(avatar)
	if _elapsed >= 0.5 or inside or _was_indoors or action != _action:
		_action = action
		_was_indoors = inside
		_elapsed = 0.0
		var stage := _stage()
		var line := "[E] " + action if not action.is_empty() else hint_text()
		if stage != _last_stage or line != _last_hint:
			_hint_age = 0.0
			_last_stage = stage
			_last_hint = line
		_hint.text = line
		var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		var chat := get_tree().get_first_node_in_group("chat_panel") as ChatPanel
		var free := (box == null or not box.is_open) and (journal == null or not journal.visible) and (chat == null or not chat.is_typing()) and not RevivePrompt.showing(get_tree())
		if free:
			_hint_age += delta if inside else 0.5
		var wood := get_tree().get_first_node_in_group("firewood")
		_hint.visible = free and not _hint.text.is_empty() and (not action.is_empty() or (wood!=null and wood.target>=0) or stage == 0 or inside or _hint_age < 14.0)


func _refresh() -> void:
	_hint.text = hint_text()
	var lines := PackedStringArray()
	var me := Net.local_player_id()
	lines.append_array(SituationRules.tracker_lines(World.state, World.content))
	for quest_id: String in World.state.quests.get(me, {}):
		if World.state.quests[me][quest_id]["status"] == QuestRules.ACTIVE and World.content.quests.has(quest_id):
			lines.append("%s: %s" % [World.content.quests[quest_id]["title"], World.content.quests[quest_id]["summary"]])
	var cards := PackedStringArray()
	for line in lines.slice(0, CARDS):
		cards.append("# " + line.trim_prefix("• ").replace(": ", "\n"))
	if lines.size() > CARDS:
		cards.append("[J] %d more in the journal" % (lines.size() - CARDS))
	_quests.text = "\n".join(cards)


## Was E gerade tut, sagen die Dinge und Personen selbst (Gruppe "actions")
func _nearby_action(player: Node3D) -> String:
	if player == null or player.indoors:
		return ""
	for group in ["mill_scales", "village_well", "actions"]:
		for thing in get_tree().get_nodes_in_group(group):
			var line: String = thing.action_text(player)
			if not line.is_empty():
				return line
	return ""


## 0 = noch mit niemandem gesprochen, 1 = begrüßt, 2 = etwas gesagt, 3 = Gerücht erzählt, 4 = Chronik gesehen/fertig
func _stage() -> int:
	var me := Net.local_player_id()
	var met := false
	var said := false
	for npc: String in World.state.encounters:
		var entry: Dictionary = World.state.encounters[npc].get(me, {})
		if int(entry.get("count", 0)) > 0:
			met = true
		if not (entry.get("last_said", []) as Array).is_empty():
			said = true
	if not met:
		return 0
	if not said:
		return 1
	for event: Dictionary in World.state.events:
		if event["type"] == "claim_told" and event["actor"] == me:
			return 4 if _chronicle_opened else 3
	return 2


func hint_text() -> String:
	var wood := get_tree().get_first_node_in_group("firewood")
	if wood!=null and wood.target>=0:
		return "[E] Gather fallen branches"
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		for room in get_tree().get_nodes_in_group("village_rooms"):
			if room.contains(player.global_position):
				return room.hint(player)
	match _stage():
		0:
			return "Walk to %s and press [E] to talk." % _nearest_npc_text()
		1:
			return "Hold [Ctrl] and speak, or type and press [Enter]."
		2:
			if not World.state.encounters.get("mira", {}).has(Net.local_player_id()):
				return "Something is stirring in the valley. Ask Mira at the inn about Elda’s grain."
			if not World.state.facts.get(Net.local_player_id() + ":scales", false):
				return "Check the brass scales beside Bram at the mill."
			return "What do you believe? Tell Mira what you think of Bram, or let the matter rest."
		3:
			return "Press [J] to read what the valley remembers."
	return ""


func _nearest_npc_text() -> String:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var best := ""
	var best_distance := INF
	for npc in get_tree().get_nodes_in_group("npcs"):
		if player == null or not npc.has_method("npc_id"):
			continue
		var distance: float = player.global_position.distance_to((npc as Node3D).global_position)
		if distance < best_distance:
			best_distance = distance
			best = World.content.npc_name(npc.npc_id())
	return "%s (%d m)" % [best, int(best_distance)] if not best.is_empty() else "a villager"


func _overhear() -> void:
	var events := World.state.events
	var first := _seen
	_seen = events.size()
	if first >= _seen or (_seen-first > 5 and Net.role == Net.Role.CLIENT):
		return
	for event in events.slice(first):
		if event.type in ["neighbour_help","well_talk"] and event.data.get("exchange",[]).size() == 2:
			_silence()
			_exchange = event
			_listen(0.0)


func _silence() -> void:
	if is_instance_valid(_speaker):
		_speaker.overheard = false
		_speaker._figure.set_talking(false)
	_speaker = null
	var speech := get_tree().get_first_node_in_group("speech_player") as SpeechPlayer
	if speech != null and _voice_id == speech._generation:
		speech.stop()
	_voice_id = -1
	_heard.text = ""
	_exchange = {}
	_seconds = 0


func _listen(delta: float) -> void:
	_seconds += delta
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	var menu := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	var director := get_tree().get_first_node_in_group("resident_director")
	if _seconds >= 8 or director == null or player == null or player.indoors or (box and box.is_open) or (journal and journal.visible) or (menu and menu.is_open()):
		_silence()
		return
	var index := 0 if _seconds < 4 else 1
	var id: String = _exchange.actor if index == 0 else _exchange.target
	var npc: Node3D = director.people.get(id)
	if npc == null or player.global_position.distance_to(npc.global_position) > 6:
		_silence()
		return
	if npc == _speaker:
		return
	if is_instance_valid(_speaker):
		_speaker.overheard = false
		_speaker._figure.set_talking(false)
	_speaker = npc
	_speaker.overheard = true
	var line: String = _exchange.data.exchange[index]
	_heard.text = "# " + World.content.npc_name(id) + "\n" + line
	var speech := get_tree().get_first_node_in_group("speech_player") as SpeechPlayer
	if speech != null and not Net.is_online() and (speech._generation == _voice_id or not speech.is_speaking()):
		speech.say(line,npc._actor.profile.voice)
		_voice_id = speech._generation
