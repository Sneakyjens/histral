class_name RoundSign
extends Control
## Rundes Schild: Personen tragen das gemalte Schild ihres Hauses, Waren und Themen ein schlichtes.
## Gezeichnet in einem Feld von 64 x 64, das auf jede Größe passt.

const RIM := Color("e0a63c")
const PEOPLE := {"mira": Color("c9473d"), "elda": Color("2f7a5c"), "bram": Color("4f86a8"), "hazel": Color("7d5a86"), "tess": Color("a5623a")}
const PLAIN := UiTheme.LINE
const CREAM := UiTheme.CHALK
const CLAY := Color("a5623a")
const BARK := Color("5d3420")
const PALE := Color("a9c9c4")
const LEAF := Color("94c487")

var kind := "":
	set(value):
		kind = value
		queue_redraw()


func _init(what := "", width := 0.0) -> void:
	kind = what
	custom_minimum_size = Vector2(width, width)
	size_flags_vertical = SIZE_SHRINK_CENTER
	size_flags_horizontal = SIZE_SHRINK_BEGIN
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	if not kind.is_empty():
		var width := minf(size.x, size.y)
		paint(self, kind, (size - Vector2(width, width)) / 2.0, width)


## Wessen Schild zu einem Satz passt: die zuerst genannte Person, sonst das Thema
static func mentioned(line: String) -> String:
	var best := ""
	var first := line.length()
	for id: String in PEOPLE:
		var at := line.find(World.content.npc_name(id))
		if at >= 0 and at < first:
			first = at
			best = id
	if not best.is_empty():
		return best
	var low := line.to_lower()
	for topic: Array in [["paw", ["wolf", "wolves", "pack", "deer", "hare", "den "]], ["wood", ["firewood", "granary", "watchfire", "tree"]], ["bread", ["bread", "loaf"]], ["grain", ["grain", "harvest"]], ["herbs", ["herb", "fever"]], ["path", ["road", "ridge", "crater", "hollow", "stonefold", "ground"]]]:
		for word: String in topic[1]:
			if low.contains(word):
				return topic[0]
	return ""


static func paint(on: CanvasItem, what: String, corner: Vector2, width: float) -> void:
	var scale_ := width / 64.0
	var c := Vector2(32, 32)
	on.draw_set_transform(corner, 0.0, Vector2(scale_, scale_))
	if PEOPLE.has(what):
		on.draw_circle(c, 32, RIM, true, -1, true)
		on.draw_circle(c, 28.6, PEOPLE[what], true, -1, true)
		if width > 30:
			for i in 24:
				on.draw_circle(c + Vector2.from_angle(TAU * i / 24.0) * 24.4, 0.9, CREAM, true, -1, true)
	else:
		on.draw_circle(c, 32, PLAIN, true, -1, true)
	_motif(on, what, corner, scale_)
	on.draw_set_transform(Vector2.ZERO)


static func _oval(on: CanvasItem, corner: Vector2, s: float, at: Vector2, r: Vector2, angle: float, color: Color) -> void:
	on.draw_set_transform(corner + at * s, deg_to_rad(angle), r * s / 10.0)
	on.draw_circle(Vector2.ZERO, 10, color, true, -1, true)
	on.draw_set_transform(corner, 0.0, Vector2(s, s))


