extends Node3D
## Wolfsbaue: ein Felshaufen mit dunklem Eingang und Knochen, dort wo ein Rudel gerade wohnt.
const Craft := preload("res://scripts/art3d/village_mesh.gd")
const STONES := [Vector3(-1.5, 0, -0.5), Vector3(1.5, 0, -0.4), Vector3(0, 0.75, -1.0), Vector3(0.2, 0, -2.1), Vector3(-2.5, 0, -1.8), Vector3(2.3, 0, -1.9)]
var _dens := {}  # Rudel -> {at, node, circles}
var _wait := 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	var known := {}
	for pack: Dictionary in World.state.packs:
		var id := int(pack["id"])
		var at := Vector2(int(pack["dx"]), int(pack["dz"])) / 10.0
		known[id] = true
		if _dens.has(id) and _dens[id]["at"] == at:
			continue
		_clear(id)
		_build(id, at)
	for id: int in _dens.keys():
		if not known.has(id):
			_clear(id)


func _clear(id: int) -> void:
	if not _dens.has(id):
		return
	for circle: Vector2 in _dens[id]["circles"]:
		CombatObstacles.remove_circle(circle.x, circle.y)
	_dens[id]["node"].queue_free()
	_dens.erase(id)


func _build(id: int, at: Vector2) -> void:
	var node := Node3D.new()
	node.position = Vector3(at.x, Terrain3D.height(at.x, at.y), at.y)
	# Der Eingang zeigt bergab
	var fall := Vector2(Terrain3D.height(at.x - 2, at.y) - Terrain3D.height(at.x + 2, at.y), Terrain3D.height(at.x, at.y - 2) - Terrain3D.height(at.x, at.y + 2))
	node.rotation.y = atan2(fall.x, fall.y) if fall.length() > 0.05 else 0.0
	add_child(node)
	var circles := []
	for i in STONES.size():
		var spot: Vector3 = STONES[i]
		var world: Vector3 = node.position + spot.rotated(Vector3.UP, node.rotation.y)
		var size := 2.6 + 0.5 * ((id + i * 3) % 3)
		var low := minf(Terrain3D.height(world.x, world.z), Terrain3D.height(world.x + 0.8, world.z + 0.8)) - node.position.y
		Craft.prop(node, "boulder_01", Vector3(spot.x, low + spot.y - 0.15, spot.z), i * 1.9 + id, size)
		if spot.y == 0.0:
			CombatObstacles.add_circle(world.x, world.z, 1.0)
			circles.append(Vector2(world.x, world.z))
			var body := StaticBody3D.new()
			body.position = Vector3(spot.x, low + 0.7, spot.z)
			var shape := CollisionShape3D.new()
			var ball := SphereShape3D.new()
			ball.radius = 1.0
			shape.shape = ball
			body.add_child(shape)
			node.add_child(body)
	var hollow := MeshInstance3D.new()
	var dark := SphereMesh.new()
	dark.radius = 0.75
	dark.height = 1.2
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("0d0a09")
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.material = skin
	hollow.mesh = dark
	hollow.position = Vector3(0, 0.25, -0.75)
	node.add_child(hollow)
	var craft := Craft.new()
	craft.rng.seed = id
	for i in 9:
		var spot := Vector2.from_angle(craft.rng.randf() * PI) * craft.rng.randf_range(1.0, 2.8)
		var world: Vector3 = node.position + Vector3(spot.x, 0, spot.y).rotated(Vector3.UP, node.rotation.y)
		var high := Terrain3D.height(world.x, world.z) - node.position.y + 0.05
		craft.piece("round", Vector3(spot.x, high, spot.y), Vector3(0.05, craft.rng.randf_range(0.25, 0.5), 0.05), Color("d9cfb8"), "paint", Basis(Vector3.UP, craft.rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2.0))
	craft.finish(node)
	_dens[id] = {"at": at, "node": node, "circles": circles}
