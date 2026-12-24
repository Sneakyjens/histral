extends Control
## x zeigt nach Osten, z nach Süden. Markierungen sind lokale Orientierungshilfen.
const EDGE := preload("res://scripts/art3d/scenery3d.gd").BORDER
const INK := Color("493420")
const JADE := Color("176658")
const RED := Color("a03524")
const PAPER := Color("eadab9")
const NAMES := {"Inn":"Inn","Mill":"Mill","Herbs":"Herbalist"}
const TYPE := preload("res://assets/fonts/Alegreya.ttf")
var valley := false
var pin := Vector2.INF
var pin_name := ""
var _follow: Node3D
var journey_button := Button.new()
const ROUTE := Color("244f67")
const ROUTES := {"bram":Color("7c3d21"),"elda":Color("6d3e74"),"mira":ROUTE,"tess":Color("8a5a16")}
var journey_buttons: Array[Button] = [journey_button,Button.new(),Button.new(),Button.new()]
signal route_layout(compact: bool)
var _compact := false
var player: Node3D
var places := {}
var works := {}  # Baustellen der gemeinsamen Vorhaben
var _relief: Texture2D
var _terrain := {}
var _bearing := HudLabel.new(18,UiTheme.PAPER,HORIZONTAL_ALIGNMENT_CENTER)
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
		get_parent().add_child(button)
		button.size = Vector2(354,41)
		button.add_theme_font_size_override("font_size",18)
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


func refresh_journey() -> void:
	var trips := _journeys()
	if _compact != (trips.size()>1):
		_compact = trips.size()>1
		route_layout.emit(_compact)
	for i in journey_buttons.size():
		var button := journey_buttons[i]
		button.visible = i<trips.size()
		if not button.visible:
			continue
		var trip: Dictionary = trips[i]
		var id: String = trip.npc.npc_id()
		button.set_meta("traveller",id)
		button.position = Vector2(658,414-44*(trips.size()-1-i))
		button.text = "%s %s   ·   %s"%["Following" if _follow==trip.npc else "Follow",World.content.npc_name(id),trip.title]
	queue_redraw()


static func flat(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)


func scale_factor() -> float:
	return size.y / (208.0 if valley else 24.0)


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
		_bearing.text = pin_name+"   ·   "+("Reached" if diff.length()<1.6 else "%s   %d m   %s"%[heading,roundi(diff.length()),turn])


func _caption(at: Vector2, line: String, color := INK, height := 20) -> void:
	var start := at - Vector2(TYPE.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x/2,0)
	draw_string_outline(TYPE,start,line,HORIZONTAL_ALIGNMENT_LEFT,-1,height,4,PAPER)
	draw_string(TYPE,start,line,HORIZONTAL_ALIGNMENT_LEFT,-1,height,color)


func _background() -> void:
	if _relief != null and _terrain == World.state.landforms:
		return
	_terrain = World.state.landforms.duplicate(true)
	var img := Image.create(208,208,false,Image.FORMAT_RGB8)
	for row in 208:
		var prev := 0.0
		for col in 208:
			var h := Terrain3D.height(col-104,row-104)
			var tint := PAPER.lerp(Color("968660"),clampf(h/38,0,0.94))
			var shade := clampf((h-prev)*0.07,-0.13,0.12)
			if floori(h/3) != floori(prev/3):
				shade -= 0.09
			img.set_pixel(col,row,tint.lightened(shade))
			prev = h
	_relief = ImageTexture.create_from_image(img)


func _tree_mark(p: Vector2, r: float) -> void:
	draw_line(p,p+Vector2(0,r*1.35),INK,maxf(1,r*0.23))
	for i in 3:
		var y := (0.85-i*0.64)*r
		var w := r*(1.0-i*0.18)
		var tip := p+Vector2(0,y-r*1.35)
		draw_colored_polygon([p+Vector2(-w,y),tip,p+Vector2(w,y)],Color("547057"))
		draw_colored_polygon([p+Vector2(-w,y),tip,p+Vector2(0,y)],Color("85925c"))


