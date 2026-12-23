extends CanvasLayer
## Chronik (Taste J): zeigt, wie sich Gerede im Tal verbreitet hat,
## und meldet kurz, wenn etwas Neues passiert ist.

const NOTICE_TEXT := "The valley talks... (J)"
const LOADING_TEXT := "The valley is waking up..."
const NOTICE_SEC := 5.0
const SECTION_HEADS := ["Valley news", "Shared work", "The wild", "Tasks"]

const Travel := preload("res://scripts/ui/travel_pages.gd")
var _travel: Travel
var _book := PanelContainer.new()
var _tab := 0
var _panel := Control.new()
var _text := Label.new()  # linke Seite (Gerüchte)
var _right := Label.new()  # rechte Seite (Neuigkeiten, Natur, Aufgaben)
var _full := ""
var _notice := HudLabel.new(16, Color(0.95, 0.8, 0.4))
var _notice_timer := Timer.new()
var _seen := 0
var _startup_reported := false
var _levels := {}  # Fertigkeit -> zuletzt gesehene Stufe
var _levels_of := ""
var _news := ""  # Aufstieg, während ein Fenster offen war


func _ready() -> void:
	_build_book()
	_panel.visible = false
	_panel.add_to_group("blocks_pause")
	add_child(_panel)
	if get_parent().has_node("Combat") and get_parent() is Node3D:
		_travel = Travel.new()
		_panel.add_child(_travel)
		_travel.setup(self)
		_travel.navigate.connect(_switch)
		World.game_reset.connect(_switch.bind(0))
	_notice.auto_visible = false
	add_child(_notice)
	_notice.place(Control.PRESET_TOP_LEFT, Vector2(16, 16))
	_notice.text = NOTICE_TEXT
	_notice.visible = false
	_notice_timer.one_shot = true
	_notice_timer.timeout.connect(_notice.hide)
	add_child(_notice_timer)
	World.changed.connect(_on_world_changed)
	_seen = World.state.events.size()
	_improved("")


## Anzeige oben, solange die Modelle noch laden.
func _process(_delta: float) -> void:
	if AI.loading > 0:
		_notice.text = LOADING_TEXT
		_notice.visible = true
	elif _notice.text == LOADING_TEXT:
		_notice.visible = false
		_notice.text = NOTICE_TEXT
	if AI.loading == 0 and not _startup_reported and not AI.unavailable.is_empty() and Net.role != Net.Role.CLIENT:
		_startup_reported = true
		_notice.text = "Unavailable · " + ", ".join(AI.unavailable) + "   (Esc)"
		_notice.visible = true
		_notice_timer.start(10.0)


func is_showing() -> bool:
	return _panel.visible


func shown_text() -> String:
	return _full


func _input(event: InputEvent) -> void:
	if _panel.visible and event.is_action_pressed("ui_cancel"):
		_switch(0)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var menu := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	if (box and box.is_open) or (menu and menu.is_open()):
		return
	if key.keycode == KEY_J or (is_instance_valid(_travel) and key.keycode in [KEY_I,KEY_M,KEY_C,KEY_K]):
		_switch(0 if _tab == key.keycode else key.keycode)
	else:
		return
	get_viewport().set_input_as_handled()


func _switch(key: int) -> void:
	_tab = key
	_panel.visible = key != 0
	_panel.set_meta("journal",key == KEY_J)
	_book.visible = key == KEY_J
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(_travel):
		if key in [KEY_I,KEY_M,KEY_C,KEY_K]:
			_travel.show_page(key)
		else:
			_travel.hide()
	if key == KEY_J:
		World.play_log.write(PlayLog.CHRONICLE)
		_refresh()
	_notice.hide()
	if key == 0 and not _news.is_empty():
		_announce(_news)
		_news = ""


func _announce(line: String) -> void:
	_notice.text = line
	_notice.visible = true
	_notice_timer.start(NOTICE_SEC)


func _on_world_changed() -> void:
	var events := World.state.events
	var line := ""
	if events.size() < _seen:
		_notice.hide()
	for i in range(_seen, events.size()):
		var event: Dictionary = events[i]
		match event["type"]:
			"claim_spread":
				var memory: Dictionary = World.state.knowledge.get(event["target"], {}).get(event["claim"], {})
				if memory.get("origin", "") == Net.local_player_id():
					line = "%s spoke to %s about your words.  ·  J" % [World.content.npc_name(event["actor"]), World.content.npc_name(event["target"])]
			"relation_changed":
				if event["target"] == Net.local_player_id():
					var name_ := World.content.npc_name(event["actor"])
					line = ("%s heard what you said.  ·  J" if int(event["data"]["change"]) < 0 else "%s heard you spoke up for them.  ·  J") % name_
			"gather":
				if event.actor == Net.local_player_id():
					line = event.data.text + "   ·   K"
			"survey":
				if event.actor == Net.local_player_id():
					line = event.data.text + "   ·   C"
			"land_change":
				line = str(event.data.text) + "   ·   M"
			"bakery","pact_delay","situation","aid_return","project":
				line = str(event["data"]["text"]) + "  ·  J"
			"claim_told":
				if event["actor"] == Net.local_player_id():
					line = "%s is listening.  ·  J" % World.content.npc_name(event["target"])
	var before := line
	line = _improved(line)
	if _panel.visible and line != before:
		_news = line
	_seen = events.size()
	if not line.is_empty() and not _panel.visible:
		_announce(line)
	_refresh()


