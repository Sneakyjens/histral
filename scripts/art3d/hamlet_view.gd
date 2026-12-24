extends Node3D
## Stonefold: Käserei, Wagenschuppen, Schafpferch und die Wegweiser an beiden Enden des Weges.
const Craft := preload("res://scripts/art3d/village_mesh.gd")
const HAY := Color("d3ab5c")
var _heads: Array[Node3D] = []
var _time := 0.0
var _cart := Node3D.new()


func build(scenery: Node3D) -> void:
	add_to_group("hamlet")
	var dairy := Hamlet.at(Hamlet.DAIRY)
	KitHouse.build(self, dairy, Vector2i(3, 2), 0.0, "Dairy")
	CombatObstacles.add_box(dairy, Vector2(6.6, 4.6), 0.0)
	scenery._add_night_light(dairy + Vector3(0.62, 2.08, 3.52))
	_shed()
	scenery._add_night_light(Hamlet.at(Hamlet.SHED) + Vector3(0, 1.9, 2.3))
	_fold(scenery)
	_sign(Hamlet.at(Vector2(-3.7, 15.4)), Hamlet.NAME, 0.65)
	_sign(Hamlet.at(Vector2(-39.6, 47.2)), "Village", PI + 0.82)
	for spot: Array in [["wine_barrel_01", -47.0, 41.3, 0.3, 1.0], ["wooden_bucket_01", -52.6, 43.1, 0.0, 1.0], ["wooden_crate_01", -46.9, 42.5, 0.5, 1.0], ["boulder_01", -56.2, 47.0, 1.1, 1.5], ["painted_wooden_bench", -54.4, 44.3, PI * 0.5, 1.3]]:
		var at := Hamlet.at(Vector2(spot[1], spot[2]))
		Craft.prop(self, spot[0], at, spot[3], spot[4])
		_solid(self, at + Vector3.UP * 0.4, Vector3(0.7, 0.8, 0.7))
		CombatObstacles.add_circle(at.x, at.z, 0.45)
	set_process(DisplayServer.get_name() != "headless")


