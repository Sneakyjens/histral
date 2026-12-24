extends Control
## x zeigt nach Osten, z nach Süden. Markierungen sind lokale Orientierungshilfen.
const EDGE := preload("res://scripts/art3d/scenery3d.gd").BORDER
const INK := UiTheme.BOARD
const LAND := Color("46685a")
const HIGH := Color("a3ad93")
const PATH := Color("d9cfae")
const ROOF := Color("a5623a")
const WOODS := Color("6f9a72")
const FRIEND := Color("8cc0e0")
const HOUSE_SIGNS := {"Inn":"mira","Mill":"bram","Herbs":"elda"}
const NAMES := {"Inn":"Inn","Mill":"Mill","Herbs":"Herbalist"}
var valley := false
var pin := Vector2.INF
var pin_name := ""
var _follow: Node3D
var journey_button := Button.new()
var journey_buttons: Array[Button] = [journey_button,Button.new(),Button.new(),Button.new()]
var trips := VBoxContainer.new()
var player: Node3D
var places := {}
var works := {}  # Baustellen der gemeinsamen Vorhaben
var _relief: Texture2D
var _terrain := {}
var _bearing := HudLabel.new(UiTheme.BODY,UiTheme.CHALK,HORIZONTAL_ALIGNMENT_CENTER)
var _elapsed := 0.0
signal marked


func setup(layer: CanvasLayer) -> void:
	player = get_tree().get_first_node_in_group("player")
	layer.add_child(_bearing)
	_bearing.place(PRESET_CENTER_TOP,Vector2(0,22))
	for room in _rooms():
		places[NAMES[room.shop]] = flat(room.to_global(Vector3(room.door_x,0,2.4)))
	places["Well"] = flat(Terrain3D.WELL)
	places["Scales"] = flat(preload("res://scripts/art3d/mill_scales.gd").PLACE)
	for id: String in Projects.ids(World.content):
		works[Projects.info(World.content, id)["name"]] = Projects.place(World.content, id)
	World.game_reset.connect(clear_pin)
	World.changed.connect(_check_wood)
	mouse_default_cursor_shape = CURSOR_CROSS
	clip_contents = true
	for button in journey_buttons:
		trips.add_child(button)
		_as_row(button)
		button.tooltip_text = "Follow this traveller"
		button.pressed.connect(_follow_journey.bind(button))
		button.hide()


## Häuser auf der Dorfkarte; Stonefold liegt außerhalb
func _rooms() -> Array:
	return get_tree().get_nodes_in_group("village_rooms").filter(func(room) -> bool: return NAMES.has(room.shop))


func _journeys() -> Array:
	var director = get_tree().get_first_node_in_group("resident_director")
	return director.journeys() if director != null and not valley else []


func _follow_journey(button: Button) -> void:
	for trip in _journeys():
		if trip.npc.npc_id()==button.get_meta("traveller",""):
			follow_merchant(trip.npc)
			return


## Zeile neben der Karte: Name links, Angabe rechts
static func row(title: String, value: String) -> Button:
	var button := Button.new()
	_as_row(button)
	button.text = title
	button.get_node("Value").text = value
	return button


static func _as_row(button: Button) -> void:
	button.theme_type_variation = "RowButton"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = FOCUS_NONE
	var value := UiTheme.label("","",UiTheme.DIM)
	value.name = "Value"
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_child(value)
	value.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	value.offset_right = -14


func refresh_journey() -> void:
	var under_way := _journeys()
	for i in journey_buttons.size():
		var button := journey_buttons[i]
		button.visible = i<under_way.size()
		if not button.visible:
			continue
		var trip: Dictionary = under_way[i]
		var id: String = trip.npc.npc_id()
		button.set_meta("traveller",id)
		button.text = World.content.npc_name(id)
		button.get_node("Value").text = "following" if _follow==trip.npc else str(trip.title).to_lower()
	queue_redraw()


static func flat(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)


func scale_factor() -> float:
	return minf(size.y / 208.0, size.x / 208.0) if valley else minf(size.y / 24.0, size.x / 27.0)


