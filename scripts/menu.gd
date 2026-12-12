extends Control
## Startmenü: Allein spielen, Spiel hosten oder einem Spiel beitreten.
## Beitreten wartet auf die Verbindung und startet erst dann die Welt.

const GAME_SCENE := "res://scenes/main3d.tscn"
const SETTINGS_PATH := "user://menu.cfg"
const JOIN_TIMEOUT := 10.0

var _name := LineEdit.new()
var _address := LineEdit.new()
var _status := Label.new()
var _buttons: Array[Button] = []
var _settings := ConfigFile.new()
var _joining := false


func _ready() -> void:
	_settings.load(SETTINGS_PATH)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)
	var title := Label.new()
	title.text = "The Valley That Remembers"
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_name.placeholder_text = "Your name"
	_name.text = str(_settings.get_value("menu", "name", ""))
	_name.max_length = Net.MAX_NAME_LENGTH
	box.add_child(_labeled("Name", _name))
	_buttons.append(_button(box, "Play alone", _play_alone))
	_buttons.append(_button(box, "Host a game (this PC runs the AI)", _host))
	_address.placeholder_text = "Host address, e.g. 100.64.1.2"
	_address.text = str(_settings.get_value("menu", "address", ""))
	box.add_child(_labeled("Address", _address))
	_buttons.append(_button(box, "Join a game", _join))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	Net.connected_to_host.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)


func _labeled(text: String, field: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(70, 0)
	row.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	return row


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _save_settings() -> void:
	var clean := _name.text.strip_edges()
	Net.local_name = clean if not clean.is_empty() else "Player"
	_settings.set_value("menu", "name", clean)
	_settings.set_value("menu", "address", _address.text.strip_edges())
	_settings.save(SETTINGS_PATH)


func _play_alone() -> void:
	_save_settings()
	Net.leave()
	get_tree().change_scene_to_file(GAME_SCENE)


func _host() -> void:
	_save_settings()
	var error := Net.host()
	if error != OK:
		_status.text = "Could not host (port %d busy?). Close other copies of the game." % Net.DEFAULT_PORT
		return
	get_tree().change_scene_to_file(GAME_SCENE)


func _join() -> void:
	_save_settings()
	var address := _address.text.strip_edges()
	if address.is_empty():
		_status.text = "Please enter the host's address."
		return
	if Net.join(address) != OK:
		_status.text = "That address does not work."
		return
	_joining = true
	_set_busy(true)
	_status.text = "Connecting..."
	await get_tree().create_timer(JOIN_TIMEOUT).timeout
	if _joining:
		Net.leave()
		_on_failed()


func _on_connected() -> void:
	_joining = false
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_failed() -> void:
	_joining = false
	_set_busy(false)
	_status.text = "Could not reach the host. Is the game running there, are you both in Tailscale, and is the address right?"


func _set_busy(busy: bool) -> void:
	for button in _buttons:
		button.disabled = busy
