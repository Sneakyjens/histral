extends Node3D
## Baustellen der gemeinsamen Vorhaben. Jede Gabe setzt ein Bauteil dazu, der Stand kommt aus dem Weltzustand.
const Craft := preload("res://scripts/art3d/village_mesh.gd")
const SACK := Color("bd9764")
var sites := {}  # id -> {"node", "built", "shown", "shape", "fire"}
var _prompt := Label3D.new()
var _near := ""
var _elapsed := 0.0


func _ready() -> void:
	add_to_group("village_projects")
	for id: String in Projects.ids(World.content):
		_open_site(id)
	UiTheme.world_label(_prompt, 34)
	add_to_group("actions")
	_prompt.no_depth_test = true
	_prompt.hide()
	add_child(_prompt)
	World.changed.connect(_refresh)
	_refresh()


func _open_site(id: String) -> void:
	var at := Projects.place(World.content, id)
	var node := Node3D.new()
	node.position = Vector3(at.x, Terrain3D.height(at.x, at.y), at.y)
	node.rotation.y = -PI / 2.0 if id == "granary" else 0.0
	add_child(node)
	var size := Vector3(2.3, 1.3, 2.1) if id == "granary" else Vector3(1.6, 1.3, 1.6)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	shape.position.y = size.y / 2.0
	body.add_child(shape)
	node.add_child(body)
	CombatObstacles.add_box(node.position, Vector2(size.x, size.z), node.rotation.y)
	var built := Node3D.new()
	node.add_child(built)
	sites[id] = {"node": node, "built": built, "shown": [], "shape": shape, "fire": _fire(node) if id == "watchfire" else null}


func _refresh() -> void:
	for id: String in sites:
		var now := Projects.entry(World.state, id)
		var done := Projects.is_done(World.state, id)
		var look := [int(now["have"].get("wood", 0)), int(now["store"]) if done else int(now["have"].get("grain", 0)), done]
		var site: Dictionary = sites[id]
		if site["fire"] != null:
			site["fire"].visible = Projects.is_lit(World.state)
		if look == site["shown"]:
			continue
		site["shown"] = look
		for child in site["built"].get_children():
			child.queue_free()
		var craft := Craft.new()
		if id == "granary":
			_granary(site["built"], craft, look[0], look[1], done)
		else:
			_watchfire(craft, look[0], look[1], done)
		if not done:
			_plot(craft, Vector2(1.15, 1.05) if id == "granary" else Vector2(0.8, 0.8))
		craft.finish(site["built"])
		var box := (site["shape"] as CollisionShape3D).shape as BoxShape3D
		box.size.y = 2.9 if done else 1.3
		site["shape"].position.y = box.size.y / 2.0
	_show_prompt()


## Pflöcke und Seil um den Platz, ein Schild davor
func _plot(craft: RefCounted, half: Vector2) -> void:
	for x in [-1, 1]:
		for z in [-1, 1]:
			craft.box(Vector3(x * half.x, 0.42, z * half.y), Vector3(0.08, 0.84, 0.08), Craft.OAK)
	for level in [0.4, 0.72]:
		for side in [-1, 1]:
			craft.box(Vector3(0, level, side * half.y), Vector3(half.x * 2.0, 0.025, 0.025), Color("d8b576"), "paint")
			craft.box(Vector3(side * half.x, level, 0), Vector3(0.025, 0.025, half.y * 2.0), Color("d8b576"), "paint")
	craft.box(Vector3(half.x + 0.02, 0.62, half.y + 0.03), Vector3(0.07, 1.24, 0.07), Craft.DARK)
	craft.box(Vector3(half.x - 0.16, 1.05, half.y + 0.08), Vector3(0.62, 0.42, 0.035), Craft.OAK)
	craft.box(Vector3(half.x - 0.16, 1.05, half.y + 0.10), Vector3(0.48, 0.3, 0.01), Color("f1d799"), "paint")
	for i in 3:
		craft.box(Vector3(half.x - 0.18, 1.13 - i * 0.07, half.y + 0.107), Vector3(0.32 - i * 0.05, 0.014, 0.004), Craft.DARK, "paint")


