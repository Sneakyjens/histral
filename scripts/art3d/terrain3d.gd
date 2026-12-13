class_name Terrain3D
extends Node3D
## Gelände: ein Talkessel. Im Kern (Dorf, Wolfsplätze) ist es flach (Höhe 0), dahinter steigen Hügel auf und weit außen ein
## Gebirge, das den Horizont schließt. Höhe ist eine reine Funktion (x, z), damit Bäume, Felsen und Tests sie nutzen können.
## Mesh mit Triplanar-Bodentextur, Farbvariation (Gras, trockenes Gras, Erde, Fels nach Steilheit) und Kollision.

const CORE := 22.0  # bis hier flach (Chebyshev-artig, passt zum Dorf)
const HILLS_END := 50.0  # hier haben die Hügel ihre erste Höhe erreicht
const SIZE := 360.0  # Kantenlänge des Geländes
const CELL := 2.0
const WELL := Vector3(-3.0, 0, 5.1)
const TRAILS := [Vector2(-4.4, -3.1), Vector2(7.2, -6.0), Vector2(3.4, -5.0), Vector2(4.4, 1.2), Vector2(WELL.x, WELL.z), Vector2(-1.5, 15.0)]

static var _noise_a: FastNoiseLite
static var _noise_b: FastNoiseLite


static func _noises() -> void:
	if _noise_a != null:
		return
	_noise_a = FastNoiseLite.new()
	_noise_a.seed = 11
	_noise_a.frequency = 0.018
	_noise_b = FastNoiseLite.new()
	_noise_b.seed = 23
	_noise_b.frequency = 0.07


## Abstand vom Kern in "Quadrat-Rundung": kein Kreis, damit die Dorfecken flach bleiben
static func ring_distance(x: float, z: float) -> float:
	return pow(pow(absf(x), 4.0) + pow(absf(z), 4.0), 0.25)


static func height(x: float, z: float) -> float:
	_noises()
	var d := ring_distance(x, z)
	var rise := smoothstep(CORE, HILLS_END, d)
	var h := rise * 9.0
	h += _noise_a.get_noise_2d(x, z) * 5.0 * smoothstep(CORE, 36.0, d)
	h += _noise_b.get_noise_2d(x, z) * 1.2 * smoothstep(CORE + 4.0, 44.0, d)
	var ridges := clampf(0.55 + _noise_a.get_noise_2d(x*0.52+40.0,z*0.52)*0.84,0.0,1.0)
	h += smoothstep(79.0, 157.0, d) * (9.0 + 44.0 * ridges + _noise_b.get_noise_2d(x*0.48,z*0.48)*4.0)
	return h


static func slope(x: float, z: float) -> float:
	var e := 1.0
	return Vector2(height(x + e, z) - height(x - e, z), height(x, z + e) - height(x, z - e)).length() / (2.0 * e)


func _ready() -> void:
	# Im Dorf feinere Abstände für weiche, ausgetretene Wegränder.
	var axis := PackedFloat32Array()
	var half := SIZE / 2.0
	var coordinate := -half
	while coordinate <= half:
		axis.append(coordinate)
		coordinate += 0.25 if coordinate >= -16.0 and coordinate < 16.0 else CELL
	var count := axis.size() - 1
	var vertices := PackedVector3Array()
	var paths := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for iz in count + 1:
		for ix in count + 1:
			var x := axis[ix]
			var z := axis[iz]
			var y := height(x, z)
			vertices.append(Vector3(x, y, z))
			normals.append(Vector3(height(x - 1.0, z) - height(x + 1.0, z), 2.0, height(x, z - 1.0) - height(x, z + 1.0)).normalized())
			var worn := 0.0
			if absf(x) <= 16 and absf(z) <= 16:
				worn = 1.0 - smoothstep(-0.25, 0.5, trail_edge(Vector2(x,z)) + _noise_b.get_noise_2d(x*13.0,z*13.0)*0.32)
				worn *= 1.0-smoothstep(11.0,15.0,z)
			paths.append(Vector2(worn,0))
	for iz in count:
		for ix in count:
			var a := iz * (count + 1) + ix
			var b := a + 1
			var c := a + count + 1
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = paths
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material())
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # Gelände wirft keine Schatten auf sich (spart Kosten)
	add_child(instance)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	add_child(preload("res://scripts/art3d/meadow.gd").new())


static func trail_edge(point: Vector2) -> float:
	var edge := point.length() - 1.65
	edge = minf(edge, point.distance_to(Vector2(WELL.x, WELL.z)) - 1.55)
	for end: Vector2 in TRAILS:
		var t := clampf(point.dot(end) / end.length_squared(), 0.0, 1.0)
		var bend := end.normalized().orthogonal() * sin(t * TAU) * end.length() * 0.045
		edge = minf(edge, point.distance_to(end * t + bend) - 0.64)
	return edge


static func _material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/art3d/valley_ground.gdshader")
	var layers := {"grass":"aerial_grass_rock","loam":"forrest_ground_01","stones":"cobblestone_floor_01","road_bump":"cobblestone_floor_01","ground_bump":"forrest_ground_01"}
	for key: String in layers:
		var file := "res://assets/polyhaven/textures/%s/%s_%s_1k.jpg" % [layers[key],layers[key],"nor" if key.ends_with("bump") else "diff"]
		mat.set_shader_parameter(key,load(file))
	mat.set_shader_parameter("rock",preload("res://assets/polyhaven/models/boulder_01/textures/boulder_01_diff_1k.jpg"))
	return mat
