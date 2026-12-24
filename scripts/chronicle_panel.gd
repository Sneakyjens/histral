extends CanvasLayer
## Chronik (Taste J): zeigt, wie sich Gerede im Tal verbreitet hat,
## und meldet kurz, wenn etwas Neues passiert ist.

const NOTICE_TEXT := "The valley talks. [J]"
const LOADING_TEXT := "The valley is waking up..."
const NOTICE_SEC := 5.0

const Travel := preload("res://scripts/ui/travel_pages.gd")
var _travel: Travel
var _frame: ValleyBook
var _book := JournalPage.new()
var _last := KEY_J  # Tab öffnet, was zuletzt offen war
var _tab := 0
var _panel := Control.new()
var _full := ""
var _notice := HudLabel.new()
var _notice_timer := Timer.new()
var _seen := 0
var _startup_reported := false
var _levels := {}  # Fertigkeit -> zuletzt gesehene Stufe
var _levels_of := ""
var _news := ""  # Aufstieg, während ein Fenster offen war


func _ready() -> void:
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var whole := get_parent().has_node("Combat") and get_parent() is Node3D
	_frame = ValleyBook.new([KEY_I, KEY_J, KEY_M, KEY_C, KEY_K] if whole else [KEY_J])
	_frame.picked.connect(_switch)
	_panel.add_child(_frame)
	_frame.page.add_child(_book)
	_panel.visible = false
	_panel.add_to_group("blocks_pause")
	add_to_group("journal_book")
	add_child(_panel)
	if whole:
		_travel = Travel.new()
		_frame.page.add_child(_travel)
		_travel.setup(self)
		_travel.navigate.connect(_switch)
		World.game_reset.connect(_switch.bind(0))
	_notice.auto_visible = false
	add_child(_notice)
	_notice.place(Control.PRESET_TOP_LEFT, Vector2(24, 24))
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
		_notice.text = "Not available: " + ", ".join(AI.unavailable) + "   [Esc]"
		_notice.visible = true
		_notice_timer.start(10.0)


func is_showing() -> bool:
	return _panel.visible


## Alle Seiten schließen
func put_away() -> void:
	if _panel.visible:
		_switch(0)


func shown_text() -> String:
	return _full


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var tab := key != null and key.pressed and not key.echo and key.keycode == KEY_TAB
	if _panel.visible and (tab or event.is_action_pressed("ui_cancel")):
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
	if key.keycode == KEY_TAB:
		_switch(_last)
	elif key.keycode == KEY_J or (is_instance_valid(_travel) and key.keycode in [KEY_I,KEY_M,KEY_C,KEY_K]):
		_switch(0 if _tab == key.keycode else key.keycode)
	else:
		return
	get_viewport().set_input_as_handled()


func _switch(key: int) -> void:
	_tab = key
	if key != 0:
		_last = key
	_panel.visible = key != 0
	_frame.turn_to(key)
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
					line = "%s spoke to %s about your words.  [J]" % [World.content.npc_name(event["actor"]), World.content.npc_name(event["target"])]
			"relation_changed":
				if event["target"] == Net.local_player_id():
					var name_ := World.content.npc_name(event["actor"])
					line = ("%s heard what you said.  [J]" if int(event["data"]["change"]) < 0 else "%s heard you spoke up for them.  [J]") % name_
			"gather":
				if event.actor == Net.local_player_id():
					line = event.data.text + "  [K]"
			"survey":
				if event.actor == Net.local_player_id():
					line = event.data.text + "  [M]"
			"land_change":
				line = str(event.data.text) + "  [M]"
			"bakery","pact_delay","situation","aid_return","project":
				line = str(event["data"]["text"]) + "  [J]"
			"claim_told":
				if event["actor"] == Net.local_player_id():
					line = "%s is listening.  [J]" % World.content.npc_name(event["target"])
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
			line = "%s: %s  [C]" % [World.content.skills["skills"][skill]["name"], Skills.title(World.content, now)]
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
	_book.show_state(World.state, World.content, Net.local_player_id())
