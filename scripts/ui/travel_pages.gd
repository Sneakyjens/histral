extends Control
## Inventar und Karte teilen sich das Fenster und die Eingabesperre der Chronik.
const Map := preload("res://scripts/ui/valley_map.gd")
const NOTES := {
	"bread":"Bake more at the inn with one sack of grain.",
	"fish":"Smoked at the mill. A filling meal for the road.",
	"grain":"Bake a loaf at the inn or bring the grain to Elda.",
	"cheese":"Made by Hazel in Stonefold. Tess brings it down to the inn.",
	"herbs":"Give these to a sick neighbour to help them recover.",
	"wool":"Use two balls to make a shawl at the herbalist’s rack. Open Character with C.",
	"wool_wrap":"Made from two balls of wool. Worn automatically on your shoulders.",
	"blanket":"Woven from wool at the herbalist’s rack. A generous gift for a neighbour.",
	"wood":"Gather fallen branches by mature trees. Press K to bake a shared batch or offer wood to Elda."
}
var atlas := Map.new()
var bag := Control.new()
var page := Control.new()
var kitchen := Control.new()
var supplies := Label.new()
var oven := Label.new()
var bakery := Label.new()
var feedback := Label.new()
var batch := Button.new()
var gather := Button.new()
var character := Control.new()
var vitals := Label.new()
var equipment := Label.new()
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
var tabs := {}
var _health := ""
var combat: CombatController
signal navigate(key: int)


func _place(parent: Control, child: Control, rect: Rect2) -> void:
	parent.add_child(child)
	child.position = rect.position
	child.size = rect.size


func _label(parent: Control, label: Label, rect: Rect2, line: String, height: int, color := UiTheme.PAPER) -> void:
	label.text = line
	label.add_theme_font_size_override("font_size",height)
	label.add_theme_color_override("font_color",color)
	if height >= 26:
		label.theme_type_variation = "VoiceLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(parent,label,rect)


func _button(parent: Control, rect: Rect2, line: String, action: Callable, button := Button.new()) -> void:
	button.text = line
	button.pressed.connect(action)
	_place(parent,button,rect)


func setup(layer: CanvasLayer) -> void:
	set_anchors_preset(PRESET_CENTER)
	offset_left = -540
	offset_right = 540
	offset_top = -318
	offset_bottom = 318
	combat = layer.get_parent().get_node("Combat")
	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel",UiTheme.frame(Color("201e19"),0.99,10))
	_place(self,frame,Rect2(Vector2.ZERO,size))
	for key in [KEY_I,KEY_M,KEY_C]:
		var tab := Button.new()
		tabs[key] = tab
		tab.toggle_mode = true
		_button(self,Rect2(34+(tabs.size()-1)*172,24,164,44),{KEY_I:"I    Inventory",KEY_M:"M    Map",KEY_C:"C    Character"}[key],navigate.emit.bind(key),tab)
	_button(self,Rect2(550,24,144,44),"J    Journal",navigate.emit.bind(KEY_J))
	_button(self,Rect2(908,24,138,44),"Esc    Close",navigate.emit.bind(0))
	tabs[KEY_K] = Button.new()
	tabs[KEY_K].toggle_mode = true
	_button(self,Rect2(702,24,164,44),"K    Craft",navigate.emit.bind(KEY_K),tabs[KEY_K])
	_place(self,kitchen,Rect2(34,90,1012,512))
	_build_kitchen()
	_place(self,character,Rect2(34,90,1012,512))
	_build_character()
	Net.work_reply.connect(_reply)
	World.game_reset.connect(_reset)
	_place(self,bag,Rect2(34,90,1012,512))
	_place(self,page,Rect2(34,90,1012,512))
	_label(bag,Label.new(),Rect2(0,0,400,58),"Your belongings",38)
	_label(bag,balance,Rect2(390,14,240,40),"",22,UiTheme.AMBER)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(bag,status,Rect2(0,458,620,48),"",19,UiTheme.PAPER_DIM)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",UiTheme.frame(UiTheme.INK,0.95))
	_place(bag,panel,Rect2(658,0,354,512))
	_label(panel,Label.new(),Rect2(28,30,295,36),"ITEM DETAILS",16,UiTheme.AMBER)
	_label(panel,title,Rect2(28,69,298,80),"",32)
	_label(panel,detail,Rect2(28,154,298,272),"",20)
	_button(panel,Rect2(28,435,298,48),"Eat",_consume,eat)
	_button(panel,Rect2(28,435,298,48),"Find drying rack",_find,find_place)
	for id: String in World.content.items.items:
		var row := Button.new()
		row.toggle_mode = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size",21)
		row.pressed.connect(_select.bind(id))
		rows[id] = row
		bag.add_child(row)
		var name_label := Label.new()
		name_label.name = "Item"
		name_label.mouse_filter = MOUSE_FILTER_IGNORE
		_label(row,name_label,Rect2(74,21,178,38),item_name(id),20)
		var count := Label.new()
		count.name = "Count"
		count.mouse_filter = MOUSE_FILTER_IGNORE
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_label(row,count,Rect2(235,21,55,30),"",20,UiTheme.AMBER)
		var glyph := preload("res://scripts/ui/cargo_glyph.gd").new()
		glyph.item = id
		glyph.mouse_filter = MOUSE_FILTER_IGNORE
		_place(row,glyph,Rect2(12,9,52,52))
	_place(page,atlas,Rect2(0,0,630,512))
	atlas.setup(layer)
	atlas.marked.connect(_location)
	atlas.route_layout.connect(_route_layout)
	_button(page,Rect2(658,0,354,46),"",_toggle,zoom)
	_place(page,targets,Rect2(658,60,354,250))
	targets.add_theme_constant_override("separation",4)
	_label(page,location,Rect2(658,308,354,100),"",19)
	_button(page,Rect2(658,462,354,46),"Clear waypoint",atlas.clear_pin,remove)
	var instructions := Label.new()
	_label(page,instructions,Rect2(658,420,354,32),"Click the map to set a waypoint.",17,UiTheme.PAPER_DIM)
	atlas.journey_button.visibility_changed.connect(func(): instructions.visible = not atlas.journey_button.visible)
	hide()


