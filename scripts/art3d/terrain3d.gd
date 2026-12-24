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


const Land := preload("res://scripts/world/land_changes.gd")
var _patches := {}
var _material_shared: ShaderMaterial


static func height(x: float, z: float, state: WorldState = null) -> float:
	var h := base_height(x,z)
	if maxf(absf(x),absf(z)) < 52:
		return h
	if state == null:
		state = World.state
	for site in state.landforms:
		var offset: Vector2 = Vector2(x,z) - Land.SITES[site]
		var plan: Dictionary = state.landforms[site].plan
		if offset.length_squared() < plan.radius * plan.radius:
			return h + _rise(offset,plan)
	return h


static func _rise(offset: Vector2, plan: Dictionary) -> float:
	var t := offset.length() / float(plan.radius)
	# Die dem Dorf zugewandte Seite bleibt als flacher Zugang offen.
	var toward := -offset.normalized().dot(Vector2(Land.SITES[plan.site]).normalized())
	var gap := smoothstep(0.42,0.86,toward)
	var lip := smoothstep(0.43,0.73,t) * (1.0-smoothstep(0.73,1.0,t))
	return plan.core * (1.0-smoothstep(0.0,0.8+0.2*gap,t)) + plan.rim * lip * (1.0-gap)


static func base_height(x: float, z: float) -> float:
	_noises()
	var d := ring_distance(x, z)
	var rise := smoothstep(CORE, HILLS_END, d)
	var h := rise * 9.0
	h += _noise_a.get_noise_2d(x, z) * 5.0 * smoothstep(CORE, 36.0, d)
	h += _noise_b.get_noise_2d(x, z) * 1.2 * smoothstep(CORE + 4.0, 44.0, d)
	var ridges := clampf(0.55 + _noise_a.get_noise_2d(x*0.52+40.0,z*0.52)*0.84,0.0,1.0)
	h = Hamlet.shape(x, z, h)
	h += smoothstep(79.0, 157.0, d) * (9.0 + 44.0 * ridges + _noise_b.get_noise_2d(x*0.48,z*0.48)*4.0)
	return h


static func slope(x: float, z: float, state: WorldState = null) -> float:
	var e := 1.0
	return Vector2(height(x+e,z,state)-height(x-e,z,state), height(x,z+e,state)-height(x,z-e,state)).length() / (2.0 * e)


func _ready() -> void:
	# Im Dorf feinere Abstände für weiche, ausgetretene Wegränder.
	var axis := PackedFloat32Array()
	var half := SIZE / 2.0
	var coordinate := -half
	while coordinate <= half:
		axis.append(coordinate)
		var outer := absf(coordinate+0.125)
		coordinate += 0.25 if outer < 16 else (1.0 if outer >= 52 and outer < 76 else CELL)
	_material_shared = _material()
	var holes := {}
	for site in Land.SITES:
		var p: Vector2 = Land.SITES[site]
		var x := axis.find(p.x-12)
		var z := axis.find(p.y-12)
		var end_x := axis.find(p.x+12)
		var end_z := axis.find(p.y+12)
		for row in range(z,end_z):
			for col in range(x,end_x):
				holes[row*axis.size()+col] = true
		_patches[site] = {"xs":axis.slice(x,end_x+1),"zs":axis.slice(z,end_z+1)}
	_install({},_surface(axis,axis,holes))
	_sync()
	World.changed.connect(_sync)
	add_child(preload("res://scripts/art3d/meadow.gd").new())


func _sync() -> void:
	for site in _patches:
		var patch: Dictionary = _patches[site]
		var plan: Dictionary = World.state.landforms.get(site,{}).get("plan",{})
		if patch.get("plan") == plan:
			continue
		patch.plan = plan
		_install(patch,_surface(patch.xs,patch.zs,{},plan))


func _surface(xs: PackedFloat32Array, zs: PackedFloat32Array, holes: Dictionary, plan := {}) -> ArrayMesh:
	var count := xs.size() - 1
	var vertices := PackedVector3Array()
	var paths := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for iz in zs.size():
		for ix in count + 1:
			var x := xs[ix]
			var z := zs[iz]
			var y := base_height(x,z)
			var scar := 0.0
			var normal := Vector3(base_height(x-1,z)-base_height(x+1,z),2,base_height(x,z-1)-base_height(x,z+1))
			if not plan.is_empty():
				var offset: Vector2 = Vector2(x,z)-Land.SITES[plan.site]
				y += _rise(offset,plan)
				normal.x += _rise(offset-Vector2.RIGHT,plan)-_rise(offset+Vector2.RIGHT,plan)
				normal.z += _rise(offset-Vector2.DOWN,plan)-_rise(offset+Vector2.DOWN,plan)
				scar = 1.0-smoothstep(0.65,1.0,offset.length()/plan.radius)
			vertices.append(Vector3(x, y, z))
			normals.append(normal.normalized())
			var worn := 0.0
			if absf(x) <= 16 and absf(z) <= 16:
				worn = 1.0 - smoothstep(-0.25, 0.5, trail_edge(Vector2(x,z)) + _noise_b.get_noise_2d(x*13.0,z*13.0)*0.32)
				worn *= 1.0-smoothstep(11.0,15.0,z)
			paths.append(Vector2(worn,scar))
	for iz in zs.size()-1:
		for ix in count:
			var a := iz * (count + 1) + ix
			if holes.has(a):
				continue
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
	mesh.surface_set_material(0, _material_shared)
	return mesh


func _install(patch: Dictionary, mesh: ArrayMesh) -> void:
	if patch.has("view"):
		patch.view.mesh = mesh
		patch.shape.shape = mesh.create_trimesh_shape()
		return
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # Gelände wirft keine Schatten auf sich (spart Kosten)
	add_child(instance)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	patch.view = instance
	patch.shape = shape


static func trail_edge(point: Vector2) -> float:
	var edge := point.length() - 1.65
	edge = minf(edge, point.distance_to(Vector2(WELL.x, WELL.z)) - 1.55)
	for end: Vector2 in TRAILS:
		var t := clampf(point.dot(end) / end.length_squared(), 0.0, 1.0)
		var bend := end.normalized().orthogonal() * sin(t * TAU) * end.length() * 0.045
		edge = minf(edge, point.distance_to(end * t + bend) - 0.64)
	return minf(edge, Hamlet.edge(point))


static func _material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/art3d/valley_ground.gdshader")
	var layers := {"grass":"aerial_grass_rock","loam":"forrest_ground_01","stones":"cobblestone_floor_01","road_bump":"cobblestone_floor_01","ground_bump":"forrest_ground_01"}
	for key: String in layers:
		var file := "res://assets/polyhaven/textures/%s/%s_%s_1k.jpg" % [layers[key],layers[key],"nor" if key.ends_with("bump") else "diff"]
		mat.set_shader_parameter(key,load(file))
	Hamlet.paint(mat)
	mat.set_shader_parameter("rock",preload("res://assets/polyhaven/models/boulder_01/textures/boulder_01_diff_1k.jpg"))
	return mat
