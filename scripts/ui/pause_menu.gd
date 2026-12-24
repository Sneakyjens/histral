class_name PauseMenu
extends CanvasLayer
## Esc (außerhalb von Gespräch und Chronik) öffnet das Pausemenü.
## Solo: Spiel pausiert. Im Koop läuft die Welt weiter (sie gehört allen).

const MENU_SCENE := "res://scenes/menu.tscn"

var _root := Control.new()
var _status := Label.new()
var _mic := OptionButton.new()
var _confirm_action := ""
var _sections: Dictionary = {}
var _items: Dictionary = {}
var _confirm_row := VBoxContainer.new()
var _confirm_text := Label.new()


func _ready() -> void:
	add_to_group("pause_menu")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	Settings.apply()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(UiTheme.RAIL, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_build()


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_status.text = _ai_status()
	_show_section("sound")
	_root.visible = true
	# im Solo steht die Spielszene still und räumt die Anzeigen nicht selbst weg
	get_tree().call_group("hud_calm", "set_modulate", Color.TRANSPARENT)
	if not Net.is_online():
		get_tree().paused = true


func close() -> void:
	Settings.save()
	_root.visible = false
	get_tree().paused = false
	get_tree().call_group("hud_calm", "set_modulate", Color.WHITE)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _root.visible:
		close()
		get_viewport().set_input_as_handled()
		return
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if (box != null and box.is_open) or _chronicle_open():
		return
	open()
	get_viewport().set_input_as_handled()


func _chronicle_open() -> bool:
	for panel in get_tree().get_nodes_in_group("blocks_pause"):
		if (panel as CanvasItem).visible:
			return true
	return false


func _show_section(key: String) -> void:
	for name_: String in _sections:
		(_sections[name_] as Control).visible = name_ == key
	for name_: String in _items:
		(_items[name_] as Button).set_pressed_no_signal(name_ == key)
	_confirm_row.visible = false


func _build() -> void:
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	column.offset_left = 90.0
	column.offset_right = 400.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	_root.add_child(column)
	var title := Label.new()
	title.text = "Game menu" if Net.is_online() else "Paused"
	title.theme_type_variation = "TitleLabel"
	column.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	column.add_child(gap)
	_menu_item(column, "resume", "Resume", close)
	_menu_item(column, "sound", "Sound", _show_section.bind("sound"))
	_menu_item(column, "controls", "Controls", _show_section.bind("controls"))
	_menu_item(column, "game", "Game", _show_section.bind("game"))
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	panel.offset_left = 440.0
	panel.offset_right = 1180.0
	panel.offset_top = 0.0
	panel.offset_bottom = 0.0
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	panel.add_child(stack)
	var sound := _section(stack, "sound", "Sound")
	sound.add_child(_slider("Volume", "volume", 0.0, 1.0, 0.05))
	sound.add_child(_slider("Music", "music", 0.0, 1.0, 0.05))
	sound.add_child(_slider("Ambience", "ambient", 0.0, 1.0, 0.05))
	sound.add_child(_slider("Voices", "speech", 0.0, 1.0, 0.05))
	sound.add_child(_mic_row())
	var controls := _section(stack, "controls", "Controls")
	controls.add_child(_slider("Mouse sensitivity", "mouse", 0.3, 3.0, 0.1))
	controls.add_child(_slider("Field of view", "fov", 50.0, 90.0, 1.0))
	var steady := CheckBox.new()
	steady.text = "Reduce camera motion"
	steady.button_pressed = bool(Settings.get_value("steady"))
	steady.toggled.connect(func(on: bool) -> void: Settings.set_value("steady", on))
	controls.add_child(steady)
	var keys := GridContainer.new()
	keys.columns = 3
	keys.add_theme_constant_override("h_separation", 28)
	keys.add_theme_constant_override("v_separation", 5)
	controls.add_child(keys)
	for line in ["[WASD] Move", "[E] Talk or use", "[Tab] Valley book", "[Shift] Run", "[Ctrl] Hold to speak", "[I] Bag", "[Space] Jump", "[Enter] Send or chat", "[J] Journal", "[F] Attack", "[Q] Eat", "[M] Map", "[R] Roll", "[H] Tend wounds", "[C] You", "[Right mouse] Look", "[T] Trade with a player", "[K] Craft", "[Wheel] Zoom", "[G] Invite to group"]:
		var legend := KeyLine.new()
		legend.text = line
		keys.add_child(legend)
	var game := _section(stack, "game", "Game")
	game.add_child(_status)
	var new_game := _button(game, "New game", _ask.bind("new_game"))
	new_game.visible = not Net.role == Net.Role.CLIENT
	_button(game, "Main menu", _ask.bind("main_menu"))
	_button(game, "Quit game", _ask.bind("quit"))
	var hint := Label.new()
	hint.text = "If the voice does not answer, you can always type."
	hint.add_theme_color_override("font_color", UiTheme.DIM)
	game.add_child(hint)
	_confirm_row.visible = false
	_confirm_text.add_theme_color_override("font_color", UiTheme.SUN)
	_confirm_row.add_child(_confirm_text)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", 10)
	_button(answers, "Yes", _do_confirmed)
	_button(answers, "Cancel", func() -> void: _confirm_row.visible = false)
	_confirm_row.add_child(answers)
	stack.add_child(_confirm_row)
	_show_section("sound")


func _menu_item(parent: Control, key: String, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.toggle_mode = key != "resume"
	button.theme_type_variation = "MenuItem"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(action)
	parent.add_child(button)
	_items[key] = button


func _section(parent: Control, key: String, heading: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 12)
	section.add_child(UiTheme.label(heading, "HeadLabel"))
	parent.add_child(section)
	_sections[key] = section
	return section


func _ai_status() -> String:
	if Net.role == Net.Role.CLIENT:
		return "Your host runs dialogue and voices."
	if AI.loading > 0:
		return "Warming up %d local services…" % AI.loading
	if not AI.unavailable.is_empty():
		return "Unavailable at startup · " + ", ".join(AI.unavailable)
	return "Local services connected"


func _ask(action: String) -> void:
	_confirm_action = action
	match action:
		"new_game":
			_confirm_text.text = "Really delete all progress and start over?"
		"main_menu":
			_confirm_text.text = "Back to the main menu? Progress is saved."
		_:
			_confirm_text.text = "Quit the game? Progress is saved."
	_confirm_row.visible = true


func _do_confirmed() -> void:
	close()
	World.flush_save()
	match _confirm_action:
		"new_game":
			World.new_game()
		"main_menu":
			Net.leave()
			get_tree().change_scene_to_file(MENU_SCENE)
		"quit":
			get_tree().quit()


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _slider(label: String, key: String, low: float, high: float, step: float) -> Control:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size = Vector2(190, 0)
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = float(Settings.get_value(key))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: Settings.set_value(key, value))
	row.add_child(slider)
	return row


func _mic_row() -> Control:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = "Microphone"
	name_label.custom_minimum_size = Vector2(190, 0)
	row.add_child(name_label)
	_mic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mic.clip_text = true
	var devices := AudioServer.get_input_device_list()
	for device: String in devices:
		_mic.add_item(device)
	_mic.select(maxi(devices.find(AudioServer.input_device), 0))
	_mic.item_selected.connect(func(index: int) -> void: Settings.set_value("mic", _mic.get_item_text(index)))
	row.add_child(_mic)
	return row
