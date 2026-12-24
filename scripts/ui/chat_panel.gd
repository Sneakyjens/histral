class_name ChatPanel
extends VBoxContainer
## Chatfenster unten links, nur im gemeinsamen Spiel. Enter öffnet, Enter sendet, Esc schließt.
## Alte Zeilen verblassen, damit das Tal frei bleibt.

const SHOWN := 7
const FADE_AFTER := 12.0

var _log := RichTextLabel.new()
var _field := LineEdit.new()
var _quiet := 0.0


func _ready() -> void:
	add_to_group("chat_panel")
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = 24
	offset_bottom = -84
	custom_minimum_size = Vector2(460, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.bbcode_enabled = false  # Text von Fremden nie als Auszeichnung lesen
	_log.fit_content = true
	_log.scroll_active = false
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_log.add_theme_constant_override("outline_size", 6)
	_log.add_theme_color_override("font_outline_color", Color(UiTheme.BOARD, 0.85))
	_log.add_theme_font_size_override("normal_font_size", UiTheme.BODY)
	add_child(_log)
	_field.max_length = Chat.MAX_TEXT
	_field.placeholder_text = "Say something nearby, /v for the valley, /g for your group"
	_field.visible = false
	_field.keep_editing_on_text_submit = false
	add_child(_field)
	_field.text_submitted.connect(_submit)
	Net.chat.line_added.connect(func(_line: Dictionary) -> void: _show_lines())
	_show_lines()


func is_typing() -> bool:
	return _field.visible


func _process(delta: float) -> void:
	visible = Net.is_online()
	modulate.a = 0.0 if _busy() else 1.0
	if _field.visible:
		_quiet = 0.0
	else:
		_quiet += delta
	_log.modulate.a = clampf(1.0 - (_quiet - FADE_AFTER) / 2.0, 0.0, 1.0)


func _input(event: InputEvent) -> void:
	if _field.visible and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or not key.keycode in [KEY_ENTER, KEY_KP_ENTER] or not Net.is_online() or _busy():
		return
	_field.visible = true
	_field.clear()
	_field.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_viewport().set_input_as_handled()


func _busy() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var pause := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	if (box != null and box.is_open) or (pause != null and pause.is_open()):
		return true
	return get_tree().get_nodes_in_group("blocks_pause").any(func(panel: Node) -> bool: return (panel as CanvasItem).visible)


func _submit(text: String) -> void:
	_close()
	Net.chat.submit(text)


func _close() -> void:
	_field.release_focus()
	_field.visible = false


func _show_lines() -> void:
	_quiet = 0.0
	_log.clear()
	var recent: Array = Net.chat.lines.slice(-SHOWN)
	for i in recent.size():
		var line: Dictionary = recent[i]
		if i > 0:
			_log.newline()
		if line["channel"] == "note":
			_log.push_color(UiTheme.DIM)
			_log.add_text(line["text"])
			_log.pop()
			continue
		_log.push_color({"say": UiTheme.SUN, "group": RoundSign.PEOPLE["bram"].lightened(0.4)}.get(line["channel"], UiTheme.DIM))
		_log.add_text(line["name"] + {"say": ": ", "group": " (group): "}.get(line["channel"], " (valley): "))
		_log.pop()
		_log.push_color(UiTheme.CHALK)
		_log.add_text(line["text"])
		_log.pop()
