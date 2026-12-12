class_name Guide
extends Control
## Geführter Einstieg und Auftragsliste im Bild. Die Hinweisstufe wird aus dem Weltzustand abgeleitet
## (Begegnungen, gesagte Sätze, erzählte Gerüchte), braucht also keinen eigenen Speicher
## und beginnt bei "Neues Spiel" von selbst von vorn.

var _hint := Label.new()
var _quests := Label.new()
var _chronicle_opened := false
var _elapsed := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.position = Vector2(-300, -150)
	_hint.custom_minimum_size = Vector2(600, 0)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style(_hint, 22, Color(1, 0.92, 0.6))
	add_child(_hint)
	_quests.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_quests.position = Vector2(-340, 12)
	_quests.custom_minimum_size = Vector2(320, 0)
	_quests.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_quests.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style(_quests, 16, Color(0.95, 0.95, 0.85))
	add_child(_quests)
	World.changed.connect(_refresh)
	_refresh()


func _style(label: Label, size: int, color: Color) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 6)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_J:
		_chronicle_opened = true
		_refresh()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.5:
		_elapsed = 0.0
		_hint.text = hint_text()
		var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		_hint.visible = not _hint.text.is_empty() and not (box != null and box.is_open and _stage() == 0)


func _refresh() -> void:
	_hint.text = hint_text()
	var lines := PackedStringArray()
	var me := Net.local_player_id()
	for quest_id: String in World.state.quests.get(me, {}):
		if World.state.quests[me][quest_id]["status"] == QuestRules.ACTIVE and World.content.quests.has(quest_id):
			lines.append("• " + str(World.content.quests[quest_id]["summary"]))
	_quests.text = "" if lines.is_empty() else "Tasks (J)\n" + "\n".join(lines)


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
	match _stage():
		0:
			return "Walk to %s and press E to talk." % _nearest_npc_text()
		1:
			return "Hold Ctrl and speak, or type and press Enter. Esc leaves the conversation."
		2:
			return "Try telling someone what you have heard about another villager. News travels on its own."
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
