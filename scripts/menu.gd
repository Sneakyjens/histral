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
var _main := VBoxContainer.new()
var _setup := VBoxContainer.new()
var _address_row: HBoxContainer
var _start: Button
var _as_host := false
var _attempt := 0


func _ready() -> void:
	if ServerArgs.active() or ServerArgs.goes_online():
		# Die fertige EXE startet immer im Menü. Server und Verknüpfungen gehen direkt ins Tal
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
		return
	World.set_in_menu(true)
	if not AI.preview:
		_settings.load(SETTINGS_PATH)
	_build_backdrop()
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	column.offset_left = 110.0
	column.offset_right = 594.0
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var title := Label.new()
	title.text = "HISTRAL"
	title.theme_type_variation = "TitleLabel"
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_constant_override("outline_size", 1)
	var lettering := FontVariation.new()
	lettering.base_font = load(UiTheme.FONT_VOICE)
	lettering.spacing_glyph = 7
	title.add_theme_font_override("font", lettering)
	column.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "The Valley That Remembers"
	subtitle.add_theme_font_override("font", load(UiTheme.FONT_VOICE_ITALIC))
	subtitle.add_theme_font_size_override("font_size", 29)
	subtitle.add_theme_color_override("font_color", Color("e6bc7e"))
	subtitle.add_theme_constant_override("outline_size", 1)
	column.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 56)
	column.add_child(gap)
	for page in [_main, _setup]:
		page.custom_minimum_size.y = 236
		page.add_theme_constant_override("separation", 10)
		column.add_child(page)
	var resume := World.save_enabled and FileAccess.file_exists(SaveGame.DEFAULT_PATH)
	_buttons.append(_item(_main, "Continue" if resume else "Enter the valley", _play_alone))
	_buttons.append(_item(_main, "Host a game", _open_setup.bind(true)))
	_buttons.append(_item(_main, "Join a game", _open_setup.bind(false)))
	_buttons.append(_item(_main, "Quit", _quit))
	_setup.hide()
	_name.placeholder_text = "Your name"
	_name.text = str(_settings.get_value("menu", "name", ""))
	_name.max_length = Net.MAX_NAME_LENGTH
	_setup.add_child(_labeled("Name", _name))
	_address.placeholder_text = "Host address"
	_address.text = str(_settings.get_value("menu", "address", ""))
	_address_row = _labeled("Address", _address)
	_setup.add_child(_address_row)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_color", UiTheme.PAPER_DIM)
	_setup.add_child(_status)
	_start = _item(_setup, "Join", _start_multiplayer)
	_buttons.append(_start)
	_item(_setup, "Back", _back)
	_address.text_submitted.connect(func(_value: String) -> void: _start_multiplayer())
	_buttons[0].grab_focus.call_deferred()
	Net.connected_to_host.connect(_on_connected)
	Net.connection_failed.connect(_on_failed)
	Net.refused.connect(_on_refused)
	if not Net.last_refusal.is_empty():
		_open_setup.call_deferred(false)
		_status.set_deferred("text", Net.last_refusal)
		Net.last_refusal = ""


func _quit() -> void:
	World.flush_save()
	get_tree().quit()


func _open_setup(as_host: bool) -> void:
	_as_host = as_host
	_main.hide()
	_setup.show()
	_address_row.visible = not as_host
	_start.text = "Open valley to friends" if as_host else "Join game"
	_start.set_meta("caption", _start.text)
	_status.text = "This PC runs dialogue and voices for everyone." if as_host else "Your host runs dialogue and voices."
	_name.grab_focus()


func _start_multiplayer() -> void:
	if not _joining:
		if _as_host:
			_host()
		else:
			_join()


func _back() -> void:
	if _joining:
		_joining = false
		Net.leave()
		_set_busy(false)
	_setup.hide()
	_main.show()
	_buttons[1 if _as_host else 2].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _setup.visible and event.is_action_pressed("ui_cancel"):
		_back()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	World.set_in_menu(false)


func _labeled(text: String, field: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(88, 0)
	row.add_child(label)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	return row


func _item(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.set_meta("caption", text)
	button.text = "    " + text
	button.theme_type_variation = "MenuItem"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_ALL
	button.pressed.connect(action)
	button.mouse_entered.connect(button.grab_focus)
	button.focus_entered.connect(func() -> void: button.text = "›   " + str(button.get_meta("caption")))
	button.focus_exited.connect(func() -> void: button.text = "    " + str(button.get_meta("caption")))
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
	scenery.set("forced_hour", 20.25)
	viewport.add_child(scenery)
	_camera = Camera3D.new()
	_camera.fov = 52.0
	viewport.add_child(_camera)
	_orbit.plan(_crowns(viewport))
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
var _orbit := preload("res://scripts/ui/menu_camera.gd").new()


func _process(delta: float) -> void:
	_angle += delta * 0.035
	_place_camera(_angle)


func _place_camera(angle: float) -> void:
	if _camera == null:
		return
	_camera.position = _orbit.position(angle + 5.63)
	_camera.look_at(_orbit.TARGET)


## Kronen im Umkreis der Kamerafahrt: [Mitte, Radius, Oberkante]
func _crowns(world: Node) -> Array:
	var found := []
	for tree: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		if not tree.has_meta("tree"):
			continue
		var box := tree.global_transform * tree.get_aabb()
		var middle := box.get_center()
		if Vector2(middle.x, middle.z).length() < 32.0 and box.size.y > 2.0:
			found.append([Vector2(middle.x, middle.z), maxf(box.size.x, box.size.z) * 0.5, box.end.y])
	return found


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
	_attempt += 1
	var pending := _attempt
	_set_busy(true)
	_status.text = "Connecting..."
	await get_tree().create_timer(JOIN_TIMEOUT).timeout
	if _joining and _attempt == pending:
		Net.leave()
		_on_failed()


func _on_connected() -> void:
	_joining = false
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_failed() -> void:
	_joining = false
	_set_busy(false)
	_status.text = "Could not reach the host. Is the game running there, are you both in Tailscale, and is the address right?"


func _on_refused(reason: String) -> void:
	_attempt += 1
	_joining = false
	Net.leave()
	Net.last_refusal = ""
	_set_busy(false)
	_status.text = reason


func _set_busy(busy: bool) -> void:
	_name.editable = not busy
	_address.editable = not busy
	for button in _buttons:
		button.disabled = busy
