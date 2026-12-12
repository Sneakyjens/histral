extends CanvasLayer
## Chronik (Taste J): zeigt, wie sich Gerede im Tal verbreitet hat,
## und meldet kurz, wenn etwas Neues passiert ist.

const NOTICE_TEXT := "The valley talks... (J)"
const LOADING_TEXT := "The valley is waking up..."
const NOTICE_SEC := 5.0

var _panel := PanelContainer.new()
var _text := Label.new()
var _notice := HudLabel.new(16, Color(0.95, 0.8, 0.4))
var _notice_timer := Timer.new()


func _ready() -> void:
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 60)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_text)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_child(scroll)
	_panel.add_child(margin)
	_panel.visible = false
	_panel.add_to_group("blocks_pause")
	add_child(_panel)
	_notice.auto_visible = false
	add_child(_notice)
	_notice.place(Control.PRESET_TOP_LEFT, Vector2(16, 16))
	_notice.text = NOTICE_TEXT
	_notice.visible = false
	_notice_timer.one_shot = true
	_notice_timer.timeout.connect(_notice.hide)
	add_child(_notice_timer)
	World.changed.connect(_on_world_changed)


## Anzeige oben, solange die Modelle noch laden.
func _process(_delta: float) -> void:
	if AI.loading > 0:
		_notice.text = LOADING_TEXT
		_notice.visible = true
	elif _notice.text == LOADING_TEXT:
		_notice.visible = false
		_notice.text = NOTICE_TEXT


func is_showing() -> bool:
	return _panel.visible


func shown_text() -> String:
	return _text.text


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var toggle := key != null and key.pressed and not key.echo and key.keycode == KEY_J
	if toggle or (_panel.visible and event.is_action_pressed("ui_cancel")):
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
		_panel.visible = toggle and not _panel.visible
		if _panel.visible:
			World.play_log.write(PlayLog.CHRONICLE)
		_notice.hide()
		_refresh()
		get_viewport().set_input_as_handled()


func _on_world_changed() -> void:
	_notice.text = NOTICE_TEXT
	_notice.visible = not _panel.visible and not World.state.events.is_empty()
	_notice_timer.start(NOTICE_SEC)
	_refresh()


func _refresh() -> void:
	if _panel.visible:
		_text.text = "CHRONICLE OF THE VALLEY   (J / Esc: close)\n\n" + "\n".join(Chronicle.render(World.state, World.content))
