extends Node3D
## Pinselartige Grasbüschel und flache Kiesel. Der Abstand zum Pfad bestimmt die Dichte.
const TREADS := 6
var _rng := RandomNumberGenerator.new()
var _grass_material := ShaderMaterial.new()


func _ready() -> void:
	_rng.seed = 3189
	var grass: Array[Transform3D] = []
	var gravel: Array[Transform3D] = []
	var slabs: Array[Transform3D] = []
	for i in 8400:
		var p := Vector2(_rng.randf_range(-18, 18), _rng.randf_range(-18, 18))
		if Rect2(-7.4,-6.9,6,4).has_point(p) or Rect2(4.2,-10.04,6,4).has_point(p) or Rect2(4.4,-0.8,4,4).has_point(p):
			continue
		var edge := Terrain3D.trail_edge(p)
		var rot := Basis(Vector3.UP, _rng.randf() * TAU)
		if edge > 0.02:
			var size_ := _rng.randf_range(0.52, 1.27) * smoothstep(-0.15, 0.48, edge)
			var patch := 0.75 + 0.26 * cos(p.y * 1.2) + 0.26 * sin(p.x * 2.4 + p.y)
			grass.append(Transform3D(rot.scaled_local(Vector3(1, patch, 1) * size_), Vector3(p.x, -0.01, p.y)))
		elif _rng.randf() < 0.6:
			var size_ := _rng.randf_range(0.013, 0.074)
			gravel.append(Transform3D(rot.scaled_local(Vector3(1.0, 0.32, 0.8) * size_), Vector3(p.x, -0.002, p.y)))
	# Pflaster vor den Türen und einzelne Steine in der Wegmitte.
	for end: Vector2 in Terrain3D.TRAILS:
		for i in int(end.length() / 0.31):
			var t := 1.0 - (i + 1.0) * 0.31 / end.length()
			if t < 0.27 or (i > 3 and _rng.randf() < 0.63):
				continue
			var axis := end.normalized().orthogonal()
			var center := end * t + axis * sin(t * TAU) * end.length() * 0.045
			for j in 3:
				if _rng.randf() < 0.21:
					continue
				var p := center + axis * ((j - 1) * 0.395 + _rng.randf_range(-0.05, 0.05))
				var rot := Basis(Vector3.UP, -end.angle() + PI * 0.5 + _rng.randf_range(-0.22, 0.22))
				var size_ := Vector3(_rng.randf_range(0.34, 0.46), 0.065, _rng.randf_range(0.26, 0.33))
				slabs.append(Transform3D(rot.scaled_local(size_), Vector3(p.x, _rng.randf_range(-0.025, -0.01), p.y)))
	_draw_batch(_tuft(), grass, Color("58733b"), Color("a8a756"))
	var stone := SphereMesh.new()
	stone.radial_segments = 7
	stone.rings = 3
	stone.height = 1.0
	stone.radius = 0.5
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.0
	stone.material = mat
	_draw_batch(stone, gravel, Color("77573c"), Color("e6c695"))
	_draw_batch(stone, slabs, Color("907760"), Color("c9af8b"))


## Das Gras weicht den nächsten Figuren aus.
func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var near: Array = get_tree().get_nodes_in_group("treads").map(func(node): return (node as Node3D).global_position)
	near.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.distance_squared_to(camera.global_position) < b.distance_squared_to(camera.global_position))
	near.resize(TREADS)
	_grass_material.set_shader_parameter("treads",PackedVector3Array(near.map(func(p): return p if p != null else Vector3(0,-99,0))))


func _draw_batch(mesh: Mesh, transforms: Array[Transform3D], low: Color, high: Color) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.use_colors = true
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
		batch.set_instance_color(i, low.lerp(high, _rng.randf()))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = 52.0
	add_child(instance)


func _tuft() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var base := dir * _rng.randf_range(0.025, 0.14)
		var side := dir.cross(Vector3.UP) * _rng.randf_range(0.013, 0.027)
		var tip := base + Vector3.UP * _rng.randf_range(0.1, 0.28) + dir * 0.083
		for point: Vector3 in [base - side, tip, base + side]:
			st.set_normal(Vector3.UP)
			st.add_vertex(point)
	_grass_material.shader = preload("res://scripts/art3d/meadow.gdshader")
	st.set_material(_grass_material)
	return st.commit()
