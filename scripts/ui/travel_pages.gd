extends Control
## Seiten im Talbuch: Beutel, Karte, Du und Handwerk. Bedienung und Eingabesperre teilen sie mit der Chronik.
const Map := preload("res://scripts/ui/valley_map.gd")
const NOTES := {
	"bread":"Bake more at the inn with one sack of grain.",
	"fish":"Smoked at the mill. A filling meal for the road.",
	"grain":"Bake a loaf at the inn or bring the grain to Elda.",
	"cheese":"Made by Hazel in Stonefold. Tess brings it down to the inn.",
	"herbs":"Give these to a sick neighbour to help them recover.",
	"wool":"Two balls make a shawl at the herbalist’s rack. See Craft.",
	"wool_wrap":"Made from two balls of wool. Worn automatically on your shoulders.",
	"blanket":"Woven from wool at the herbalist’s rack. A generous gift for a neighbour.",
	"wood":"Fallen branches from old trees. Bake a shared batch with it or offer it to Elda."
}
var atlas := Map.new()
var bag := Control.new()
var page := Control.new()
var kitchen := Control.new()
var supplies := HBoxContainer.new()
var oven := Label.new()
var bakery := Label.new()
var feedback := Label.new()
var batch := Button.new()
var gather := Button.new()
var character := Control.new()
var vitals := Label.new()
var equipment := VBoxContainer.new()
var standing := Label.new()
var skill_list := preload("res://scripts/ui/skill_list.gd").new()
var pattern := Label.new()
var field_notes := Label.new()
var outcome := Label.new()
var weave := Button.new()
var _task := "weave"
var submit := Button.new()
var _site := ""
var _waiting := ""
var selected := ""
var rows := {}
var targets := VBoxContainer.new()
var title := Label.new()
var detail := Label.new()
var balance := Label.new()
var status := Label.new()
var location := Label.new()
var eat := Button.new()
var zoom := Button.new()
var find_place := Button.new()
var remove := Button.new()
var picture := RoundSign.new("", 132)
var worn := UiTheme.label("Worn", "", UiTheme.DIM)
var survey := VBoxContainer.new()
var craft_name := Label.new()
var craft_sign := RoundSign.new("wool_wrap",44)
var _health := ""
var combat: CombatController
signal navigate(key: int)


