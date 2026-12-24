class_name KeyLine
extends Control
## Textzeile, in der [E] oder [Esc] als kleine helle Taste erscheint. Überall gleich, statt „E: talk“ und „E · Take“.
## Zeilen, die mit "# " beginnen, sind kräftig, der Rest ist dann matt.

const KEYS := "\\[(Ctrl|Esc|Enter|Space|Shift|Tab|WASD|Right mouse|Wheel|[A-Z])\\]"

var text := "":
	set(value):
		if value != text:
			text = value
			_lay_out()
var font_size := UiTheme.BODY
var color := UiTheme.CHALK
var align := HORIZONTAL_ALIGNMENT_LEFT
var max_width := 0.0  # 0 = eine Zeile je Absatz
var fill := false  # umbrechen, so breit wie der Platz im Container
var outlined := false  # direkt vor der Spielwelt
var _rows := []  # [Breite, [[Text, x, Breite, ist Taste, kräftig]]]
var _parts := RegEx.create_from_string(KEYS + "|\\s+|[^\\s\\[]+|\\[")


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_lay_out()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and fill:
		_lay_out()


func set_color(value: Color) -> void:
	color = value
	queue_redraw()


func _row_height() -> float:
	return font_size * 1.5


func _get_minimum_size() -> Vector2:
	var width := 0.0
	for row in _rows:
		width = maxf(width, row[0])
	return Vector2(0.0 if fill else ceilf(width), ceilf(_rows.size() * _row_height()))


func _lay_out() -> void:
	_rows = []
	var limit := size.x if fill else max_width
	for paragraph in text.split("\n") if not text.is_empty() else PackedStringArray():
		var strong := paragraph.begins_with("# ")
		var row := []
		var x := 0.0
		var gap := 0.0
		for found in _parts.search_all(paragraph.trim_prefix("# ")):
			var part := found.get_string()
			var key := found.get_string(1)
			if part.strip_edges().is_empty():
				gap = part.length() * font_size * 0.25
				continue
			var face := UiTheme.strong_font() if strong or not key.is_empty() else UiTheme.ui_font()
			var shown := part if key.is_empty() else key
			var height := font_size if key.is_empty() else roundi(font_size * 0.86)
			var width := face.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
			if not key.is_empty():
				width = maxf(width + font_size * 0.7, font_size * 1.4)
			if limit > 0.0 and x > 0.0 and x + gap + width > limit:
				_rows.append([x, row])
				row = []
				x = 0.0
				gap = 0.0
			x += gap
			row.append([shown, x, width, not key.is_empty(), strong])
			x += width
			gap = 0.0 if key.is_empty() else font_size * 0.2
		_rows.append([x, row])
	update_minimum_size()
	queue_redraw()


func _draw() -> void:
	var tall := _row_height()
	var layered := text.contains("# ")
	for i in _rows.size():
		var start := 0.0
		if align == HORIZONTAL_ALIGNMENT_CENTER:
			start = (size.x - _rows[i][0]) / 2.0
		elif align == HORIZONTAL_ALIGNMENT_RIGHT:
			start = size.x - _rows[i][0]
		var middle := (i + 0.5) * tall
		for part: Array in _rows[i][1]:
			var x: float = start + part[1]
			if part[3]:
				var cap := Rect2(x, middle - font_size * 0.68, part[2], font_size * 1.36)
				draw_style_box(_cap(), cap)
				_write(UiTheme.strong_font(), part[0], cap.get_center(), roundi(font_size * 0.86), UiTheme.BOARD, true)
			else:
				var ink := UiTheme.DIM if layered and not part[4] else color
				_write(UiTheme.strong_font() if part[4] else UiTheme.ui_font(), part[0], Vector2(x, middle), font_size, ink, false)


func _write(face: Font, line: String, at: Vector2, height: int, ink: Color, centered: bool) -> void:
	var from := at + Vector2(0, (face.get_ascent(height) - face.get_descent(height)) / 2.0)
	if centered:
		from.x -= face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x / 2.0
	elif outlined:
		draw_string_outline(face, from, line, HORIZONTAL_ALIGNMENT_LEFT, -1, height, 6, Color(UiTheme.BOARD, 0.85))
	draw_string(face, from, line, HORIZONTAL_ALIGNMENT_LEFT, -1, height, ink)


static var _cap_box: StyleBoxFlat


static func _cap() -> StyleBoxFlat:
	if _cap_box == null:
		_cap_box = UiTheme.bar_box(UiTheme.CHALK)
	return _cap_box