func _solid(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


## Offener Schuppen: Pfosten, Bretterwände auf drei Seiten, Pultdach. Darin Tess' Karren und Heu.
func _shed() -> void:
	var node := Node3D.new()
	node.position = Hamlet.at(Hamlet.SHED)
	add_child(node)
	CombatObstacles.add_box(node.position, Vector2(5.2, 3.6), 0.0)
	var craft := Craft.new()
	craft.rng.seed = 61
	for x in [-2.4, 0.0, 2.4]:
		craft.box(Vector3(x, 1.34, 1.6), Vector3(0.2, 2.68, 0.2))
		craft.box(Vector3(x, 1.06, -1.6), Vector3(0.2, 2.12, 0.2))
		craft.piece("round", Vector3(x, 0.08, 1.6), Vector3(0.44, 0.2, 0.44), Color("b9aea0"), Craft.STONE)
	for side in [-1, 1]:
		craft.beam(Vector3(side * 2.4, 2.0, 1.6), Vector3(side * 1.75, 2.62, 1.6), 0.11, 0.13)
		for row in 9:
			craft.box(Vector3(side * 2.44, 0.14 + row * 0.24, 0), Vector3(0.07, 0.225, 3.2), Craft.OAK.darkened(craft.rng.randf() * 0.2))
	for row in 9:
		craft.box(Vector3(0, 0.14 + row * 0.24, -1.64), Vector3(4.9, 0.225, 0.07), Craft.OAK.darkened(craft.rng.randf() * 0.2))
	craft.box(Vector3(0, 2.7, 1.6), Vector3(5.2, 0.17, 0.2))
	craft.box(Vector3(0, 2.12, -1.6), Vector3(5.2, 0.17, 0.2))
	var pitch := atan2(0.58, 3.2)
	craft.piece("block", Vector3(0, 2.46, 0), Vector3(5.5, 0.05, 4.0), Craft.OAK.darkened(0.15), Craft.WOOD, Basis(Vector3.RIGHT, -pitch))
	for row in 9:
		var t := row / 8.0
		var z := lerpf(-1.95, 1.95, t)
		var rot := Basis(Vector3.RIGHT, -pitch)
		for i in 12:
			craft.piece("block", Vector3((i - 5.5) * 0.46 + (row % 2 - 0.5) * 0.12, 2.52 + z * tan(pitch), z), Vector3(0.45, 0.07, 0.53), Color("6d6a5f").lightened(craft.rng.randf() * 0.12), "slate", rot)
	# Heu, gestapelt
	for i in 5:
		var at := Vector3(1.55 + (i % 2) * 0.1, 0.26 + (i / 2) * 0.46, -1.0 + (i % 2) * 0.86)
		craft.box(at, Vector3(1.15, 0.45, 0.8), HAY.darkened(craft.rng.randf() * 0.12), Craft.LIME)
		for x in [-0.3, 0.3]:
			craft.box(at + Vector3(x, 0, 0), Vector3(0.03, 0.465, 0.815), Craft.DARK, "paint")
	craft.finish(node)
	for part: Array in [[Vector3(-2.44, 1.1, 0), Vector3(0.16, 2.2, 3.3)], [Vector3(2.44, 1.1, 0), Vector3(0.16, 2.2, 3.3)], [Vector3(0, 1.1, -1.64), Vector3(5, 2.2, 0.16)], [Vector3(1.6, 0.7, -0.55), Vector3(1.3, 1.4, 1.8)]]:
		_solid(node, part[0], part[1])
	_cart.position = Vector3(-1.0, 0, -0.2)
	node.add_child(_cart)
	var cart := Craft.new()
	cart.box(Vector3(0, 0.62, 0), Vector3(1.05, 0.08, 1.7), Craft.OAK)
	for side in [-1, 1]:
		cart.box(Vector3(side * 0.52, 0.82, 0), Vector3(0.06, 0.34, 1.7), Craft.OAK.darkened(0.1))
		cart.box(Vector3(side * 0.42, 0.6, 1.35), Vector3(0.07, 0.07, 1.3))
	cart.box(Vector3(0, 0.82, -0.82), Vector3(1.05, 0.34, 0.06), Craft.OAK.darkened(0.1))
	cart.frame = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)
	for side in [-1, 1]:
		var hub := Vector3(0.1, 0.46, side * 0.66)
		for i in 14:
			var a := TAU * i / 14.0
			cart.box(hub + Vector3(cos(a) * 0.42, sin(a) * 0.42, 0), Vector3(0.08, 0.2, 0.08), Craft.DARK, Craft.WOOD, a)
		for i in 4:
			cart.box(hub, Vector3(0.82, 0.045, 0.045), Craft.OAK, Craft.WOOD, i * PI / 4.0)
		cart.disc(hub, 0.09, 0.16, Craft.IRON, "metal")
	cart.finish(_cart)
	_solid(_cart, Vector3(0, 0.6, 0.1), Vector3(1.4, 1.2, 1.9))


func _fold(scenery: Node3D) -> void:
	var yard := Hamlet.FOLD
	var corner := func(x: float, z: float) -> Vector3: return Vector3(x, Hamlet.LEVEL, z)
	var a: Vector3 = corner.call(yard.position.x, yard.position.y)
	var b: Vector3 = corner.call(yard.end.x, yard.position.y)
	var c: Vector3 = corner.call(yard.end.x, yard.end.y)
	var d: Vector3 = corner.call(yard.position.x, yard.end.y)
	for line: Array in [[a, b], [b, c], [d, c], [a, d]]:
		scenery._fence(line[0], line[1])
	var trough := Craft.new()
	var at: Vector3 = corner.call(-46.4, 51.1)
	trough.box(at + Vector3(0, 0.22, 0), Vector3(1.7, 0.4, 0.55), Craft.OAK)
	trough.box(at + Vector3(0, 0.41, 0), Vector3(1.5, 0.05, 0.38), HAY, Craft.LIME)
	trough.finish(self)
	for spot: Array in [[-49.6, 52.6, 0.6, 1.0], [-47.4, 54.3, 2.4, 0.92], [-44.7, 52.2, -1.9, 1.04], [-50.3, 55.3, -0.7, 0.95], [-44.2, 55.2, 1.7, 0.66], [-46.3, 52.6, 3.1, 0.98]]:
		_sheep(corner.call(spot[0], spot[1]), spot[2], spot[3])


func _ball(radius: float, color: Color) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var skin := StandardMaterial3D.new()
	skin.albedo_color = color
	skin.roughness = 1.0
	mesh.material = skin
	return mesh