## Pfahlspeicher: Boden über der Feuchte, Bretterwände, Schindeldach
func _granary(house: Node3D, craft: RefCounted, wood: int, sacks: int, done: bool) -> void:
	var w := 1.0
	var d := 0.88
	var corners := [Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(-w, 0, d), Vector3(w, 0, d)]
	for i in 4:
		if wood > i / 2:
			craft.piece("round", corners[i] + Vector3(0, 0.1, 0), Vector3(0.42, 0.2, 0.42), Color("b9aea0"), Craft.STONE)
			craft.box(corners[i] + Vector3(0, 0.33, 0), Vector3(0.16, 0.5, 0.16))
	if wood >= 3:
		for i in 7:
			craft.box(Vector3((i - 3) * 0.315, 0.6, 0), Vector3(0.3, 0.09, 2.0), Craft.OAK.darkened(0.05 * (i % 3)))
	for i in 4:
		if wood >= 4 + i / 2:
			craft.box(corners[i] + Vector3(0, 1.36, 0), Vector3(0.14, 1.5, 0.14))
	for half in 2:
		if wood < 6 + half:
			continue
		for row in 3:
			var y: float = 0.76 + (half * 3 + row) * 0.235
			var tint := Craft.OAK.darkened(0.06 * ((half * 3 + row) % 3))
			craft.box(Vector3(0, y, -d), Vector3(w * 2.0, 0.225, 0.07), tint)
			for side in [-1, 1]:
				craft.box(Vector3(side * w, y, 0), Vector3(0.07, 0.225, d * 2.0), tint)
				craft.box(Vector3(side * 0.72, y, d), Vector3(0.52, 0.225, 0.07), tint)
	if wood >= 8:
		craft.box(Vector3(0, 2.12, d), Vector3(w * 2.2, 0.14, 0.13))
		craft.box(Vector3(0, 2.12, -d), Vector3(w * 2.2, 0.14, 0.13))
		craft.piece("gable", Vector3(0, 2.52, 0), Vector3(w * 2.0, 0.7, d * 2.0), Craft.OAK.lightened(0.05), Craft.WOOD)
	for half in 2:
		if wood < 9 + half:
			continue
		var side := -1 if half == 0 else 1
		for row in 5:
			var t := (row + 0.5) / 5.0
			var at := Vector3(side * 1.32 * (1.0 - t), 2.13 + 0.82 * t, 0)
			craft.box(at, Vector3(0.36, 0.07, 2.3), Color("795445").lightened(0.05 * (row % 2)), "slate", -side * 0.556)
	if done:
		craft.box(Vector3(0, 2.98, 0), Vector3(0.16, 0.09, 2.36))
		for i in 3:
			craft.box(Vector3(0, 0.17 + i * 0.19, d + 0.62 - i * 0.2), Vector3(0.72, 0.07, 0.22), Craft.OAK)
		for side in [-1, 1]:
			_pole(craft, Vector3(side * 0.31, 0.0, d + 0.74), Vector3(side * 0.31, 0.6, d + 0.1), 0.085)
	# Säcke: vor der Fertigstellung am Rand, danach hinter der offenen Tür
	for i in mini(sacks, 8):
		var at := Vector3(-0.72 + 0.38 * i, 0.0, -d + 0.3) if wood < 3 else Vector3(-0.33 + 0.33 * (i % 3), 0.65 + 0.33 * (i / 3), d - 0.32 - 0.12 * (i / 3))
		_sack(house, at, SACK.darkened(0.08 * (i % 3)), i * 1.9)


## Wie der Sack an der Waage, nur kleiner
func _sack(parent: Node3D, at: Vector3, cloth: Color, turn: float) -> void:
	var sack := Node3D.new()
	sack.position = at
	sack.rotation = Vector3(0.05 * sin(turn), turn, 0.05 * cos(turn))
	sack.scale = Vector3.ONE * 0.6
	parent.add_child(sack)
	for part: Array in [[0.14, 0.28, 0.22, 0.28, cloth.darkened(0.1)], [0.40, 0.24, 0.28, 0.24, cloth], [0.55, 0.1, 0.24, 0.1, cloth], [0.61, 0.11, 0.11, 0.04, Craft.DARK], [0.67, 0.16, 0.085, 0.1, cloth.lightened(0.09)]]:
		var cone := CylinderMesh.new()
		cone.top_radius = part[1]
		cone.bottom_radius = part[2]
		cone.height = part[3]
		cone.radial_segments = 12
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[4]
		mat.roughness = 1.0
		cone.material = mat
		var mesh := MeshInstance3D.new()
		mesh.mesh = cone
		mesh.position.y = part[0]
		sack.add_child(mesh)