func _draw_journey(trip: Dictionary, multiple: bool) -> void:
	var color: Color = ROUTES.get(trip.npc.npc_id(),ROUTE) if multiple else ROUTE
	var start := project(flat(trip.npc.global_position))
	var last := start
	for goal: Vector3 in trip.path:
		var point := project(flat(goal))
		if last.distance_to(point)>1:
			draw_line(last,point,PAPER,6,true)
			draw_dashed_line(last,point,color,3,7,true,true)
		last = point
	if start.distance_to(last)>18:
		draw_circle(last,7,color)
		draw_circle(last,4,PAPER)
	var diamond := PackedVector2Array([start+Vector2.UP*11,start+Vector2.RIGHT*9,start+Vector2.DOWN*11,start+Vector2.LEFT*9])
	draw_colored_polygon(diamond,color)
	draw_circle(start,4,Color("ffdb83"))


func _route_names(trips: Array) -> void:
	var occupied := [Rect2(project(flat(player.global_position))-Vector2(16,23),Vector2(32,38))]
	for trip in trips:
		var p := project(flat(trip.npc.global_position))
		occupied.append(Rect2(p-Vector2(12,12),Vector2(24,24)))
	for trip in trips:
		var start := project(flat(trip.npc.global_position))
		var id: String = trip.npc.npc_id()
		for offset in [Vector2(0,29),Vector2(0,-17),Vector2(-39,6),Vector2(39,6)]:
			var rect := Rect2(start+offset-Vector2(25,17),Vector2(50,21))
			if occupied.any(func(other): return rect.intersects(other)):
				continue
			_caption(start+offset,World.content.npc_name(id),ROUTES.get(id,ROUTE),17)
			occupied.append(rect)
			break


