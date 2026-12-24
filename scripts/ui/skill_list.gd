extends VBoxContainer
## Fertigkeiten im Charakterfenster: Name, Stufe, Fortschritt und was sie gerade bringt.

var _rows := {}  # Fertigkeit -> {title, bar, effect}


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	for skill in Skills.ORDER:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		add_child(row)
		var head := HBoxContainer.new()
		row.add_child(head)
		var name_label := UiTheme.label("", "StrongLabel")
		name_label.text = World.content.skills["skills"][skill]["name"]
		name_label.size_flags_horizontal = SIZE_EXPAND_FILL
		head.add_child(name_label)
		var title := UiTheme.label("", "", UiTheme.DIM)
		head.add_child(title)
		var bar := ProgressBar.new()
		bar.custom_minimum_size.y = 5
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.001
		bar.add_theme_stylebox_override("fill", UiTheme.bar_box(UiTheme.SUN))
		bar.add_theme_stylebox_override("background", UiTheme.bar_box(UiTheme.LINE))
		row.add_child(bar)
		var effect := UiTheme.label("", "", UiTheme.DIM, UiTheme.SMALL)
		row.add_child(effect)
		_rows[skill] = {"title": title, "bar": bar, "effect": effect}


func refresh() -> void:
	var who := Net.local_player_id()
	for skill: String in _rows:
		var row: Dictionary = _rows[skill]
		row["title"].text = Skills.title(World.content, Skills.level(World.state, World.content, who, skill))
		row["bar"].value = Skills.progress(World.state, World.content, who, skill)
		row["effect"].text = Skills.describe(World.state, World.content, who, skill)

