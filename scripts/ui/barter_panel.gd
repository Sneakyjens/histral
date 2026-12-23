class_name BarterPanel
extends Control
## Tauschfenster: links mein Angebot, rechts das der anderen Person. Zusagen gelten nur für das, was man sieht.

const COINS := TradeRules.COINS

var _title := Label.new()
var _mine := VBoxContainer.new()
var _theirs := VBoxContainer.new()
var _state := Label.new()
var _agree := Button.new()
var _offer := {"coins": 0, "items": {}}
var _rev := -1
var _changed_msec := 0
var _send_in := -1.0


func _ready() -> void:
	add_to_group("barter_panel")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP  # Klicks daneben sollen nicht zuschlagen
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	center.add_child(card)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	card.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	_title.theme_type_variation = "VoiceLabel"
	_title.add_theme_font_size_override("font_size", 30)
	column.add_child(_title)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 36)
	column.add_child(sides)
	for side: Array in [["YOU GIVE", _mine], ["YOU GET", _theirs]]:
		var half := VBoxContainer.new()
		half.custom_minimum_size = Vector2(340, 230)
		var head := Label.new()
		head.text = side[0]
		head.add_theme_font_size_override("font_size", 16)
		head.add_theme_color_override("font_color", UiTheme.AMBER)
		half.add_child(head)
		half.add_child(side[1])
		sides.add_child(half)
	column.add_child(_state)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(buttons)
	var cancel := Button.new()
	cancel.text = "Esc    Cancel"
	cancel.focus_mode = FOCUS_NONE
	cancel.pressed.connect(_cancel)
	buttons.add_child(cancel)
	_agree.focus_mode = FOCUS_NONE  # Enter und Leertaste dürfen nie aus Versehen zusagen
	_agree.pressed.connect(func() -> void: Net.social.request("agree", {"rev": _rev}))
	buttons.add_child(_agree)
	hide()
	Net.social.barter_changed.connect(_refresh)
	World.changed.connect(func() -> void:
		if visible:
			_refresh())
	_refresh()


func is_open() -> bool:
	return visible


func _cancel() -> void:
	Net.social.request("stop")


## Offenes Fenster hält alle Spieltasten auf, nur Enter für den Chat nicht
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not visible or key.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		return
	if event.is_action_pressed("ui_cancel"):
		_cancel()
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	if _send_in >= 0.0:
		_send_in -= delta
		if _send_in < 0.0:
			Net.social.request("offer", {"offer": _offer.duplicate(true)})
	_update_button()


func _refresh() -> void:
	var deal: Dictionary = Net.social.barter
	if deal.is_empty():
		hide()
		_rev = -1
		_send_in = -1.0
		return
	if not visible:
		_offer = {"coins": 0, "items": {}}
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		show()
	if deal["rev"] != _rev:
		_rev = deal["rev"]
		_changed_msec = Time.get_ticks_msec()
	if _send_in < 0.0:
		_offer = deal["mine"].duplicate(true)
	_title.text = "Trade with %s" % deal["name"]
	_list_mine()
	_clear(_theirs)
	var theirs: Dictionary = deal["theirs"]
	if theirs["coins"] > 0:
		_line(_theirs, "%d coins" % theirs["coins"])
	for item: String in theirs["items"]:
		_line(_theirs, "%d × %s" % [theirs["items"][item], _item_name(item)])
	if _theirs.get_child_count() == 0:
		_line(_theirs, "Nothing yet", UiTheme.PAPER_DIM)
	_update_button()


func _update_button() -> void:
	var deal: Dictionary = Net.social.barter
	if deal.is_empty():
		return
	var empty: bool = [deal["mine"], deal["theirs"]].all(func(o: Dictionary) -> bool: return o["coins"] == 0 and o["items"].is_empty())
	var fresh := Time.get_ticks_msec() - _changed_msec < BarterDesk.LOOK_MSEC + 100
	_agree.disabled = empty or fresh or _send_in >= 0.0 or deal["i_agree"]
	_agree.text = "Agreed" if deal["i_agree"] else "Agree to this trade"
	if deal["they_agree"]:
		_state.text = "%s agrees. Check what you get, then decide." % deal["name"]
	elif deal["i_agree"]:
		_state.text = "Waiting for %s. Any change needs both of you to agree again." % deal["name"]
	else:
		_state.text = "Nothing changes hands until you both agree."
	_state.add_theme_color_override("font_color", UiTheme.AMBER if deal["they_agree"] else UiTheme.PAPER_DIM)


func _list_mine() -> void:
	_clear(_mine)
	var wallet := TradeRules.wallet(World.state, World.content, Net.local_player_id())
	_row(COINS, "Coins", int(_offer["coins"]), int(wallet[COINS]))
	for item: String in wallet["items"]:
		_row(item, _item_name(item), int(_offer["items"].get(item, 0)), int(wallet["items"][item]))


func _row(item: String, label: String, count: int, have: int) -> void:
	var row := HBoxContainer.new()
	_mine.add_child(row)
	var name_ := Label.new()
	name_.text = label
	name_.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(name_)
	for step in [-1, 1]:
		if step == 1:
			var amount := Label.new()
			amount.text = "%d of %d" % [count, have]
			amount.custom_minimum_size.x = 76
			amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(amount)
		var button := Button.new()
		button.text = "−" if step == -1 else "+"
		button.tooltip_text = "Hold Shift for ten"
		button.custom_minimum_size.x = 38
		button.focus_mode = FOCUS_NONE
		button.disabled = count <= 0 if step == -1 else count >= have
		button.pressed.connect(func() -> void: _change(item, step * (10 if Input.is_key_pressed(KEY_SHIFT) else 1), have))
		row.add_child(button)


func _change(item: String, by: int, have: int) -> void:
	if item == COINS:
		_offer["coins"] = clampi(int(_offer["coins"]) + by, 0, have)
	else:
		_offer["items"][item] = clampi(int(_offer["items"].get(item, 0)) + by, 0, have)
		if _offer["items"][item] == 0:
			_offer["items"].erase(item)
	_send_in = 0.2  # mehrere Klicks ergeben eine Nachricht
	_list_mine()
	_update_button()


func _item_name(item: String) -> String:
	var line := str(World.content.items["items"].get(item, {}).get("name", item))
	return line.left(1).to_upper() + line.substr(1)


func _line(parent: Control, text: String, color := UiTheme.PAPER) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