func project(point: Vector2) -> Vector2:
	return size*0.5 + point*scale_factor()


func focus(point: Vector2, title: String) -> void:
	_follow = null
	pin = point.clamp(Vector2.ONE*(-EDGE+1),Vector2.ONE*(EDGE-1))
	pin_name = title
	marked.emit()
	queue_redraw()


func _check_wood() -> void:
	if pin_name != "Firewood":
		return
	for tree in World.state.flora:
		if World.Firewood.spot(tree).is_equal_approx(pin) and World.Firewood.ready_tree(World.state,tree,int(World.content.rules.day_ticks)):
			return
	clear_pin()


func follow_merchant(npc: Node3D) -> void:
	valley = false
	focus(flat(npc.global_position),World.content.npc_name(npc.npc_id()))
	_follow = npc


func clear_pin() -> void:
	_follow = null
	pin = Vector2.INF
	pin_name = ""
	_bearing.hide()
	marked.emit()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = (event.position-size*0.5)/scale_factor()
		if maxf(absf(point.x),absf(point.y)) > EDGE:
			return
		if not valley:
			for trip in _journeys():
				if project(flat(trip.npc.global_position)).distance_to(event.position)<14:
					follow_merchant(trip.npc)
					accept_event()
					return
			for room in _rooms():
				if room.contains(Vector3(point.x,0,point.y)):
					focus(places[NAMES[room.shop]],NAMES[room.shop])
					accept_event()
					return
		var title := "Waypoint"
		if not valley:
			for key: String in works:
				if works[key].distance_to(point) < 1.2:
					title = key
					point = works[key]
		elif Hamlet.CENTER.distance_to(point) < 12.0:
			title = Hamlet.NAME
			point = Hamlet.CENTER
		focus(point,title)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		clear_pin()
	accept_event()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.15 or not is_instance_valid(player):
		return
	_elapsed = 0.0
	if is_instance_valid(_follow):
		var current := flat(_follow.global_position)
		if current != pin:
			pin = current
			marked.emit()
	if is_visible_in_tree():
		refresh_journey()
	if is_visible_in_tree() and not Net.social.party.is_empty():
		queue_redraw()
	if pin == Vector2.INF:
		return
	var diff := pin-flat(player.global_position)
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var menu := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	_bearing.visible = not get_tree().get_first_node_in_group("blocks_pause").visible and not (box and box.is_open) and not (menu and menu.is_open())
	if _bearing.visible:
		var sector := roundi(atan2(diff.x,-diff.y)*4.0/PI)
		var heading: String = ["N","NE","E","SE","S","SW","W","NW"][posmod(sector,8)]
		var angle := wrapf(atan2(diff.x,-diff.y)+float(player._yaw),-PI,PI)
		var turn := "Ahead" if absf(angle)<0.35 else ("Behind" if absf(angle)>2.65 else ("Left" if angle<0 else "Right"))
		_bearing.text = "# "+pin_name+"\n"+("Reached" if diff.length()<1.6 else "%s, %d m, %s"%[heading,roundi(diff.length()),turn.to_lower()])


func _caption(at: Vector2, line: String, color := UiTheme.CHALK, height := UiTheme.SMALL) -> void:
	var face := UiTheme.strong_font()
	var start := at - Vector2(face.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x/2,0)
	draw_string_outline(face,start,line,HORIZONTAL_ALIGNMENT_LEFT,-1,height,6,INK)
	draw_string(face,start,line,HORIZONTAL_ALIGNMENT_LEFT,-1,height,color)


func _sign_at(at: Vector2, kind: String, width: float) -> void:
	RoundSign.paint(self,kind,at-Vector2(width,width)/2.0,width)


