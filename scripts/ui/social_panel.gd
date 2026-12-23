class_name SocialPanel
extends Control
## Andere Spieler im Blick: Hinweis zum Ansprechen, Fragen beantworten, Gruppe oben links.
## T = Tausch anbieten, G = in die Gruppe einladen, Y / N = Frage beantworten.

const REACH := 4.0

var _prompt := HudLabel.new(17, UiTheme.PAPER, HORIZONTAL_ALIGNMENT_CENTER)
var _question := HudLabel.new(20, UiTheme.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
var _group := VBoxContainer.new()
var _near := ""  # Kennung der nächsten Person
var _elapsed := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_prompt)
	_prompt.place(PRESET_CENTER_BOTTOM, Vector2(0, 178))
	add_child(_question)
	_question.place(PRESET_CENTER_TOP, Vector2(0, 170))
	_group.position = Vector2(20, 64)  # darüber stehen die Meldungen des Tals
	_group.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_group)
	Net.social.asked.connect(_show_question)
	Net.social.party_changed.connect(_show_party)
	_show_question(Net.social.ask)
	_show_party()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.2:
		return
	_elapsed = 0.0
	_near = ""
	var best := REACH
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var sync := get_tree().get_first_node_in_group("player_sync") as PlayerSync
	if Net.is_online() and player != null and sync != null and not _busy():
		var poses := sync.remote_poses()
		for id: String in poses:
			var distance: float = player.global_position.distance_to(poses[id]["pos"])
			if distance < best:
				best = distance
				_near = id
	_prompt.text = "" if _near.is_empty() else "%s     T  Trade%s" % [_name(_near), "" if _in_group(_near) else "     G  Invite to group"]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _busy():
		return
	if key.keycode in [KEY_Y, KEY_N] and not Net.social.ask.is_empty():
		Net.social.request("answer", {"yes": key.keycode == KEY_Y})
	elif key.keycode == KEY_T and not _near.is_empty():
		Net.social.request("ask", {"kind": "trade", "to": _near})
	elif key.keycode == KEY_G and not _near.is_empty() and not _in_group(_near):
		Net.social.request("ask", {"kind": "party", "to": _near})
	else:
		return
	get_viewport().set_input_as_handled()


func _busy() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	return player != null and player.has_method("_interface_open") and player._interface_open()


func _show_question(ask: Dictionary) -> void:
	if ask.is_empty():
		_question.text = ""
	else:
		_question.text = "%s %s     Y  Yes     N  No" % [ask["name"], "wants to trade with you." if ask["kind"] == "trade" else "invites you to a group."]


func _show_party() -> void:
	for child in _group.get_children():
		_group.remove_child(child)
		child.queue_free()
	var me := Net.local_player_id()
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for member: Dictionary in Net.social.party:
		if member["id"] == me:
			continue
		var row := HudLabel.new(16, UiTheme.PAPER if member["here"] else UiTheme.PAPER_DIM)
		row.plain = true
		row.text = str(member["name"])
		if not member["here"]:
			row.text += "   away"
		elif player != null and member.get("pos") is Vector3 and member["pos"].is_finite():
			row.text += "   %d m" % roundi(player.global_position.distance_to(member["pos"]))
		_group.add_child(row)
		if member.has("hp"):
			var bar := ProgressBar.new()
			bar.custom_minimum_size = Vector2(150, 7)
			bar.size_flags_horizontal = SIZE_SHRINK_BEGIN
			bar.show_percentage = false
			bar.max_value = maxi(1, int(member["max_hp"]))
			bar.value = int(member["hp"])
			for part: Array in [["fill", Color(0.62, 0.16, 0.13)], ["background", Color(0.07, 0.06, 0.05, 0.8)]]:
				var box := StyleBoxFlat.new()
				box.bg_color = part[1]
				bar.add_theme_stylebox_override(part[0], box)
			_group.add_child(bar)


func _in_group(id: String) -> bool:
	return Net.social.party.any(func(m: Dictionary) -> bool: return m["id"] == id)


func _name(id: String) -> String:
	return str(Net.players.get(Net.peer_of(id), {}).get("name", "Player"))
