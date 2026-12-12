class_name PauseMenu
extends CanvasLayer
## Esc (außerhalb von Gespräch und Chronik) öffnet das Pausemenü.
## Solo: Spiel pausiert. Im Koop läuft die Welt weiter (sie gehört allen).

const MENU_SCENE := "res://scenes/menu.tscn"

var _root := Control.new()
var _status := Label.new()
var _mic := OptionButton.new()
var _confirm := ConfirmationDialog.new()
var _confirm_action := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	Settings.apply()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)
	var title := Label.new()
	title.text = "Paused"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	box.add_child(_status)
	_button(box, "Resume", close)
	box.add_child(_slider("Volume", "volume", 0.0, 1.0, 0.05))
	box.add_child(_slider("Music and ambience", "music", 0.0, 1.0, 0.05))
	box.add_child(_slider("Mouse sensitivity", "mouse", 0.3, 3.0, 0.1))
	box.add_child(_slider("Field of view", "fov", 50.0, 90.0, 1.0))
	box.add_child(_mic_row())
	_button(box, "New game (deletes your progress)", _ask.bind("new_game")).visible = not Net.role == Net.Role.CLIENT
	_button(box, "Main menu", _ask.bind("main_menu"))
	_button(box, "Quit game", _ask.bind("quit"))
	var hint := Label.new()
	hint.text = "If the voice does not answer, you can always type."
	hint.modulate = Color(1, 1, 1, 0.7)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)
	_confirm.confirmed.connect(_do_confirmed)
	add_child(_confirm)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_status.text = _ai_status()
	_root.visible = true
	if not Net.is_online():
		get_tree().paused = true


func close() -> void:
	Settings.save()
	_root.visible = false
	get_tree().paused = false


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


func _ai_status() -> String:
	if AI.loading > 0:
		return "AI: loading models ... (NPCs answer with simple lines until ready)"
	return "AI: ready"


func _ask(action: String) -> void:
	_confirm_action = action
	match action:
		"new_game":
			_confirm.dialog_text = "Really delete all progress and start over?"
		"main_menu":
			_confirm.dialog_text = "Back to the main menu? Progress is saved."
		_:
			_confirm.dialog_text = "Quit the game? Progress is saved."
	_confirm.popup_centered()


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
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _slider(label: String, key: String, low: float, high: float, step: float) -> Control:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = label
	name_label.custom_minimum_size = Vector2(170, 0)
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = float(Settings.get_value(key))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float) -> void: Settings.set_value(key, value))
	row.add_child(slider)
	return row


func _mic_row() -> Control:
	var row := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = "Microphone"
	name_label.custom_minimum_size = Vector2(170, 0)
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