func _draw() -> void:
	if not is_instance_valid(player):
		return
	draw_rect(Rect2(Vector2.ZERO,size),PAPER)
	for i in 24:
		draw_rect(Rect2(Vector2.ZERO,size).grow(-i),Color(0.35,0.2,0.09,0.18*(1-i/24.0)),false,1)
	draw_rect(Rect2(Vector2.ZERO,size).grow(-8),Color("896440"),false,1)
	if valley:
		_background()
		draw_texture_rect(_relief,Rect2(size*0.5-Vector2.ONE*size.y/2,Vector2.ONE*size.y),false)
		draw_rect(Rect2(project(-Vector2.ONE*EDGE),Vector2.ONE*EDGE*2*scale_factor()),Color("80613d"),false,1)
		var road := PackedVector2Array([project(Vector2.ZERO)])
		for point in Hamlet.road():
			road.append(project(point))
		road.append(project(Hamlet.CENTER))
		draw_polyline(road,Color("8f6d45"),5,true)
		draw_polyline(road,Color("f7eccd"),3,true)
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
			draw_circle(p,r,Color("a34d2855"))
			draw_circle(p,r,RED,false,2,true)
			_caption(p+Vector2(0,r+19),feature(plan),RED)
		for house: Rect2 in Hamlet.HOUSES:
			var roof := Rect2(project(house.position),house.size*scale_factor()).grow(2)
			draw_rect(roof.grow(1),INK)
			draw_rect(roof,Color("b97d4a"))
		for pack in World.state.packs:
			var den := project(Vector2(pack.dx,pack.dz)*0.1)
			draw_circle(den,5,INK)
			for i in 4:
				draw_circle(den+Vector2.from_angle(PI*(1.14+i*0.24))*8,2.4,INK)
			_caption(den+Vector2(0,21),"Den of %s"%Fauna.wolf_name(int(pack.leader)),INK,15)
		_caption(project(Hamlet.CENTER)+Vector2(0,34),Hamlet.NAME)
		_caption(project(Vector2.ZERO)+Vector2(0,32),"Village")
	else:
		for node in get_tree().get_nodes_in_group("mapped_tree"):
			var spot := project(flat(node.global_position))
			if Rect2(Vector2.ZERO,size).grow(-25).has_point(spot):
				_tree_mark(spot,11.0)
		for obstacle in get_tree().get_nodes_in_group("mapped_fence"):
			var at := project(flat(obstacle.global_position))
			var span: Vector2 = Vector2.RIGHT.rotated(-obstacle.rotation.y)*obstacle.get_meta("span")*scale_factor()/2.0
			draw_line(at-span,at+span,Color("946c47"),2,true)
			for i in 8:
				draw_circle(at+span*(i/3.5-1),3,Color("946c47"))
		for end in Terrain3D.TRAILS:
			var path := PackedVector2Array()
			for i in 25:
				var t := i/24.0
				path.append(project(end*t+end.normalized().orthogonal()*sin(t*TAU)*end.length()*0.045))
			draw_polyline(path,Color("c4a676"),22,true)
			draw_polyline(path,Color("f7eccd"),18,true)
		for room in _rooms():
			var center := project(flat(room.global_position))
			var half := Vector2(room.half,2)*scale_factor()
			var rect := Rect2(center-half,half*2)
			draw_rect(Rect2(rect.position+Vector2(7,8),rect.size),Color("6742254e"))
			draw_rect(rect.grow(3),INK)
			draw_rect(rect,Color("b97d4a"))
			draw_rect(Rect2(rect.position+Vector2(0,half.y),Vector2(rect.size.x,half.y)),Color("91502c"))
			for i in range(-4,5):
				draw_line(center+Vector2(-half.x,i*8),center+Vector2(half.x,i*8),Color("64331880"),1)
			for side in [-1,1]:
				var edge := center+Vector2(side*half.x,0)
				draw_colored_polygon([edge+Vector2.UP*half.y,edge+Vector2.DOWN*half.y,edge-Vector2(side*22,0)],Color("7e422a"))
			draw_rect(Rect2(center-Vector2(7,half.y+4),Vector2(12,19)),INK)
			draw_rect(Rect2(center-Vector2(5,half.y+2),Vector2(8,14)),Color("ae8970"))
			_caption(center+Vector2(0,6),NAMES[room.shop],INK,21)
		for key in places:
			var p := project(places[key])
			draw_circle(p,6,INK)
			draw_circle(p,4,Color("eab358"))
			if key in ["Well","Scales"]:
				_caption(p+Vector2(0,25),key)
		for key: String in works:
			var p := project(works[key])
			draw_rect(Rect2(p-Vector2(9,9),Vector2(18,18)),INK)
			draw_rect(Rect2(p-Vector2(6,6),Vector2(12,12)),Color("b97d4a"))
			_caption(p+Vector2(0,27),key)
		var trips := _journeys()
		for trip in trips:
			_draw_journey(trip,trips.size()>1)
		if trips.size()>1:
			_route_names(trips)
	for remote in get_tree().get_nodes_in_group("remote_avatar"):
		draw_circle(project(flat(remote.global_position)),6,Color("435399"))
	# Die Gruppe sieht man auch außer Sichtweite, mit Namen
	for member: Dictionary in Net.social.party:
		if member["id"] != Net.local_player_id() and member.get("pos") is Vector3 and member["pos"].is_finite():
			var place := project(flat(member["pos"]))
			if Rect2(Vector2.ZERO,size).has_point(place):
				draw_circle(place,8,PAPER)
				draw_circle(place,6,Color("435399"))
				_caption(place+Vector2(0,24),str(member["name"]),Color("435399"),17)
	if pin != Vector2.INF:
		var point := project(pin)
		draw_line(point,point-Vector2(0,33),INK,3)
		draw_colored_polygon([point+Vector2(0,-34),point+Vector2(24,-28),point+Vector2(0,-19)],RED)
		draw_circle(point,9,RED,false,3,true)
	var pos := project(flat(player.global_position))
	var dir := Vector2.UP.rotated(-float(player._yaw))
	draw_circle(pos,11,PAPER)
	draw_circle(pos,9,JADE)
	draw_colored_polygon([pos+dir*22,pos+dir.orthogonal()*7,pos-dir.orthogonal()*7],JADE)
	var compass := Vector2(32 if valley else 87,55)
	_caption(compass-Vector2(0,18),"N")
	draw_colored_polygon([compass+Vector2(0,-12),compass+Vector2(7,12),compass,compass+Vector2(-7,12)],RED)
	var length := scale_factor()*(20 if valley else 3)
	draw_line(Vector2(24,size.y-24),Vector2(24+length,size.y-24),INK,3)
	_caption(Vector2(24+length/2,size.y-32),"20 m" if valley else "3 m",INK,16)


static func feature(plan: Dictionary) -> String:
	return "Ridge" if plan.core>0 else ("Crater" if plan.rim>0 else "Hollow")
