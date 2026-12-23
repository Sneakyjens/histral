extends VBoxContainer
## Fertigkeiten im Charakterfenster: Name, Stufe, Fortschritt und was sie gerade bringt.

var _rows := {}  # Fertigkeit -> {title, bar, effect}


func _ready() -> void:
	add_theme_constant_override("separation", 7)
	for skill in Skills.ORDER:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		add_child(row)
		var head := HBoxContainer.new()
		row.add_child(head)
		var name_label := _label(19, UiTheme.PAPER)
		name_label.text = World.content.skills["skills"][skill]["name"]
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		head.add_child(name_label)
		var title := _label(17, UiTheme.AMBER)
		head.add_child(title)
		var bar := ProgressBar.new()
		bar.custom_minimum_size.y = 5
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.001
		for part: Array in [["fill", UiTheme.AMBER], ["background", Color(0, 0, 0, 0.45)]]:
			var box := StyleBoxFlat.new()
			box.bg_color = part[1]
			bar.add_theme_stylebox_override(part[0], box)
		row.add_child(bar)
		var effect := _label(15, UiTheme.PAPER_DIM)
		row.add_child(effect)
		_rows[skill] = {"title": title, "bar": bar, "effect": effect}


func refresh() -> void:
	var who := Net.local_player_id()
	for skill: String in _rows:
		var row: Dictionary = _rows[skill]
		row["title"].text = Skills.title(World.content, Skills.level(World.state, World.content, who, skill))
		row["bar"].value = Skills.progress(World.state, World.content, who, skill)
		row["effect"].text = Skills.describe(World.state, World.content, who, skill)


func _label(height: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", color)
	return label
