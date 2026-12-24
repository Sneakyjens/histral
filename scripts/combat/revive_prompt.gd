class_name RevivePrompt
extends PanelContainer
## Hinweis oben in der Mitte, unter den Meldungen, damit die Figuren frei bleiben: am Boden, Aufhelfen möglich, Aufhelfen läuft. Zeigt nur, was CombatController sagt.

var _title := Label.new()
var _detail := Label.new()
var _bar := ProgressBar.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.shared()
	hide()


func _ready() -> void:
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rows)
	_title.theme_type_variation = "VoiceLabel"
	_detail.add_theme_color_override("font_color", UiTheme.PAPER_DIM)
	for label: Label in [_title, _detail]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(label)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.custom_minimum_size = Vector2(300, 6)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("background", _strip(UiTheme.INK_SOFT))
	_bar.add_theme_stylebox_override("fill", _strip(UiTheme.AMBER))
	rows.add_child(_bar)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_top = 180.0


func tell(title: String, detail: String, done: float) -> void:
	_title.text = title
	_detail.text = detail
	_bar.value = clampf(done, 0.0, 1.0)
	show()


func clear() -> void:
	hide()


func title() -> String:
	return _title.text if visible else ""


func _strip(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	return box
