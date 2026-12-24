extends Node3D
## Dasselbe lokale Koordinatensystem für Tür, Kamera, Möbel und Interaktion.
const ACTION := {"Inn":"Bake a loaf  ·  1 grain", "Mill":"Read Bram’s ledger", "Herbs":"Take Elda’s herb bundle", "Dairy":"Read the tally board"}
const TITLE := {"Inn":"Bread oven", "Mill":"Bram’s ledger", "Herbs":"Drying rack", "Dairy":"Tally board"}
var shop: String
var half: float
var door_x: float
var hinge := Node3D.new()
var _body := StaticBody3D.new()
var _bundle := Node3D.new()
var loaves: Array[Node3D] = []


func _ready() -> void:
	add_to_group("village_rooms")
	add_child(hinge)
	add_child(_body)
	add_child(_bundle)
	preload("res://scripts/art3d/interior.gd").new().furnish(self, _bundle)
	Net.work_reply.connect(_reply)
	if shop in ["Herbs", "Dairy"]:
		if shop == "Herbs":
			_bread_shelf()
		else:
			_cheese_shelf()
		World.changed.connect(_show_stock)
		_show_stock()


func _bread_shelf() -> void:
	var shelf := preload("res://scripts/art3d/village_mesh.gd").new()
	shelf.box(Vector3(-0.02,0.65,-0.87),Vector3(1.63,0.065,0.39),shelf.OAK)
	for side in [-1,1]:
		shelf.box(Vector3(side*0.74,0.53,-0.93),Vector3(0.055,0.24,0.20))
	shelf.finish(self)
	for i in 10:
		var loaf := Node3D.new()
		loaf.position = Vector3((i%5-2)*0.303,0.752+0.134*floori(i/5.0),-0.847)
		var bread := MeshInstance3D.new()
		var shape := SphereMesh.new()
		shape.radius = 0.136
		shape.height = 0.16
		shape.radial_segments = 16
		shape.rings = 7
		bread.mesh = shape
		var crust := StandardMaterial3D.new()
		crust.albedo_color = Color("c57a34").lightened(0.035*(i%3))
		bread.material_override = crust
		loaf.add_child(bread)
		for j in [-1,0,1]:
			shelf.box(Vector3(j*0.052,0.072-absf(j)*0.006,0.026),Vector3(0.012,0.008,0.082),Color("efbb72"),"paint")
		shelf.finish(loaf)
		add_child(loaf)
		loaves.append(loaf)


func _cheese_shelf() -> void:
	var craft := preload("res://scripts/art3d/village_mesh.gd").new()
	for i in int(World.content.items.shops.hazel.stock.cheese.max):
		var wheel := Node3D.new()
		wheel.position = Vector3(-1.95+(i%3)*0.42,0.96+0.15*floori(i/3.0),-1.3)
		craft.piece("round",Vector3(0,0.07,0),Vector3(0.36,0.14,0.36),Color("dca84a").lightened(0.05*(i%3)),"rough_plaster_broken")
		craft.piece("round",Vector3(0,0.07,0),Vector3(0.368,0.05,0.368),Color("b9793a"),"rough_plaster_broken")
		craft.finish(wheel)
		add_child(wheel)
		loaves.append(wheel)


func _show_stock() -> void:
	if shop == "Dairy":
		var ready := int(World.state.stocks.get("hazel",{}).get("cheese",World.content.items.shops.hazel.stock.cheese.start))
		for i in loaves.size():
			loaves[i].visible = i < ready
		return
	var stock: int = World.state.stocks.get("elda",{}).get("bread",World.content.items.shops.elda.stock.bread.start)
	for i in loaves.size():
		loaves[i].visible = i < stock


func solid(at: Transform3D, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = size
	shape.shape = bounds
	shape.transform = at
	_body.add_child(shape)


func contains(point: Vector3) -> bool:
	var p := to_local(point)
	return absf(p.x) < half and absf(p.z) < 2.0 or (absf(p.x-door_x) < 0.72 and absf(p.z-2.0) < 0.38)


func _near(point: Vector3) -> bool:
	var p := to_local(point)
	return absf(p.x-door_x) < 0.89 and absf(p.z-2.0) < 1.65


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var approaching := _near(player.global_position)
	for remote in get_tree().get_nodes_in_group("remote_avatar"):
		approaching = approaching or _near(remote.global_position)
	hinge.rotation.y = move_toward(hinge.rotation.y, 1.58 if approaching else 0.0, delta * 6.8)
	if shop == "Herbs":
		var duration := int(World.content.rules.get("day_ticks", 36))
		_bundle.visible = World.state.tick - int(World.state.facts.get(Net.local_player_id() + ":herb_tick", -duration)) >= duration


func in_reach(point: Vector3, tolerance := 0.0) -> bool:
	return to_local(point).distance_to(Vector3(0,0,-1.05)) < 2.04 + tolerance


func _visible_to(player: Node3D) -> bool:
	var target := Vector3(0,1.31,-1.13) if shop == "Inn" else Vector3(0,1.05,-1.21)
	return player.sees_station(to_global(target))


func _available() -> bool:
	return shop != "Herbs" or _bundle.visible


func can_use(player: Node3D) -> bool:
	return contains(player.global_position) and in_reach(player.global_position) and _visible_to(player) and _available()


func hint(player: Node3D) -> String:
	var name_: String = {"Inn":"the oven", "Mill":"Bram’s ledger", "Herbs":"the drying rack", "Dairy":"the tally board"}[shop]
	if not _visible_to(player):
		return "Hold right mouse to look at " + name_
	if not in_reach(player.global_position):
		return "Approach " + name_
	var extra := "    K   ·   Shared batch" if shop=="Inn" else ""
	var who := Net.local_player_id()
	if shop == "Herbs" and TradeRules.count(World.state,World.content,who,"wool_wrap")==0:
		extra = "    C   ·   Make a shawl"
	if shop == "Mill" and not World.Fieldwork.pending(World.state,who).is_empty():
		extra = "    C   ·   File a survey"
	if not _available():
		return "Drying rack   ·   Fresh herbs are drying" + extra
	return "E   ·   " + str(ACTION[shop]) + extra


func _free() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	var menu := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	return box != null and not box.is_open and (journal == null or not journal.visible) and (menu == null or not menu.is_open())


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not _free():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not can_use(player):
		return
	get_viewport().set_input_as_handled()
	var reply := Net.send_command({"cmd":"work", "station":shop})
	if not reply.is_empty():
		_reply(shop, reply.text)


func _reply(station: String, line: String) -> void:
	if station != shop or not _free():
		return
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	box.open(TITLE[shop], [line])