func _background() -> void:
	if _relief != null and _terrain == World.state.landforms:
		return
	_terrain = World.state.landforms.duplicate(true)
	var img := Image.create(208,208,false,Image.FORMAT_RGB8)
	for row in 208:
		var prev := 0.0
		for col in 208:
			var h := Terrain3D.height(col-104,row-104)
			var tint := LAND.lerp(HIGH,clampf(h/38,0,0.94))
			var shade := clampf((h-prev)*0.07,-0.13,0.12)
			if floori(h/3) != floori(prev/3):
				shade -= 0.09
			img.set_pixel(col,row,tint.lightened(shade))
			prev = h
	_relief = ImageTexture.create_from_image(img)


func _tree_mark(p: Vector2, r: float) -> void:
	draw_circle(p+Vector2(r*0.15,r*0.2),r,Color(INK,0.35),true,-1,true)
	draw_circle(p,r,WOODS.darkened(0.25),true,-1,true)
	draw_circle(p-Vector2(r,r)*0.2,r*0.65,WOODS,true,-1,true)


func _draw_journey(trip: Dictionary) -> void:
	var color: Color = RoundSign.PEOPLE.get(trip.npc.npc_id(),FRIEND)
	var start := project(flat(trip.npc.global_position))
	var last := start
	for goal: Vector3 in trip.path:
		var point := project(flat(goal))
		if last.distance_to(point)>1:
			draw_line(last,point,INK,7,true)
			draw_dashed_line(last,point,color.lightened(0.35),3,7,true,true)
		last = point
	if start.distance_to(last)>18:
		draw_circle(last,7,INK,true,-1,true)
		draw_circle(last,5,color.lightened(0.35),true,-1,true)
	_sign_at(start,trip.npc.npc_id(),28)


