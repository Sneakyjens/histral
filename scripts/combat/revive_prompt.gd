class_name RevivePrompt
extends PanelContainer
## Hinweis unten in der Mitte, wo sonst die Einstiegshilfe steht: am Boden, Aufhelfen möglich, Aufhelfen läuft. Zeigt nur, was CombatController sagt.

const GROUP := "revive_prompt"

var _line := KeyLine.new()
var _bar := UiTheme.health_bar(0, 6)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiTheme.shared()
	add_to_group(GROUP)
	hide()


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.BOARD, 0.95), 14, 9))
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 6)
	add_child(rows)
	_line.align = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_line)
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("background", UiTheme.bar_box(UiTheme.LINE))
	_bar.add_theme_stylebox_override("fill", UiTheme.bar_box(UiTheme.SUN))
	rows.add_child(_bar)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -65.0


func tell(title_: String, detail: String, done: float) -> void:
	_line.text = "# %s\n%s" % [title_, detail]
	_bar.value = clampf(done, 0.0, 1.0)
	_bar.modulate.a = 1.0 if done > 0.0 else 0.0
	show()


func clear() -> void:
	hide()


## Erste Zeile, wie man sie liest (Tasten ohne Klammern)
func title() -> String:
	return _line.text.get_slice("\n", 0).trim_prefix("# ").replace("[", "").replace("]", "") if visible else ""


## Steht der Hinweis gerade da? Dann halten sich andere Hinweise zurück.
static func showing(tree: SceneTree) -> bool:
	var prompt := tree.get_first_node_in_group(GROUP) as Control
	return prompt != null and prompt.visible