func show_page(key: int) -> void:
	show()
	for k in tabs:
		tabs[k].set_pressed_no_signal(k == key)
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
	zoom.text = "Valley    ·    Zoom in to village" if atlas.valley else "Village    ·    Zoom out to valley"
	var spots := {"Village":Vector2.ZERO,Hamlet.NAME:Hamlet.CENTER} if atlas.valley else atlas.places.duplicate()
	if atlas.valley:
		for site in World.state.landforms:
			var suffix := "   ·   Visited" if World.Fieldwork.visited(World.state,Net.local_player_id(),site) else "   ·   Unvisited"
			spots[site.capitalize()+" "+Map.feature(World.state.landforms[site].plan)+suffix] = Terrain3D.Land.SITES[site]
	for key in spots:
		var b := Button.new()
		b.text = "%s     ·     %d m"%[key,roundi(Map.flat(atlas.player.global_position).distance_to(spots[key]))]
		b.custom_minimum_size.y = 32 if atlas._compact else 44
		b.pressed.connect(atlas.focus.bind(spots[key],key.get_slice("   ·   ",0)))
		targets.add_child(b)
	_location()
	atlas.refresh_journey()


func _route_layout(compact: bool) -> void:
	targets.size.y = 180 if compact else 250
	for b in targets.get_children():
		b.custom_minimum_size.y = 32 if compact else 44
	location.position.y = 251 if compact else 308
	location.add_theme_font_size_override("font_size",17 if compact else 19)


func _location() -> void:
	remove.disabled = atlas.pin == Vector2.INF
	var p := Map.flat(atlas.player.global_position)
	location.text = "Green arrow   ·   You and your view"
	if not remove.disabled:
		location.text += "\nRed flag   ·   %s   ·   %d m"%[atlas.pin_name,roundi(p.distance_to(atlas.pin))]
	if not Rect2(Vector2.ZERO,atlas.size).has_point(atlas.project(p)):
		location.text += "\nYou are outside this view."
	elif not remove.disabled and not Rect2(Vector2.ZERO,atlas.size).has_point(atlas.project(atlas.pin)):
		location.text += "\nYour flag is outside this view."
	if Net.is_online():
		location.text += "\nBlue dots   ·   Other players"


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
	for id in rows:
		var row: Button = rows[id]
		var count := int(wallet.items.get(id,0))
		row.visible = count > 0
		if not row.visible:
			continue
		var i := list.size()
		row.position = Vector2((i%2)*320,66+(i/2)*77)
		row.size = Vector2(310,70)
		row.get_node("Count").text = "× %d"%count
		list.append(id)
	balance.text = "%d coins"%wallet.coins
	if selected not in list:
		selected = "" if list.is_empty() else list[0]
	for id in rows:
		rows[id].set_pressed_no_signal(id == selected)
		rows[id].get_node("Item").add_theme_color_override("font_color",UiTheme.AMBER if selected == id else UiTheme.PAPER)
	eat.hide()
	find_place.visible = selected in ["","herbs","grain"]
	find_place.text = "Find the inn" if selected == "grain" else "Find the herbalist"
	if selected.is_empty():
		title.text = "An empty bag"
		detail.text = "Try the drying rack in the herbalist’s house, or ask Bram at the mill for grain."
		status.text = "Open the map with M to find the shops."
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
		detail.text += "\n\nWorn   ·   "+str(info.slot).capitalize()
		if info.bonus.has("max_hp"):
			detail.text += "\n+%d maximum health"%info.bonus.max_hp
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
		detail.text += "\n\nBuyer   ·   %s   ·   %d %s"%[", ".join(buyers),price,"coin" if price==1 else "coins"]
	eat.set_meta("promised",required>=int(wallet.items[selected]))
	_health = ""
	_update_health()