static func _motif(on: CanvasItem, what: String, k: Vector2, s: float) -> void:
	var c := Vector2(32, 32)
	match what:
		"mira":
			on.draw_arc(Vector2(39, 34.5), 5.5, -PI / 2, PI / 2, 14, CREAM, 3, true)
			on.draw_rect(Rect2(22, 26, 16, 20), RIM)
			for p: Array in [[Vector2(25, 23), 4.6], [Vector2(30, 20.5), 5.4], [Vector2(35.5, 23), 4.6]]:
				on.draw_circle(p[0], p[1], CREAM, true, -1, true)
			on.draw_rect(Rect2(21, 23, 18, 4.5), CREAM)
		"elda":
			_sprig(on, k, s, CREAM, CREAM)
		"bram":
			on.draw_line(Vector2(32, 18), Vector2(32, 44), CREAM, 2.6, true)
			on.draw_line(Vector2(25, 45), Vector2(39, 45), CREAM, 2.6, true)
			on.draw_line(Vector2(18, 24), Vector2(46, 24), CREAM, 2.6, true)
			for x in [19.0, 45.0]:
				on.draw_polyline([Vector2(x - 4.5, 34), Vector2(x, 24), Vector2(x + 4.5, 34)], CREAM, 1.6, true)
				on.draw_colored_polygon([Vector2(x - 5.5, 34), Vector2(x + 5.5, 34), Vector2(x + 2.5, 37.5), Vector2(x - 2.5, 37.5)], CREAM)
		"hazel", "cheese":
			on.draw_colored_polygon([Vector2(17, 34), Vector2(41, 21), Vector2(47, 34)], CREAM if what == "hazel" else RIM.lightened(0.25))
			on.draw_rect(Rect2(17, 34, 30, 9), RIM)
			for p: Array in [[Vector2(25, 39), 2.2], [Vector2(39, 38), 2.8], [Vector2(37, 29), 2.0]]:
				on.draw_circle(p[0], p[1], CLAY, true, -1, true)
		"tess", "path":
			on.draw_line(Vector2(32, 18), Vector2(32, 47), CREAM, 3, true)
			on.draw_colored_polygon([Vector2(22, 20), Vector2(41, 20), Vector2(46, 24.5), Vector2(41, 29), Vector2(22, 29)], RIM)
			on.draw_colored_polygon([Vector2(42, 32), Vector2(24, 32), Vector2(19, 36), Vector2(24, 40), Vector2(42, 40)], CREAM)
		"paw":
			_oval(on, k, s, Vector2(32, 40), Vector2(9, 7.5), 0, CREAM)
			for p in [Vector2(19, 31), Vector2(27, 23), Vector2(37, 23), Vector2(45, 31)]:
				on.draw_circle(p, 4.3, CREAM, true, -1, true)
		"bread":
			_oval(on, k, s, Vector2(32, 34), Vector2(20, 13), -18, RIM)
			for i in 3:
				on.draw_line(Vector2(22 + i * 8, 31 - i * 2.6), Vector2(27 + i * 8, 40 - i * 2.6), BARK, 3, true)
		"fish":
			on.draw_colored_polygon([Vector2(11, 23), Vector2(23, 32), Vector2(11, 41)], PALE)
			_oval(on, k, s, Vector2(34, 32), Vector2(17, 9.5), 0, PALE)
			on.draw_circle(Vector2(43, 30), 2, UiTheme.BOARD, true, -1, true)
		"grain":
			on.draw_line(Vector2(32, 50), Vector2(32, 18), RIM, 2.2, true)
			_oval(on, k, s, Vector2(32, 16), Vector2(3.4, 6), 0, RIM)
			for i in 4:
				_oval(on, k, s, Vector2(26, 22 + i * 6.5), Vector2(3.2, 5.6), -35, RIM)
				_oval(on, k, s, Vector2(38, 22 + i * 6.5), Vector2(3.2, 5.6), 35, RIM)
		"herbs":
			_sprig(on, k, s, LEAF, LEAF)
		"wool":
			on.draw_circle(Vector2(32, 32), 15, CREAM, true, -1, true)
			for i in 3:
				var r := 14.0 - i * 3.6
				on.draw_arc(Vector2(32, 32), r, PI * 0.85, PI * 1.6, 18, UiTheme.DIM, 1.8, true)
				on.draw_arc(Vector2(32, 32), r, -PI * 0.12, PI * 0.55, 18, UiTheme.DIM, 1.8, true)
		"wool_wrap":
			on.draw_colored_polygon([Vector2(13, 21), Vector2(51, 21), Vector2(32, 47)], CREAM)
			for i in 2:
				on.draw_polyline([Vector2(19 + i * 6, 25), Vector2(32, 42 - i * 8), Vector2(45 - i * 6, 25)], UiTheme.DIM, 2, true)
		"blanket":
			on.draw_rect(Rect2(17, 19, 30, 26), UiTheme.RED)
			for i in 3:
				on.draw_line(Vector2(17, 25 + i * 7), Vector2(47, 25 + i * 7), CREAM if i == 1 else RIM, 2.2)
		"wood":
			for i in 3:
				var at := Vector2([17, 14, 20][i], 20 + i * 9)
				on.draw_rect(Rect2(at, Vector2(29, 8)), CLAY)
				on.draw_circle(at + Vector2(29, 4), 4, CLAY, true, -1, true)
				on.draw_circle(at + Vector2(1, 4), 4, RIM.lightened(0.45), true, -1, true)
		"iron_sword":
			on.draw_colored_polygon([Vector2(47, 13), Vector2(50, 21), Vector2(28, 41), Vector2(23, 36), Vector2(43, 14)], UiTheme.CHALK.darkened(0.12))
			on.draw_line(Vector2(19, 33), Vector2(31, 45), RIM, 4, true)
			on.draw_line(Vector2(24, 40), Vector2(16, 48), CLAY, 5, true)
		"leather_vest":
			on.draw_colored_polygon([Vector2(21, 16), Vector2(28, 16), Vector2(32, 23), Vector2(36, 16), Vector2(43, 16), Vector2(47, 26), Vector2(43, 29), Vector2(43, 47), Vector2(21, 47), Vector2(21, 29), Vector2(17, 26)], CLAY)
			on.draw_line(Vector2(32, 24), Vector2(32, 47), BARK, 2, true)
		"coins":
			for at in [Vector2(27, 37), Vector2(37, 28)]:
				on.draw_circle(at, 11, BARK, true, -1, true)
				on.draw_circle(at, 9.6, UiTheme.SUN, true, -1, true)
				on.draw_circle(at, 6, RIM.darkened(0.15), false, 1.6, true)
		"news":
			on.draw_circle(c, 7, CREAM, true, -1, true)


static func _sprig(on: CanvasItem, k: Vector2, s: float, stem: Color, leaf: Color) -> void:
	on.draw_line(Vector2(22, 47), Vector2(42, 18), stem, 2.4, true)
	for p: Array in [[Vector2(26, 30), 50.0], [Vector2(33, 20), 60.0], [Vector2(34, 38), -20.0], [Vector2(41, 28), -20.0]]:
		_oval(on, k, s, p[0], Vector2(6.4, 3.3), p[1], leaf)
