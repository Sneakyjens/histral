class_name HudLabel
extends PanelContainer
## Kurzer Text vor der Spielwelt: Hinweis, Lage, Meldung. Tasten stehen als [E] im Text (KeyLine).
## Wird bei leerem Text unsichtbar.

var text: String:
	set(value):
		text = value
		_line.text = value
		if signed:
			_sign.kind = RoundSign.mentioned(value)
			_sign.visible = not _sign.kind.is_empty()
		if auto_visible:
			visible = not value.is_empty()
	get:
		return text

var _line := KeyLine.new()
var _sign := RoundSign.new()
## true: Karte erscheint bei Text und verschwindet bei leerem Text von selbst
var auto_visible := true
## true: keine Karte, nur Schrift mit Umriss (für Nebensächliches)
var plain := false
## true: Schild der Person zeigen, die im Text vorkommt
var signed := false


func _init(font_size: int = UiTheme.BODY, color: Color = UiTheme.CHALK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, max_width: float = 0.0) -> void:
	_line.font_size = font_size
	_line.color = color
	_line.align = align
	_line.max_width = max_width


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", StyleBoxEmpty.new() if plain else UiTheme.box(Color(UiTheme.BOARD, 0.95), 14, 7))
	_line.outlined = plain
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	_sign.custom_minimum_size = Vector2(44, 44)
	_sign.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_sign.visible = signed and not _sign.kind.is_empty()
	row.add_child(_sign)
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_line)
	visible = not text.is_empty()


func set_color(color: Color) -> void:
	_line.set_color(color)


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