func _process(_delta: float) -> void:
	if character.is_visible_in_tree():
		vitals.text = "Health    %d / %d"%[combat._my_hp,combat._max_hp]
	if bag.is_visible_in_tree() and not selected.is_empty():
		_update_health()


func _update_health() -> void:
	var line := "Health    %d / %d"%[combat._my_hp,combat._max_hp]
	if _health == line:
		return
	_health = line
	status.text = line
	eat.disabled = combat._my_hp >= combat._max_hp
	eat.text = "Full health" if eat.disabled else ("Eat promised food" if eat.get_meta("promised",false) else "Eat one")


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


func _build_character() -> void:
	var left := Panel.new()
	left.add_theme_stylebox_override("panel",UiTheme.frame(Color("172421"),1.0))
	_place(character,left,Rect2(0,0,412,512))
	_label(left,standing,Rect2(30,18,350,44),"",32)
	_label(left,vitals,Rect2(30,64,350,30),"",19,UiTheme.AMBER)
	_label(left,equipment,Rect2(30,94,350,84),"",17,UiTheme.PAPER_DIM)
	_label(left,Label.new(),Rect2(30,184,350,26),"SKILLS GROW BY DOING",16,UiTheme.AMBER)
	_place(left,skill_list,Rect2(30,214,352,284))
	_label(character,Label.new(),Rect2(454,0,540,48),"Weaving",32)
	_label(character,pattern,Rect2(454,56,530,99),"",20)
	_button(character,Rect2(454,155,520,45),"",func(): _action(_task),weave)
	_label(character,Label.new(),Rect2(454,226,540,48),"Survey the valley",32)
	_label(character,field_notes,Rect2(454,282,540,99),"",20)
	_button(character,Rect2(454,383,520,45),"",_action.bind("report"),submit)
	_label(character,outcome,Rect2(454,447,535,64),"",19,UiTheme.AMBER)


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
	var items: Dictionary = TradeRules.wallet(s,World.content,who).items
	var gear := PackedStringArray()
	for id in items:
		var info: Dictionary = World.content.items.items.get(id,{})
		if info.has("slot") and items[id]>0:
			gear.append(item_name(id)+(" +%d health"%info.bonus.max_hp if info.bonus.has("max_hp") else " +%d damage"%info.bonus.damage))
	equipment.text = "No gear yet" if gear.is_empty() else "Worn: "+", ".join(gear)
	standing.text = Skills.standing_name(World.content,Skills.standing(s,World.content,who))
	var abroad := Skills.standing_name(World.content,Skills.standing(s,World.content,who,"","stonefold"))
	if abroad!=standing.text:
		standing.text += "   ·   %s in %s"%[abroad,Hamlet.NAME]
	standing.add_theme_font_size_override("font_size",32 if abroad==standing.text else 21)
	skill_list.refresh()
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
	pattern.text = "Woollen shawl    %d / 2 wool     ·     +%d maximum health\n%s"%[wool,World.content.items.items.wool_wrap.bonus.max_hp,"Mira sells wool near the inn." if wool<2 else "Make it at the drying rack in the herbalist’s house."]
	if owned:
		pattern.text = "Your shawl adds %d maximum health.\nWoven blanket    %d / %d wool     ·     Elda and Bram pay %d coins"%[World.content.items.items.wool_wrap.bonus.max_hp,wool,need,TradeRules.sell_price(World.content,"blanket")]
	if promised>0:
		pattern.text += "\nAlready promised    %d"%promised
	weave.disabled = (owned and wool<need) or not _waiting.is_empty()
	if wool<need:
		weave.text = "Not enough wool for a blanket" if owned else "Find Mira’s inn"
	elif not here:
		weave.text = "Find the herbalist"
	elif wool-promised<need:
		weave.text = "Use promised wool"
	else:
		weave.text = "%s   ·   %d wool"%["Weave blanket" if owned else "Make shawl",need]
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
		submit.text = "View valley map"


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
	if kitchen.is_visible_in_tree():
		_kitchen()
	if character.is_visible_in_tree():
		_character()