func _sheep(at: Vector3, yaw: float, size: float) -> void:
	var sheep := Node3D.new()
	sheep.position = at
	sheep.rotation.y = yaw
	sheep.scale = Vector3.ONE * size
	add_child(sheep)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	# Wolle: gleichmäßig verteilte Locken auf einem Ellipsoid
	var wool := MultiMesh.new()
	wool.transform_format = MultiMesh.TRANSFORM_3D
	wool.mesh = _ball(0.115, Color("e6dcc6").darkened(rng.randf() * 0.12))
	wool.instance_count = 90
	for i in 90:
		var y := 1.0 - 2.0 * (i + 0.5) / 90.0
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996
		var spot := Vector3(cos(a) * r * 0.25, y * 0.24, sin(a) * r * 0.4) + Vector3(0, 0.63, 0)
		wool.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), spot))
	var coat := MultiMeshInstance3D.new()
	coat.multimesh = wool
	sheep.add_child(coat)
	var craft := Craft.new()
	var skin := Color("4b3d36")
	for x in [-0.15, 0.15]:
		for z in [-0.27, 0.27]:
			craft.piece("round", Vector3(x, 0.2, z), Vector3(0.085, 0.42, 0.085), skin, "paint")
	craft.finish(sheep)
	var head := Node3D.new()
	head.position = Vector3(0, 0.76, -0.42)
	sheep.add_child(head)
	for part: Array in [[Vector3(0, -0.05, -0.14), Vector3(0.8, 0.95, 1.45), 0.115, skin], [Vector3(-0.15, 0.02, -0.03), Vector3(1.5, 0.45, 0.7), 0.055, skin], [Vector3(0.15, 0.02, -0.03), Vector3(1.5, 0.45, 0.7), 0.055, skin], [Vector3(0, 0.08, 0.0), Vector3(1.0, 0.75, 0.95), 0.12, Color("e6dcc6")], [Vector3(-0.075, 0.0, -0.21), Vector3.ONE, 0.018, Color("16110f")], [Vector3(0.075, 0.0, -0.21), Vector3.ONE, 0.018, Color("16110f")]]:
		var piece := MeshInstance3D.new()
		piece.mesh = _ball(part[2], part[3])
		piece.position = part[0]
		piece.scale = part[1]
		head.add_child(piece)
	head.set_meta("phase", rng.randf() * 20.0)
	_heads.append(head)
	_solid(sheep, Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 1.0))


## Grasen: den Kopf senken, rupfen, aufschauen
func _process(delta: float) -> void:
	_time += delta
	for head in _heads:
		var t := fmod(_time + float(head.get_meta("phase")), 13.0)
		var down := smoothstep(1.0, 2.4, t) * (1.0 - smoothstep(8.6, 9.8, t))
		head.rotation.x = -down * 0.75 - down * 0.06 * sin(_time * 7.0)
		head.position.y = 0.76 - down * 0.34
		head.rotation.y = (1.0 - down) * 0.35 * sin(_time * 0.6 + float(head.get_meta("phase")))


## Wegweiser: Pfosten und ein zugespitztes Brett
func _sign(at: Vector3, text: String, yaw: float) -> void:
	var node := Node3D.new()
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	var craft := Craft.new()
	craft.box(Vector3(0, 0.95, 0), Vector3(0.12, 1.9, 0.12))
	craft.box(Vector3(-0.52, 1.55, 0.08), Vector3(1.15, 0.32, 0.05), Craft.OAK.lightened(0.15))
	craft.box(Vector3(-1.09, 1.55, 0.08), Vector3(0.226, 0.226, 0.05), Craft.OAK, Craft.WOOD, PI / 4.0)
	craft.finish(node)
	for back in [false, true]:
		var label := Label3D.new()
		label.text = text
		label.font = load(UiTheme.FONT_VOICE)
		label.font_size = 48
		label.pixel_size = 0.0046
		label.outline_size = 6
		label.outline_modulate = Color("2c1b10")
		label.modulate = Color("f3dfb4")
		label.double_sided = false
		label.position = Vector3(-0.62, 1.55, 0.035 if back else 0.125)
		label.rotation.y = PI if back else 0.0
		node.add_child(label)
	_solid(node, Vector3(0, 0.9, 0), Vector3(0.2, 1.8, 0.2))
	CombatObstacles.add_circle(at.x, at.z, 0.3)