func _column(gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	return column


func _space(parent: Control, height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	parent.add_child(gap)


func _button(parent: Control, line: String, action: Callable, button := Button.new(), main := false) -> Button:
	button.text = line
	button.pressed.connect(action)
	button.size_flags_horizontal = SIZE_SHRINK_BEGIN
	button.focus_mode = FOCUS_NONE
	if main:
		button.theme_type_variation = "PrimaryButton"
	parent.add_child(button)
	return button


func _text(parent: Control, made: Label, kind := "", color := UiTheme.CHALK, size_ := 0) -> Label:
	UiTheme.style(made, kind, color, size_)
	parent.add_child(UiTheme.wrapped(made))
	return made


## Seite mit Überschrift; Inhalt kommt in die zurückgegebene Spalte
func _sheet(parent: Control, heading: String, corner: Label = null) -> VBoxContainer:
	add_child(parent)
	parent.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := _column(18)
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	parent.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title_ := UiTheme.label(heading, "TitleLabel")
	title_.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title_)
	if corner != null:
		UiTheme.style(corner, "StrongLabel")
		corner.size_flags_vertical = SIZE_SHRINK_CENTER
		head.add_child(corner)
	return column


func _scrolled(parent: Control, gap: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var column := _column(gap)
	scroll.add_child(column)
	return column


func _halves(parent: Control) -> HBoxContainer:
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 40)
	halves.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(halves)
	return halves


func setup(layer: CanvasLayer) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	combat = layer.get_parent().get_node("Combat")
	_build_bag()
	_build_map(layer)
	_build_character()
	_build_kitchen()
	Net.work_reply.connect(_reply)
	World.game_reset.connect(_reset)
	hide()


func _build_bag() -> void:
	var halves := _halves(_sheet(bag, "Bag", balance))
	var list := _scrolled(halves, 4)
	var goods := _column(4)
	var gear := _column(4)
	list.add_child(goods)
	worn.custom_minimum_size.y = 40
	worn.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	list.add_child(worn)
	list.add_child(gear)
	for id: String in World.content.items.items:
		var row := Button.new()
		row.theme_type_variation = "RowButton"
		row.toggle_mode = true
		row.focus_mode = FOCUS_NONE
		row.custom_minimum_size.y = 52
		row.pressed.connect(_select.bind(id))
		rows[id] = row
		(gear if World.content.items.items[id].has("slot") else goods).add_child(row)
		var glyph := RoundSign.new(id, 38)
		row.add_child(glyph)
		glyph.position = Vector2(12, 7)
		glyph.size = Vector2(38, 38)
		for part: Array in [["Item", HORIZONTAL_ALIGNMENT_LEFT], ["Count", HORIZONTAL_ALIGNMENT_RIGHT]]:
			var line := UiTheme.label(item_name(id), "StrongLabel" if part[0] == "Count" else "")
			line.name = part[0]
			line.horizontal_alignment = part[1]
			line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(line)
			line.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
			line.offset_left = 62
			line.offset_right = -14
	var side := _column(10)
	halves.add_child(side)
	side.add_child(picture)
	_space(side, 2)
	_text(side, title, "HeadLabel")
	_text(side, detail)
	_text(side, status, "", UiTheme.DIM)
	_space(side, 4)
	_button(side, "Eat", _consume, eat, true)
	_button(side, "Find drying rack", _find, find_place, true)


func _build_map(layer: CanvasLayer) -> void:
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(page)
	page.add_child(atlas)
	atlas.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	atlas.offset_right = -292
	var side := _column(6)
	page.add_child(side)
	side.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	side.offset_left = -264
	side.add_child(UiTheme.label("Map", "TitleLabel"))
	_space(side, 4)
	_button(side, "", _toggle, zoom)
	_space(side, 4)
	side.add_child(targets)
	targets.add_theme_constant_override("separation", 0)
	side.add_child(atlas.trips)
	_space(side, 4)
	survey.add_theme_constant_override("separation", 8)
	side.add_child(survey)
	_text(survey, Label.new(), "HeadLabel", UiTheme.CHALK, UiTheme.LARGE).text = "Survey"
	_text(survey, field_notes)
	_button(survey, "", _action.bind("report"), submit, true)
	_text(survey, outcome, "", UiTheme.SUN)
	var rest := Control.new()
	rest.size_flags_vertical = SIZE_EXPAND_FILL
	side.add_child(rest)
	_text(side, location, "", UiTheme.DIM)
	_button(side, "Clear waypoint", atlas.clear_pin, remove)
	atlas.setup(layer)
	atlas.marked.connect(_location)


func _build_character() -> void:
	var column := _sheet(character, "You", vitals)
	_text(column, standing, "VoiceLabel")
	var halves := _halves(column)
	var skills := _column(16)
	halves.add_child(skills)
	skills.add_child(UiTheme.label("Skills", "HeadLabel"))
	skills.add_child(skill_list)
	var gear := _column(16)
	halves.add_child(gear)
	gear.add_child(UiTheme.label("Worn", "HeadLabel"))
	equipment.add_theme_constant_override("separation", 10)
	gear.add_child(equipment)


func show_page(key: int) -> void:
	show()
	bag.visible = key == KEY_I
	page.visible = key == KEY_M
	character.visible = key == KEY_C
	kitchen.visible = key == KEY_K
	feedback.text = ""
	outcome.text = ""
	if page.visible:
		var p := Map.flat(atlas.player.global_position)
		atlas.valley = maxf(absf(p.x),absf(p.y)) > 10 or (atlas.pin != Vector2.INF and atlas.pin.length()>16)
	refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	_work()
	if kitchen.visible:
		_kitchen()
	elif character.visible:
		_character()
	elif page.visible:
		_map()
	else:
		_inventory()


func _toggle() -> void:
	atlas.valley = not atlas.valley
	_map()


func _map() -> void:
	for child in targets.get_children():
		targets.remove_child(child)
		child.queue_free()
	zoom.text = "Zoom in to the village" if atlas.valley else "Zoom out to the valley"
	var spots := {"Village":Vector2.ZERO,Hamlet.NAME:Hamlet.CENTER} if atlas.valley else atlas.places.duplicate()
	if atlas.valley:
		for site in World.state.landforms:
			spots[site.capitalize()+" "+Map.feature(World.state.landforms[site].plan).to_lower()] = Terrain3D.Land.SITES[site]
	for key in spots:
		var b := Map.row(key, "%d m" % roundi(Map.flat(atlas.player.global_position).distance_to(spots[key])))
		b.pressed.connect(atlas.focus.bind(spots[key],key))
		targets.add_child(b)
	survey.visible = atlas.valley and not World.state.landforms.is_empty()
	_location()
	atlas.refresh_journey()


func _location() -> void:
	remove.visible = atlas.pin != Vector2.INF
	var p := Map.flat(atlas.player.global_position)
	var view := Rect2(Vector2.ZERO,atlas.size)
	location.text = "Click the map to set a waypoint."
	if remove.visible:
		location.text = "Waypoint: %s, %d m"%[atlas.pin_name,roundi(p.distance_to(atlas.pin))]
		if not view.has_point(atlas.project(atlas.pin)):
			location.text += "\nIt lies outside this view."
	if not view.has_point(atlas.project(p)):
		location.text += "\nYou are outside this view."


func _select(id: String) -> void:
	selected = id
	_inventory()


func item_name(id: String) -> String:
	var line: String = World.content.items.items[id].name
	return line.left(1).to_upper()+line.substr(1)


func _inventory() -> void:
	var me := Net.local_player_id()
	var wallet := TradeRules.wallet(World.state,World.content,me)
	var list := []
	worn.hide()
	for id in rows:
		var row: Button = rows[id]
		var count := int(wallet.items.get(id,0))
		row.visible = count > 0
		if not row.visible:
			continue
		var bonus: Dictionary = World.content.items.items[id].get("bonus",{})
		row.get_node("Count").text = "× %d"%count if bonus.is_empty() else _bonus_text(bonus)
		if not bonus.is_empty():
			worn.show()
		list.append(id)
	balance.text = "%d coins"%wallet.coins
	if selected not in list:
		selected = "" if list.is_empty() else list[0]
	for id in rows:
		rows[id].set_pressed_no_signal(id == selected)
	eat.hide()
	picture.kind = selected
	picture.visible = not selected.is_empty()
	find_place.visible = selected in ["","herbs","grain"]
	find_place.text = "Find the inn" if selected == "grain" else "Find the herbalist"
	if selected.is_empty():
		title.text = "An empty bag"
		detail.text = "Try the drying rack in the herbalist’s house, or ask Bram at the mill for grain."
		status.text = "The map shows every shop."
		return
	var info: Dictionary = World.content.items.items[selected]
	title.text = item_name(selected)
	detail.text = NOTES.get(selected,"The best item for each equipment slot is worn automatically.")
	var patient := _patient()
	if selected=="herbs" and not patient.is_empty():
		var name_ := World.content.npc_name(patient)
		find_place.text = "Find "+name_+" on map"
		detail.text = name_+" has a fever. One bundle helps them recover sooner.\n\nSay “I give you one bundle of herbs.”"
	if info.has("slot"):
		detail.text += "\n\nWorn: "+_bonus_text(info.bonus)
	if info.has("heal"):
		detail.text += "\n\nRestores %d health."%info.heal
		eat.show()
	var required := 0
	var promises := PackedStringArray()
	for pledge in World.state.promises:
		if pledge.player == me and pledge.item == selected and pledge.status == PromiseRules.OPEN:
			var left := int(pledge.quantity)-PromiseRules._delivered(World.state,pledge)
			if left > 0:
				required += left
				promises.append("%s × %d"%[World.content.npc_name(pledge.npc),left])
	if required > 0:
		detail.text += "\n\nPromised to "+", ".join(promises)
	var buyers := PackedStringArray()
	for npc in World.content.items.shops:
		if selected in World.content.items.shops[npc].buys:
			buyers.append(World.content.npc_name(npc))
	if not buyers.is_empty():
		var price := TradeRules.sell_price(World.content,selected,World.state,me)
		detail.text += "\n\nSells to %s for %d %s."%[" or ".join(buyers),price,"coin" if price==1 else "coins"]
	eat.set_meta("promised",required>=int(wallet.items[selected]))
	_health = ""
	_update_health()


func _process(_delta: float) -> void:
	if character.is_visible_in_tree():
		vitals.text = "Health %d of %d"%[combat._my_hp,combat._max_hp]
	if bag.is_visible_in_tree() and not selected.is_empty():
		_update_health()


func _update_health() -> void:
	var line := "Your health: %d of %d"%[combat._my_hp,combat._max_hp]
	if _health == line:
		return
	_health = line
	status.text = line
	eat.disabled = combat._my_hp >= combat._max_hp
	eat.text = "Full health" if eat.disabled else ("Eat promised food" if eat.get_meta("promised",false) else "Eat one")


static func _bonus_text(bonus: Dictionary) -> String:
	return "+%d health"%bonus.max_hp if bonus.has("max_hp") else "+%d damage"%bonus.damage


func _patient() -> String:
	var illness: Dictionary = World.state.situations.get("illness_in_valley",{})
	if illness.get("status")=="active":
		var id := str(illness.bind.subject)
		if Economy.is_ill(World.state,id):
			return id
	return ""


func _find() -> void:
	var patient := _patient()
	if selected=="herbs" and not patient.is_empty():
		_find_resident(patient)
		return
	var spot := "Inn" if selected == "grain" else "Herbalist"
	atlas.focus(atlas.places[spot],spot)
	navigate.emit(KEY_M)


func _consume() -> void:
	if not eat.disabled and not selected.is_empty() and World.content.items.items[selected].has("heal"):
		Net.send_command({"cmd":"use","item":selected})


func _reset() -> void:
	_waiting = ""
	outcome.text = ""


func _at(station: String) -> bool:
	for room in get_tree().get_nodes_in_group("village_rooms"):
		if room.shop == station:
			return room.contains(atlas.player.global_position) and room.in_reach(atlas.player.global_position)
	return false


func _character() -> void:
	var who := Net.local_player_id()
	var s := World.state
	for child in equipment.get_children():
		equipment.remove_child(child)
		child.queue_free()
	for id: String in TradeRules.wallet(s,World.content,who).items:
		var info: Dictionary = World.content.items.items.get(id,{})
		if info.has("slot") and TradeRules.count(s,World.content,who,id)>0:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation",12)
			equipment.add_child(row)
			row.add_child(RoundSign.new(id,44))
			var lines := _column(0)
			row.add_child(lines)
			lines.add_child(UiTheme.label(item_name(id)))
			lines.add_child(UiTheme.label(_bonus_text(info.bonus),"",UiTheme.DIM))
	if equipment.get_child_count()==0:
		equipment.add_child(UiTheme.wrapped(UiTheme.label("Nothing yet. Bram sells a sword, Elda a vest.","",UiTheme.DIM)))
	var home := Skills.standing_name(World.content,Skills.standing(s,World.content,who))
	var abroad := Skills.standing_name(World.content,Skills.standing(s,World.content,who,"","stonefold"))
	standing.text = home if abroad==home else "%s in the village, %s in %s"%[home,abroad.left(1).to_lower()+abroad.substr(1),Hamlet.NAME]
	skill_list.refresh()


## Weben (Handwerk) und Vermessen (Karte): beide brauchen denselben Stand
func _work() -> void:
	var who := Net.local_player_id()
	var s := World.state
	var items: Dictionary = TradeRules.wallet(s,World.content,who).items
	var next := ""
	for site in s.landforms:
		if next.is_empty() and not World.Fieldwork.visited(s,who,site):
			next = site
	var wool := int(items.get("wool",0))
	var promised := 0
	for pledge in s.promises:
		if pledge.player == who and pledge.item == "wool" and pledge.status == PromiseRules.OPEN:
			promised += maxi(0,pledge.quantity-PromiseRules._delivered(s,pledge))
	var owned: bool = items.get("wool_wrap",0)>0
	var here := _at("Herbs")
	var need := Skills.effect(s,World.content,who,"weaving","blanket_wool") if owned else int(World.Fieldwork.WOOL)
	_task = "blanket" if owned else "weave"
	pattern.text = "Two balls of wool, you have %d. Worn, it adds %d health.\n%s"%[wool,World.content.items.items.wool_wrap.bonus.max_hp,"Mira sells wool near the inn." if wool<2 else "Make it at the rack in the herbalist’s house."]
	craft_name.text = "Woven blanket" if owned else "Woollen shawl"
	craft_sign.kind = "blanket" if owned else "wool_wrap"
	if owned:
		pattern.text = "%d balls of wool, you have %d. Elda and Bram pay %d coins."%[need,wool,TradeRules.sell_price(World.content,"blanket")]
	if promised>0:
		pattern.text += "\nAlready promised: %d"%promised
	weave.disabled = (owned and wool<need) or not _waiting.is_empty()
	if wool<need:
		weave.text = "Not enough wool for a blanket" if owned else "Find Mira’s inn"
	elif not here:
		weave.text = "Find the herbalist"
	elif wool-promised<need:
		weave.text = "Use promised wool"
	else:
		weave.text = "Weave the blanket" if owned else "Make the shawl"
	_site = World.Fieldwork.pending(s,who)
	submit.disabled = not _waiting.is_empty()
	if not _site.is_empty():
		field_notes.text = "Your %s survey is ready. Bram pays %d coins for the first report on each site. File it at his ledger in the mill."%[_site,World.Fieldwork.REWARD]
		submit.text = "File the %s report"%_site if _at("Mill") else "Find Bram’s ledger"
	elif not next.is_empty():
		field_notes.text = "Visit the %s site to take survey notes. Walk up to the edge of the changed ground."%next
		submit.text = "Mark the %s site"%next
	else:
		field_notes.text = "No changes reported yet. Look for news of tremors in the journal." if s.landforms.is_empty() else "You have visited every known site. The mill has all the reports."
		submit.text = "Show the valley"
	submit.visible = _site!="" or next!="" or not s.landforms.is_empty()


func _action(task: String) -> void:
	if not _waiting.is_empty():
		return
	if task=="weave" and TradeRules.count(World.state,World.content,Net.local_player_id(),"wool")<World.Fieldwork.WOOL:
		atlas.focus(atlas.places.Inn,"Inn")
		navigate.emit(KEY_M)
		return
	if task=="report" and _site.is_empty():
		for site in World.state.landforms:
			if not World.Fieldwork.visited(World.state,Net.local_player_id(),site):
				atlas.focus(Terrain3D.Land.SITES[site],site.capitalize()+" site")
				break
		navigate.emit(KEY_M)
		atlas.valley = true
		_map()
		return
	var station: String = World.Fieldwork.STATIONS[task]
	if not _at(station):
		var place: String = Map.NAMES[station]
		atlas.focus(atlas.places[place],place)
		navigate.emit(KEY_M)
		return
	_waiting = station
	batch.disabled = true
	weave.disabled = true
	submit.disabled = true
	var result := Net.send_command({"cmd":"work","station":station,"task":task,"site":_site})
	if not result.is_empty():
		_reply(station,result.text)


func _reply(station: String, line: String) -> void:
	if station != _waiting:
		return
	_waiting = ""
	outcome.text = line
	feedback.text = line
	refresh()


func _recipe(parent: Control, sign_: RoundSign, name_: Label, needs: Label, action: Callable, button: Button) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	sign_.size_flags_vertical = SIZE_SHRINK_BEGIN
	row.add_child(sign_)
	var side := _column(8)
	row.add_child(side)
	_text(side, name_, "HeadLabel", UiTheme.CHALK, UiTheme.LARGE)
	_text(side, needs)
	_button(side, "", action, button, true)


func _build_kitchen() -> void:
	var column := _scrolled(_sheet(kitchen, "Craft"), 22)
	supplies.add_theme_constant_override("separation", 8)
	column.add_child(supplies)
	var bake := UiTheme.label("Shared batch")
	_recipe(column, RoundSign.new("bread", 44), bake, oven, _action.bind("batch"), batch)
	_recipe(column, craft_sign, craft_name, pattern, func(): _action(_task), weave)
	_text(column, feedback, "", UiTheme.SUN)
	var halves := _halves(column)
	var forest := _column(10)
	halves.add_child(forest)
	_text(forest, UiTheme.label("Supplies"), "HeadLabel", UiTheme.CHALK, UiTheme.LARGE)
	_text(forest, UiTheme.label("Fallen branches lie under old trees. New ones gather over a day."))
	_button(forest, "Mark nearest firewood", _mark_wood, gather)
	_button(forest, "Find grain at the mill", _route.bind("Mill"))
	var shelf := _column(10)
	halves.add_child(shelf)
	_text(shelf, UiTheme.label("Elda’s bakery"), "HeadLabel", UiTheme.CHALK, UiTheme.LARGE)
	_text(shelf, bakery)
	_button(shelf, "Find Elda on map", _find_elda)


func _find_elda() -> void:
	_find_resident("elda")


func _find_resident(id: String) -> void:
	var director = get_tree().get_first_node_in_group("resident_director")
	if director != null and director.people.has(id):
		atlas.follow_merchant(director.people[id])
		navigate.emit(KEY_M)


func _route(place: String) -> void:
	atlas.focus(atlas.places[place],place)
	navigate.emit(KEY_M)


func _mark_wood() -> void:
	var tree := World.Firewood.nearest(World.state,int(World.content.rules.day_ticks),atlas.player.global_position)
	if tree.is_empty():
		return
	atlas.focus(World.Firewood.spot(tree),"Firewood")
	navigate.emit(KEY_M)
	atlas.valley = true
	_map()


func _kitchen() -> void:
	var s := World.state
	var who := Net.local_player_id()
	var items: Dictionary = TradeRules.wallet(s,World.content,who).items
	var grain := int(items.get("grain",0))
	var fuel := int(items.get("wood",0))
	for child in supplies.get_children():
		supplies.remove_child(child)
		child.queue_free()
	for id in ["wood","grain","wool","bread"]:
		supplies.add_child(RoundSign.new(id,34))
		supplies.add_child(UiTheme.label("%d  "%items.get(id,0),"StrongLabel"))
	gather.disabled = World.Firewood.nearest(s,int(World.content.rules.day_ticks),atlas.player.global_position).is_empty()
	var shelf := Economy.stock(s,World.content,"elda","bread")
	var full := Economy.room_for(s,World.content,"elda","bread")<1
	var here := _at("Inn")
	oven.text = "One sack of grain and one bundle of firewood make two loaves. You keep one, the other goes to Elda."
	batch.disabled = not _waiting.is_empty() or (here and (grain<1 or fuel<1 or full))
	batch.text = "Find the inn" if not here else ("Shelf full" if full else ("Missing supplies" if grain<1 or fuel<1 else "Bake and share"))
	for pledge in s.promises:
		if pledge.player == who and pledge.item in ["grain","wood"] and pledge.status == PromiseRules.OPEN and int(pledge.quantity)-PromiseRules._delivered(s,pledge)>=items.get(pledge.item,0) and here and not batch.disabled:
			batch.text = "Bake using promised supplies"
	bakery.text = "On her shelf: %d bread, %d firewood, %d grain.\n"%[shelf,Economy.stock(s,World.content,"elda","wood"),Economy.stock(s,World.content,"elda","grain")]
	if s.facts.has("bakery:last"):
		var event: Dictionary = s.events[s.facts["bakery:last"]]
		var day := 1 + floori(float(event.tick)/World.content.rules.day_ticks)
		var personal: bool = event.cause >= 0 and s.events[event.cause].actor == who
		bakery.text += ("Day %d. After your delivery: " if personal else "Day %d. ") % day
		bakery.text += event.data.text
		if s.facts.get("bakery:trip",{}).get("phase")=="out":
			bakery.text += "\nMeet her and say “I give you one sack of grain.”" if grain>0 else "\nA sack of grain would save her the purchase."
	else:
		bakery.text += "Elda buys firewood. Tell her “I want to sell one bundle of firewood.”"
