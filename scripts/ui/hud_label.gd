class_name HudLabel
extends PanelContainer
## Text auf einer dunklen, abgerundeten Karte mit goldenem Rand: gemeinsamer Look für Hinweise, Aufträge, Beutel, Meldungen.
## Wird bei leerem Text unsichtbar. "keys" setzt Taste-Wörter in Klammern fett ab ist nicht nötig, einfach Text setzen.

var text: String:
	set(value):
		text = value
		if _label != null:
			_label.text = value
			if auto_visible:
				visible = not value.is_empty()
	get:
		return text

var _label := Label.new()
## true: Karte erscheint bei Text und verschwindet bei leerem Text von selbst
var auto_visible := true
var _font_size := 18
var _color := Color(0.96, 0.93, 0.82)
var _align := HORIZONTAL_ALIGNMENT_LEFT
var _min_width := 0.0
## true: keine Karte, nur Schrift mit Umriss (für Nebensächliches)
var plain := false
## Deckkraft der Karte
var frame_alpha := 0.82


func _init(font_size: int = 18, color: Color = Color(0.96, 0.93, 0.82), align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, min_width: float = 0.0) -> void:
	_font_size = font_size
	_color = color
	_align = align
	_min_width = min_width


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if plain:
		add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		modulate = Color.WHITE
	else:
		add_theme_stylebox_override("panel", panel_style(frame_alpha))
	_label.add_theme_font_size_override("font_size", _font_size)
	_label.add_theme_color_override("font_color", _color)
	_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02, 0.9))
	_label.add_theme_constant_override("outline_size", 5 if plain else 2)
	_label.horizontal_alignment = _align
	if _min_width > 0.0:
		_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(_min_width, 0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_label.text = text
	visible = not text.is_empty()


func set_color(color: Color) -> void:
	_label.add_theme_color_override("font_color", color)


## Anker und Abstand zum Rand setzen; der Panel wächst zur Bildmitte hin
func place(preset: Control.LayoutPreset, margin: Vector2) -> void:
	set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 0)
	match preset:
		Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT:
			grow_horizontal = Control.GROW_DIRECTION_BEGIN
			offset_right = -margin.x
		Control.PRESET_CENTER_TOP, Control.PRESET_CENTER_BOTTOM:
			grow_horizontal = Control.GROW_DIRECTION_BOTH
		_:
			offset_left = margin.x
	match preset:
		Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM:
			grow_vertical = Control.GROW_DIRECTION_BEGIN
			offset_bottom = -margin.y
		_:
			offset_top = margin.y


static func panel_style(alpha := 0.82) -> StyleBox:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiTheme.INK, alpha)
	box.border_width_left = 2
	box.border_color = UiTheme.BRONZE
	box.set_content_margin_all(14)
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box
