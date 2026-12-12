extends CanvasLayer
## Chronik (Taste J): zeigt, wie sich Gerede im Tal verbreitet hat,
## und meldet kurz, wenn etwas Neues passiert ist.

const NOTICE_TEXT := "The valley talks... (J)"
const LOADING_TEXT := "The valley is waking up..."
const NOTICE_SEC := 5.0
const SECTION_HEADS := ["Valley news", "The wild", "Tasks"]

var _panel := Control.new()
var _text := Label.new()  # linke Seite (Gerüchte)
var _right := Label.new()  # rechte Seite (Neuigkeiten, Natur, Aufgaben)
var _full := ""
var _notice := HudLabel.new(16, Color(0.95, 0.8, 0.4))
var _notice_timer := Timer.new()


func _ready() -> void:
	_build_book()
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
	return _full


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
	if not _panel.visible:
		return
	var lines := Chronicle.render(World.state, World.content)
	_full = "\n".join(lines)
	var left: Array[String] = []
	var right: Array[String] = []
	var on_right := false
	for line in lines:
		if line in SECTION_HEADS:
			on_right = true
			if not right.is_empty():
				right.append("")
			right.append(line.to_upper())
			continue
		(right if on_right else left).append(line)
	_text.text = "\n".join(left)
	_right.text = "\n".join(right) if not right.is_empty() else "Nothing stirs yet. Talk to people, and the valley will start to talk."


## Aufgeschlagenes Buch: Papier, Rücken in der Mitte, links Gerüchte, rechts Neuigkeiten
func _build_book() -> void:
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(dim)
	var book := PanelContainer.new()
	book.set_anchors_preset(Control.PRESET_CENTER)
	book.custom_minimum_size = Vector2(1180, 700)
	book.grow_horizontal = Control.GROW_DIRECTION_BOTH
	book.grow_vertical = Control.GROW_DIRECTION_BOTH
	book.offset_left = -590.0
	book.offset_right = 590.0
	book.offset_top = -350.0
	book.offset_bottom = 350.0
	var cover := UiTheme.frame(Color(0.2, 0.14, 0.09), 1.0, 10, UiTheme.BRONZE)
	book.add_theme_stylebox_override("panel", cover)
	_panel.add_child(book)
	var paper := PanelContainer.new()
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = Color(0.9, 0.84, 0.7)
	sheet.set_content_margin_all(26)
	paper.add_theme_stylebox_override("panel", sheet)
	var outer := VBoxContainer.new()
	book.add_child(outer)
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(paper)
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 0)
	paper.add_child(pages)
	var title_left := _page("RUMOURS", _text)
	pages.add_child(title_left)
	var spine := ColorRect.new()
	spine.color = Color(0.45, 0.35, 0.2, 0.55)
	spine.custom_minimum_size = Vector2(3, 0)
	pages.add_child(spine)
	pages.add_child(_page("THE VALLEY", _right))
	var close := Label.new()
	close.text = "J or Esc: close"
	close.add_theme_color_override("font_color", UiTheme.PAPER_DIM)
	close.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	close.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	outer.add_child(close)


func _page(heading: String, body: Label) -> Control:
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	margin.add_child(page)
	var title := Label.new()
	title.text = heading
	title.theme_type_variation = "VoiceLabel"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.4, 0.2, 0.12))
	title.add_theme_constant_override("outline_size", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(0.45, 0.35, 0.2, 0.6)
	rule.custom_minimum_size = Vector2(0, 2)
	page.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.theme_type_variation = "VoiceLabel"
	body.add_theme_font_size_override("font_size", 21)
	body.add_theme_color_override("font_color", Color(0.16, 0.11, 0.07))
	body.add_theme_constant_override("outline_size", 0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	page.add_child(scroll)
	return margin