## Mannshoher Bock mit Eisenkorb
func _watchfire(craft: RefCounted, wood: int, fuel: int, done: bool) -> void:
	for i in 12:
		var angle := i * TAU / 12.0
		craft.piece("block", Vector3(sin(angle) * 0.74, 0.1, cos(angle) * 0.74), Vector3(0.34, 0.2, 0.2), Color("b9aea0").darkened(0.05 * (i % 3)), Craft.STONE, Basis(Vector3.UP, angle))
	var top := 1.75
	for i in 4:
		if wood > i:
			var angle := PI / 4.0 + i * PI / 2.0
			_pole(craft, Vector3(sin(angle) * 0.62, 0, cos(angle) * 0.62), Vector3(sin(angle) * 0.3, top, cos(angle) * 0.3), 0.13)
	if wood >= 5:
		for i in 4:
			var a := PI / 4.0 + i * PI / 2.0
			var b := a + PI / 2.0
			_pole(craft, Vector3(sin(a) * 0.5, 0.65, cos(a) * 0.5), Vector3(sin(b) * 0.5, 0.65, cos(b) * 0.5), 0.07)
			_pole(craft, Vector3(sin(a) * 0.38, 1.3, cos(a) * 0.38), Vector3(sin(b) * 0.38, 1.3, cos(b) * 0.38), 0.07)
	if wood >= 6:
		craft.piece("round", Vector3(0, top + 0.03, 0), Vector3(0.95, 0.08, 0.95), Color("887267"), "slate")
	if wood >= 7:
		for i in 10:
			var angle := i * TAU / 10.0
			_pole(craft, Vector3(sin(angle) * 0.34, top, cos(angle) * 0.34), Vector3(sin(angle) * 0.46, top + 0.48, cos(angle) * 0.46), 0.035, Craft.IRON, "metal")
			var next := angle + TAU / 10.0
			_pole(craft, Vector3(sin(angle) * 0.41, top + 0.28, cos(angle) * 0.41), Vector3(sin(next) * 0.41, top + 0.28, cos(next) * 0.41), 0.03, Craft.IRON, "metal")
	if done:
		for i in mini(fuel, 9):
			var angle := i * 2.4
			_pole(craft, Vector3(sin(angle) * 0.26, top + 0.08, cos(angle) * 0.26), Vector3(-sin(angle) * 0.1, top + 0.5, -cos(angle) * 0.1), 0.085)


func _pole(craft: RefCounted, a: Vector3, b: Vector3, width: float, tint := Craft.DARK, material := Craft.WOOD) -> void:
	craft.piece("round", (a + b) * 0.5, Vector3(width, a.distance_to(b), width), tint, material, Basis(Quaternion(Vector3.UP, (b - a).normalized())))


## Flammen und Licht; auf dem Server ohne Bild nur ein leerer Knoten
func _fire(parent: Node3D) -> Node3D:
	var fire := Node3D.new()
	fire.position.y = 2.0
	parent.add_child(fire)
	if Net.dedicated or ServerArgs.active():
		return fire
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(0.5, 0.0)
	glow.gradient = Gradient.new()
	glow.gradient.set_color(0, Color.WHITE)
	glow.gradient.set_color(1, Color(1, 1, 1, 0))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = glow
	var quad := QuadMesh.new()
	quad.size = Vector2(0.42, 0.56)
	quad.material = mat
	var flames := CPUParticles3D.new()
	flames.mesh = quad
	flames.amount = 34
	flames.lifetime = 0.85
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = 0.2
	flames.direction = Vector3.UP
	flames.spread = 9.0
	flames.gravity = Vector3(0, 1.1, 0)
	flames.initial_velocity_min = 0.5
	flames.initial_velocity_max = 1.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 0.7))
	shrink.add_point(Vector2(0.25, 1.0))
	shrink.add_point(Vector2(1, 0.12))
	flames.scale_amount_curve = shrink
	var heat := Gradient.new()
	heat.set_color(0, Color(1.0, 0.72, 0.28, 0.75))
	heat.set_color(1, Color(0.7, 0.1, 0.02, 0.0))
	heat.add_point(0.45, Color(1.0, 0.36, 0.08, 0.6))
	flames.color_ramp = heat
	flames.preprocess = 1.0
	fire.add_child(flames)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position.y = 0.6
	light.light_color = Color("ff9a48")
	light.omni_range = 13.0
	light.shadow_enabled = false
	fire.add_child(light)
	return fire


func _process(delta: float) -> void:
	_elapsed += delta
	var fire: Node3D = sites["watchfire"]["fire"] if sites.has("watchfire") else null
	if fire != null and fire.visible and fire.has_node("Light"):
		(fire.get_node("Light") as OmniLight3D).light_energy = 2.2 + 0.3 * sin(_elapsed * 9.0) + 0.2 * sin(_elapsed * 23.0)
	if Engine.get_process_frames() % 6 == 0:
		_show_prompt()


func _free() -> bool:
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	var menu := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and not box.is_open and (journal == null or not journal.visible) and (menu == null or not menu.is_open())


func action_text(_player: Node3D) -> String:
	return "" if _near.is_empty() else Projects.action(World.state, World.content, _near, Net.local_player_id())


func _show_prompt() -> void:
	_near = ""
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and _free() and not player.indoors:
		for id: String in sites:
			if Projects.in_reach(World.content, id, player.global_position):
				_near = id
	_prompt.visible = not _near.is_empty()
	if _prompt.visible:
		_prompt.text = Projects.label(World.state, World.content, _near, Net.local_player_id())
		_prompt.position = (sites[_near]["node"] as Node3D).position + Vector3.UP * (3.35 if Projects.is_done(World.state, _near) else 1.75)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	_show_prompt()
	if _near.is_empty() or Projects.next_item(World.state, World.content, _near, Net.local_player_id()).is_empty():
		return
	get_viewport().set_input_as_handled()
	Net.send_command({"cmd": "build", "project": _near})
