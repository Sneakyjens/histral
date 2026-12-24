class_name JournalPage
extends ScrollContainer
## Chronik im Talbuch: jedes Gerücht als Weg von Schild zu Schild, darunter was im Tal geschah.

const SECTIONS := ["Valley news", "Shared work", "The road", "The wild", "Tasks"]
const STEP := 142.0

var _column := VBoxContainer.new()


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	_column.size_flags_horizontal = SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 10)
	var margin := MarginContainer.new()  # Abstand zur Bildlaufleiste
	margin.size_flags_horizontal = SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_child(_column)
	add_child(margin)


func show_state(state: WorldState, content: WorldContent, player_id: String) -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	_column.add_child(UiTheme.label("Journal", "TitleLabel"))
	var chains := Chronicle.chains(state, content, player_id)
	for chain in chains:
		_chain(chain, content)
	if chains.is_empty():
		_column.add_child(UiTheme.wrapped(UiTheme.label("No rumours have reached you yet.", "", UiTheme.DIM)))
	var inside := false
	for line in Chronicle.render(state, content, player_id):
		if line in SECTIONS:
			inside = true
			_head(line)
		elif inside and not line.strip_edges().is_empty():
			_entry(line.strip_edges().trim_prefix("· "))


func _gap(height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	_column.add_child(space)


func _head(line: String) -> void:
	_gap(10)
	_column.add_child(UiTheme.label(line, "HeadLabel", UiTheme.CHALK, UiTheme.LARGE))


func _entry(line: String) -> void:
	var done := line.begins_with("[x] ")
	line = line.trim_prefix("[x] ").trim_prefix("[ ] ").replace(" · ", ": ")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_column.add_child(row)
	var kind := RoundSign.mentioned(line)
	row.add_child(RoundSign.new(kind if not kind.is_empty() else "news", 34))
	var words := UiTheme.wrapped(UiTheme.label(("Done. " if done else "") + line, "", UiTheme.DIM if done else UiTheme.CHALK))
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(words)


func _chain(chain: Dictionary, content: WorldContent) -> void:
	_gap(4)
	var quote := str(chain["text"]).trim_suffix(".")
	_column.add_child(UiTheme.wrapped(UiTheme.label("“%s”" % (quote.left(1).to_upper() + quote.substr(1)), "HeadLabel", UiTheme.CHALK, UiTheme.LARGE)))
	if not str(chain["source"]).is_empty():
		_column.add_child(UiTheme.wrapped(UiTheme.label(chain["source"], "", UiTheme.DIM)))
	var path := HFlowContainer.new()
	path.add_theme_constant_override("h_separation", 0)
	path.add_theme_constant_override("v_separation", 12)
	_column.add_child(path)
	var people: Array = chain["people"]
	for i in people.size():
		var step := VBoxContainer.new()
		step.custom_minimum_size.x = STEP
		step.add_theme_constant_override("separation", 1)
		path.add_child(step)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 0)
		step.add_child(top)
		top.add_child(RoundSign.new(people[i]["id"], 58))
		if i < people.size() - 1:
			var link := ColorRect.new()
			link.color = UiTheme.SUN if people[i]["passes"] else UiTheme.LINE
			link.custom_minimum_size.y = 3
			link.size_flags_horizontal = SIZE_EXPAND_FILL
			link.size_flags_vertical = SIZE_SHRINK_CENTER
			top.add_child(link)
		step.add_child(UiTheme.label(content.npc_name(people[i]["id"]), "StrongLabel"))
		step.add_child(UiTheme.label(people[i]["verdict"], "", UiTheme.RED_SOFT if people[i]["bad"] else UiTheme.DIM))