func _draw() -> void:
	if not is_instance_valid(player):
		return
	draw_rect(Rect2(Vector2.ZERO,size),UiTheme.BOARD if valley else LAND)
	if valley:
		_background()
		draw_texture_rect(_relief,Rect2(project(-Vector2.ONE*104),Vector2.ONE*208*scale_factor()),false)
		var road := PackedVector2Array([project(Vector2.ZERO)])
		for point in Hamlet.road():
			road.append(project(point))
		road.append(project(Hamlet.CENTER))
		draw_polyline(road,PATH,3,true)
		for tree in World.state.flora:
			if tree.has("dead"):
				continue
			var p := project(Vector2(tree.x,tree.z)*0.1)
			var r := 2.0+minf(4.0,tree.age/100.0)
			_tree_mark(p,r)
		for site in World.state.landforms:
			var plan: Dictionary = World.state.landforms[site].plan
			var p := project(Terrain3D.Land.SITES[site])
			var r: float = plan.radius*scale_factor()
			draw_circle(p,r,Color(UiTheme.SUN,0.25))
			draw_circle(p,r,UiTheme.SUN,false,2,true)
			_caption(p+Vector2(0,r+19),feature(plan))
		for house: Rect2 in Hamlet.HOUSES:
			var roof := Rect2(project(house.position),house.size*scale_factor()).grow(2)
			draw_rect(roof.grow(1),INK)
			draw_rect(roof,ROOF)
		for pack in World.state.packs:
			var den := project(Vector2(pack.dx,pack.dz)*0.1)
			_sign_at(den,"paw",26)
			_caption(den+Vector2(0,29),"Den of %s"%Fauna.wolf_name(int(pack.leader)))
		_caption(project(Hamlet.CENTER)+Vector2(0,24),Hamlet.NAME)
		_caption(project(Vector2.ZERO)+Vector2(0,32),"Village")
	else:
		for node in get_tree().get_nodes_in_group("mapped_tree"):
			var spot := project(flat(node.global_position))
			if Rect2(Vector2.ZERO,size).grow(-25).has_point(spot):
				_tree_mark(spot,11.0)
		for obstacle in get_tree().get_nodes_in_group("mapped_fence"):
			var at := project(flat(obstacle.global_position))
			var span: Vector2 = Vector2.RIGHT.rotated(-obstacle.rotation.y)*obstacle.get_meta("span")*scale_factor()/2.0
			draw_line(at-span,at+span,PATH.darkened(0.35),2,true)
			for i in 8:
				draw_circle(at+span*(i/3.5-1),3,PATH.darkened(0.35))
		for end in Terrain3D.TRAILS:
			var path := PackedVector2Array()
			for i in 25:
				var t := i/24.0
				path.append(project(end*t+end.normalized().orthogonal()*sin(t*TAU)*end.length()*0.045))
			draw_polyline(path,PATH.darkened(0.1),18,true)
		for room in _rooms():
			var center := project(flat(room.global_position))
			var half := Vector2(room.half,2)*scale_factor()
			var rect := Rect2(center-half,half*2)
			draw_rect(Rect2(rect.position+Vector2(7,8),rect.size),Color(INK,0.4))
			draw_rect(rect.grow(2),INK)
			draw_rect(rect,ROOF)
			draw_rect(Rect2(rect.position+Vector2(0,half.y),Vector2(rect.size.x,half.y)),ROOF.darkened(0.22))
			_sign_at(center,HOUSE_SIGNS[room.shop],46)
			_caption(center+Vector2(0,half.y+20),NAMES[room.shop])
		for key in places:
			var p := project(places[key])
			if key in ["Well","Scales"]:
				draw_circle(p,6,INK,true,-1,true)
				draw_circle(p,4,UiTheme.CHALK,true,-1,true)
				_caption(p+Vector2(0,25),key)
		for key: String in works:
			var p := project(works[key])
			draw_rect(Rect2(p-Vector2(9,9),Vector2(18,18)),INK)
			draw_rect(Rect2(p-Vector2(6,6),Vector2(12,12)),ROOF)
			_caption(p+Vector2(0,27),key)
		for trip in _journeys():
			_draw_journey(trip)
	for remote in get_tree().get_nodes_in_group("remote_avatar"):
		draw_circle(project(flat(remote.global_position)),6,FRIEND)
	# Die Gruppe sieht man auch außer Sichtweite, mit Namen
	for member: Dictionary in Net.social.party:
		if member["id"] != Net.local_player_id() and member.get("pos") is Vector3 and member["pos"].is_finite():
			var place := project(flat(member["pos"]))
			if Rect2(Vector2.ZERO,size).has_point(place):
				draw_circle(place,8,INK)
				draw_circle(place,6,FRIEND)
				_caption(place+Vector2(0,24),str(member["name"]))
	if pin != Vector2.INF:
		var point := project(pin)
		draw_line(point,point-Vector2(0,33),INK,3)
		draw_colored_polygon([point+Vector2(0,-34),point+Vector2(24,-28),point+Vector2(0,-19)],UiTheme.SUN)
		draw_circle(point,9,UiTheme.SUN,false,3,true)
	var pos := project(flat(player.global_position))
	var dir := Vector2.UP.rotated(-float(player._yaw))
	draw_circle(pos,11,INK,true,-1,true)
	draw_colored_polygon([pos+dir*25,pos+dir.orthogonal()*10,pos-dir.orthogonal()*10],INK)
	draw_circle(pos,8,UiTheme.CHALK,true,-1,true)
	draw_colored_polygon([pos+dir*20,pos+dir.orthogonal()*7,pos-dir.orthogonal()*7],UiTheme.CHALK)
	var margin := maxf(0.0,(size.y-size.x)/2.0) if valley else 0.0  # im Tal ist die Karte quadratisch
	var compass := Vector2(size.x-34,55+margin)
	var foot := size.y-margin-24
	_caption(compass-Vector2(0,18),"N")
	draw_colored_polygon([compass+Vector2(0,-12),compass+Vector2(7,12),compass,compass+Vector2(-7,12)],UiTheme.CHALK)
	var length := scale_factor()*(20 if valley else 3)
	draw_line(Vector2(24,foot),Vector2(24+length,foot),UiTheme.CHALK,3)
	_caption(Vector2(24+length/2,foot-9),"20 m" if valley else "3 m")


static func feature(plan: Dictionary) -> String:
	return "Ridge" if plan.core>0 else ("Crater" if plan.rim>0 else "Hollow")
