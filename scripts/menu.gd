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
	_build_backdrop()
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	column.offset_left = 110.0
	column.offset_right = 560.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var kicker := Label.new()
	kicker.text = "THE VALLEY THAT"
	kicker.theme_type_variation = "VoiceLabel"
	kicker.add_theme_font_size_override("font_size", 24)
	kicker.add_theme_color_override("font_color", UiTheme.AMBER)
	kicker.add_theme_constant_override("outline_size", 4)
	column.add_child(kicker)
	var title := Label.new()
	title.text = "Remembers"
	title.theme_type_variation = "TitleLabel"
	title.add_theme_font_size_override("font_size", 92)
	column.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(UiTheme.BRONZE, 0.8)
	rule.custom_minimum_size = Vector2(0, 2)
	column.add_child(rule)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	column.add_child(gap)
	_buttons.append(_item(column, "Play alone", _play_alone))
	_buttons.append(_item(column, "Host a game", _host))
	_buttons.append(_item(column, "Join a game", _join))
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 22)
	column.add_child(gap2)
	_name.placeholder_text = "Your name"
	_name.text = str(_settings.get_value("menu", "name", ""))
	_name.max_length = Net.MAX_NAME_LENGTH
	column.add_child(_labeled("Name", _name))
	_address.placeholder_text = "Host address for Join, e.g. 100.64.1.2"
	_address.text = str(_settings.get_value("menu", "address", ""))
	column.add_child(_labeled("Address", _address))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", UiTheme.PAPER_DIM)
	column.add_child(_status)
	_status.text = "Hosting runs the AI voices on this PC."
	_buttons[0].grab_focus.call_deferred()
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


func _item(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.theme_type_variation = "MenuItem"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	button.focus_entered.connect(func() -> void: button.text = "\u25C6  " + text)
	button.focus_exited.connect(func() -> void: button.text = text)
	parent.add_child(button)
	return button


## Dorf in der Abenddaemmerung als Kulisse, Kamera kreist langsam; links ein dunkler Verlauf fuer die Lesbarkeit
func _build_backdrop() -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X
	container.add_child(viewport)
	var scenery := Node3D.new()
	scenery.set_script(load("res://scripts/art3d/scenery3d.gd"))
	scenery.set("forced_hour", 18.3)
	viewport.add_child(scenery)
	_camera = Camera3D.new()
	_camera.fov = 52.0
	viewport.add_child(_camera)
	_place_camera(0.0)
	var shade := TextureRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fade := Gradient.new()
	fade.set_color(0, Color(0.04, 0.03, 0.025, 0.92))
	fade.set_color(1, Color(0.04, 0.03, 0.025, 0.0))
	fade.set_offset(1, 0.65)
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(1, 0)
	texture.width = 512
	texture.height = 8
	shade.texture = texture
	add_child(shade)


var _camera: Camera3D
var _angle := 0.0


func _process(delta: float) -> void:
	_angle += delta * 0.035
	_place_camera(_angle)


func _place_camera(angle: float) -> void:
	if _camera == null:
		return
	var centre := Vector3(0.0, 2.0, 0.0)
	_camera.position = centre + Vector3(sin(angle + 5.3) * 24.0, 7.5 + sin(angle * 1.7) * 0.6, cos(angle + 5.3) * 24.0)
	_camera.look_at(centre + Vector3(0.0, 0.0, 0.0))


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