## Aufstieg in einer Fertigkeit geht anderen Meldungen vor.
func _improved(line: String) -> String:
	var who := Net.local_player_id()
	var fresh := who != _levels_of
	_levels_of = who
	for skill in Skills.ORDER:
		var now := Skills.level(World.state, World.content, who, skill)
		if not fresh and now > int(_levels.get(skill, 0)):
			line = "%s   ·   %s   ·   C" % [World.content.skills["skills"][skill]["name"], Skills.title(World.content, now)]
		_levels[skill] = now
	return line


func _refresh() -> void:
	if not _panel.visible:
		return
	if _tab != KEY_J:
		_travel.refresh()
		return
	var lines := Chronicle.render(World.state, World.content, Net.local_player_id())
	_full = "\n".join(lines)
	var left: Array[String] = []
	var right: Array[String] = []
	var on_right := false
	for line in lines:
		if line in SECTION_HEADS:
			on_right = true
			if not right.is_empty():
				right.append("")
			right.append(line.to_upper())
			continue
		(right if on_right else left).append(line)
	_text.text = "\n".join(left) if not left.is_empty() else "No rumours have reached you yet."
	var me := Net.local_player_id()
	var bag := PackedStringArray(["%d coins" % TradeRules.coins(World.state, World.content, me)])
	for item: String in World.state.inventory.get(me, {}).get("items", {}):
		var count := TradeRules.count(World.state, World.content, me, item)
		if count > 0 and World.content.items["items"].has(item):
			bag.append("%d × %s" % [count, World.content.items["items"][item]["name"]])
	if not right.is_empty():
		right.append("")
	right.append("IN YOUR BAG")
	right.append("   " + "   ·   ".join(bag))
	_right.text = "\n".join(right)


## Aufgeschlagenes Buch: Papier, Rücken in der Mitte, links Gerüchte, rechts Neuigkeiten
func _build_book() -> void:
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(dim)
	var book := _book
	book.set_anchors_preset(Control.PRESET_CENTER)
	book.custom_minimum_size = Vector2(1180, 700)
	book.grow_horizontal = Control.GROW_DIRECTION_BOTH
	book.grow_vertical = Control.GROW_DIRECTION_BOTH
	book.offset_left = -590.0
	book.offset_right = 590.0
	book.offset_top = -350.0
	book.offset_bottom = 350.0
	var cover := UiTheme.frame(Color(0.2, 0.14, 0.09), 1.0, 10, UiTheme.BRONZE)
	book.add_theme_stylebox_override("panel", cover)
	_panel.add_child(book)
	var paper := PanelContainer.new()
	var sheet := StyleBoxFlat.new()
	sheet.bg_color = Color("eadab9")
	sheet.set_content_margin_all(26)
	paper.add_theme_stylebox_override("panel", sheet)
	var outer := VBoxContainer.new()
	book.add_child(outer)
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(paper)
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 0)
	paper.add_child(pages)
	var title_left := _page("Rumours", _text)
	pages.add_child(title_left)
	var spine := UiTheme.wash(Color("64351300"), Color("64351300"))
	var fold := (spine.texture as GradientTexture2D).gradient
	fold.add_point(0.46, Color("68381455"))
	fold.add_point(0.5, Color("51270999"))
	fold.add_point(0.56, Color("fff3d05a"))
	spine.custom_minimum_size = Vector2(50, 0)
	pages.add_child(spine)
	pages.add_child(_page("The valley", _right))
	var close := Label.new()
	close.text = "K    Craft       C    Character       I    Inventory       M    Map       J / Esc    Close" if get_parent() is Node3D else "J / Esc    Close"
	close.add_theme_color_override("font_color", UiTheme.PAPER_DIM)
	close.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	close.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	outer.add_child(close)


func _page(heading: String, body: Label) -> Control:
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	margin.add_child(page)
	var title := Label.new()
	title.text = heading
	title.theme_type_variation = "VoiceLabel"
	title.add_theme_font_override("font", load(UiTheme.FONT_VOICE_ITALIC))
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.4, 0.2, 0.12))
	title.add_theme_constant_override("outline_size", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(0.45, 0.35, 0.2, 0.6)
	rule.custom_minimum_size = Vector2(0, 1)
	page.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.theme_type_variation = "VoiceLabel"
	body.add_theme_font_size_override("font_size", 21)
	body.add_theme_color_override("font_color", Color(0.16, 0.11, 0.07))
	body.add_theme_constant_override("outline_size", 0)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	page.add_child(scroll)
	var folio := Label.new()
	folio.text = "—   I   —" if body == _text else "—   II   —"
	folio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	folio.add_theme_color_override("font_color", Color("825938"))
	folio.add_theme_constant_override("outline_size", 0)
	page.add_child(folio)
	return margin
