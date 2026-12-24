class_name ValleyBook
extends Control
## Das Talbuch: links angedockte Fläche mit Reitern, rechts bleibt die Welt sichtbar.
## Die Seiten selbst liegen in "page". Umschalten meldet picked, 0 heißt schließen.

signal picked(key: int)

const WIDTH := 896.0
const WIDE := 1156.0  # Karte
const RAIL_WIDTH := 188.0
const NAMES := {KEY_I: ["I", "Bag"], KEY_J: ["J", "Journal"], KEY_M: ["M", "Map"], KEY_C: ["C", "You"], KEY_K: ["K", "Craft"]}

var page := Control.new()
var _board := Panel.new()
var _tabs := {}


func _init(keys: Array) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_board.add_theme_stylebox_override("panel", UiTheme.bar_box(UiTheme.BOARD))
	(_board.get_theme_stylebox("panel") as StyleBoxFlat).set_corner_radius_all(0)
	_board.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	_board.offset_right = WIDTH
	add_child(_board)
	var rail := ColorRect.new()
	rail.color = UiTheme.RAIL
	rail.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	rail.offset_right = RAIL_WIDTH
	_board.add_child(rail)
	var name_ := UiTheme.label("Valley book", "HeadLabel", UiTheme.CHALK, UiTheme.LARGE)
	name_.position = Vector2(34, 50)
	rail.add_child(name_)
	for key: int in keys:
		_tab(rail, key, NAMES[key][0], NAMES[key][1]).position.y = 104 + _tabs.size() * 48 - 48
	var close := _tab(rail, 0, "Esc", "Close")
	close.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	close.offset_top = -84
	close.offset_bottom = -40
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	page.offset_left = RAIL_WIDTH + 44
	page.offset_right = -40
	page.offset_top = 42
	page.offset_bottom = -34
	_board.add_child(page)


func _tab(parent: Control, key: int, cap: String, title: String) -> Tab:
	var tab := Tab.new()
	tab.cap = cap
	tab.title = title
	tab.focus_mode = FOCUS_NONE
	tab.size = Vector2(RAIL_WIDTH, 44)
	tab.pressed.connect(picked.emit.bind(key))
	parent.add_child(tab)
	_tabs[key] = tab
	return tab


func turn_to(key: int) -> void:
	_board.offset_right = WIDE if key == KEY_M else WIDTH
	for other: int in _tabs:
		_tabs[other].chosen = other == key
		_tabs[other].queue_redraw()


class Tab extends Button:
	var cap := ""
	var title := ""
	var chosen := false

	func _init() -> void:
		theme_type_variation = "RowButton"
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var strong := UiTheme.strong_font()
		var wide := maxf(strong.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.SMALL).x + 14, 26)
		var middle := size.y / 2.0
		draw_style_box(UiTheme.bar_box(UiTheme.SUN if chosen else UiTheme.LINE), Rect2(34, middle - 13, wide, 26))
		var drop := (strong.get_ascent(UiTheme.SMALL) - strong.get_descent(UiTheme.SMALL)) / 2.0
		draw_string(strong, Vector2(34, middle + drop), cap, HORIZONTAL_ALIGNMENT_CENTER, wide, UiTheme.SMALL, UiTheme.ON_SUN if chosen else UiTheme.CHALK)
		drop = (strong.get_ascent(UiTheme.BODY) - strong.get_descent(UiTheme.BODY)) / 2.0
		draw_string(strong if chosen else UiTheme.ui_font(), Vector2(46 + wide, middle + drop), title, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTheme.BODY, UiTheme.CHALK if chosen or is_hovered() else UiTheme.DIM)
		if chosen:
			draw_rect(Rect2(size.x - 4, 2, 4, size.y - 4), UiTheme.SUN)
