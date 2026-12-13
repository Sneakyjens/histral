class_name Guide
extends Control
## Geführter Einstieg und Auftragsliste im Bild. Die Hinweisstufe wird aus dem Weltzustand abgeleitet
## (Begegnungen, gesagte Sätze, erzählte Gerüchte), braucht also keinen eigenen Speicher
## und beginnt bei "Neues Spiel" von selbst von vorn.

var _hint := HudLabel.new(21, Color("fff4db"), HORIZONTAL_ALIGNMENT_CENTER, 540)
var _quests := HudLabel.new(16, Color(0.95, 0.95, 0.85), HORIZONTAL_ALIGNMENT_LEFT, 260)
var _chronicle_opened := false
var _hint_age := 0.0
var _last_hint := ""
var _last_stage := -1
var _elapsed := 0.0
var _was_indoors := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_hint.place(Control.PRESET_CENTER_BOTTOM, Vector2(0, 65))
	_hint.auto_visible = false
	_quests.frame_alpha = 0.76
	add_child(_quests)
	_quests.place(Control.PRESET_TOP_RIGHT, Vector2(16, 16))
	World.changed.connect(_refresh)
	World.game_reset.connect(func() -> void: _chronicle_opened = false)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_J:
		_chronicle_opened = true
		_refresh()


func _process(delta: float) -> void:
	_elapsed += delta
	var avatar := get_tree().get_first_node_in_group("player") as Node3D
	var inside: bool = avatar != null and avatar.indoors
	if _elapsed >= 0.5 or inside or _was_indoors:
		_was_indoors = inside
		_elapsed = 0.0
		var stage := _stage()
		var line := hint_text()
		if stage != _last_stage or line != _last_hint:
			_hint_age = 0.0
			_last_stage = stage
			_last_hint = line
		_hint.text = line
		var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
		if journal != null and journal.visible:
			_chronicle_opened = true
		var free := (box == null or not box.is_open) and (journal == null or not journal.visible)
		if free:
			_hint_age += delta if inside else 0.5
		var scales := get_tree().get_first_node_in_group("mill_scales") as Node3D
		var well := get_tree().get_first_node_in_group("village_well")
		var player := avatar
		var examining: bool = player != null and ((scales != null and scales.can_use(player)) or (well != null and well.can_use(player)))
		_hint.visible = free and not examining and not _hint.text.is_empty() and (stage == 0 or (player != null and player.indoors) or _hint_age < 14.0)


func _refresh() -> void:
	_hint.text = hint_text()
	var lines := PackedStringArray()
	var me := Net.local_player_id()
	lines.append_array(SituationRules.tracker_lines(World.state, World.content))
	for quest_id: String in World.state.quests.get(me, {}):
		if World.state.quests[me][quest_id]["status"] == QuestRules.ACTIVE and World.content.quests.has(quest_id):
			lines.append("• " + str(World.content.quests[quest_id]["summary"]))
	_quests.text = "" if lines.is_empty() else "VALLEY JOURNAL     J\n" + "\n".join(lines)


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
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		for room in get_tree().get_nodes_in_group("village_rooms"):
			if room.contains(player.global_position):
				return room.hint(player)
	match _stage():
		0:
			return "Walk to %s and press E to talk." % _nearest_npc_text()
		1:
			return "Hold Ctrl and speak, or type and press Enter. Esc leaves the conversation."
		2:
			if not World.state.encounters.get("mira", {}).has(Net.local_player_id()):
				return "Something is stirring in the valley. Ask Mira at the inn about Elda’s grain."
			if not World.state.facts.get(Net.local_player_id() + ":scales", false):
				return "Check the brass scales beside Bram at the mill.  ·  E"
			return "What do you believe? Tell Mira what you think of Bram, or let the matter rest."
		3:
			return "Press J to read what the valley remembers."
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