func _build_kitchen() -> void:
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",UiTheme.frame(Color("172421"),1.0))
	_place(kitchen,panel,Rect2(0,0,412,512))
	_label(panel,Label.new(),Rect2(28,26,354,55),"Woodland supplies",34)
	_label(panel,supplies,Rect2(28,94,354,82),"",21,UiTheme.AMBER)
	_label(panel,Label.new(),Rect2(28,183,354,127),"Look for fallen branches under mature trees. Press E nearby to collect a bundle. New branches accumulate over a day.",20)
	_button(panel,Rect2(28,320,354,48),"Mark nearest firewood",_mark_wood,gather)
	_button(panel,Rect2(28,381,354,48),"Find grain at the mill",_route.bind("Mill"))
	_button(panel,Rect2(28,442,354,48),"Woollen shawl   ·   C",navigate.emit.bind(KEY_C))
	_label(kitchen,Label.new(),Rect2(454,0,540,48),"The shared oven",34)
	_label(kitchen,oven,Rect2(454,60,530,99),"",20)
	_button(kitchen,Rect2(454,164,518,46),"",_action.bind("batch"),batch)
	_label(kitchen,Label.new(),Rect2(454,248,275,48),"Elda’s bakery",30)
	_button(kitchen,Rect2(746,248,226,42),"Find Elda on map",_find_elda)
	_label(kitchen,bakery,Rect2(454,304,530,128),"",20)
	_label(kitchen,feedback,Rect2(454,441,530,70),"",19,UiTheme.AMBER)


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
	supplies.text = "Firewood     × %d\nGrain            × %d\nBread            × %d"%[fuel,grain,items.get("bread",0)]
	gather.disabled = World.Firewood.nearest(s,int(World.content.rules.day_ticks),atlas.player.global_position).is_empty()
	var shelf := Economy.stock(s,World.content,"elda","bread")
	var full := Economy.room_for(s,World.content,"elda","bread")<1
	var here := _at("Inn")
	oven.text = "1 sack of grain   +   1 bundle of firewood\nBake two loaves at the inn. Keep one and send one to Elda. Press E at the oven for a single loaf using grain alone."
	batch.disabled = not _waiting.is_empty() or (here and (grain<1 or fuel<1 or full))
	batch.text = "Find the inn" if not here else ("Shelf full" if full else ("Missing supplies" if grain<1 or fuel<1 else "Bake and share"))
	for pledge in s.promises:
		if pledge.player == who and pledge.item in ["grain","wood"] and pledge.status == PromiseRules.OPEN and int(pledge.quantity)-PromiseRules._delivered(s,pledge)>=items.get(pledge.item,0) and here and not batch.disabled:
			batch.text = "Bake using promised supplies"
	bakery.text = "Bread   %d     ·     Firewood   %d     ·     Grain   %d\n"%[shelf,Economy.stock(s,World.content,"elda","wood"),Economy.stock(s,World.content,"elda","grain")]
	if s.facts.has("bakery:last"):
		var event: Dictionary = s.events[s.facts["bakery:last"]]
		var day := 1 + floori(float(event.tick)/World.content.rules.day_ticks)
		var personal: bool = event.cause >= 0 and s.events[event.cause].actor == who
		bakery.text += ("Day %d · After your delivery\n" if personal else "Day %d · Last decision\n") % day
		bakery.text += event.data.text
		if s.facts.get("bakery:trip",{}).get("phase")=="out":
			bakery.text += "\nMeet her and say “I give you one sack of grain.”" if grain>0 else "\nA sack of grain would save her the purchase."
	else:
		bakery.text += "Elda buys firewood. Tell her “I want to sell one bundle of firewood.”"
