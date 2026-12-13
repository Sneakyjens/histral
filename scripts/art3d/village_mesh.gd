extends RefCounted
## Lokale Bauteile zu je einer Instanzgruppe pro Oberfläche und Haus bündeln.
const WOOD := "weathered_planks"
const LIME := "rough_plaster_broken"
const STONE := "cobblestone_floor_01"
const DARK := Color("754b32")
const OAK := Color("ad794d")
const IRON := Color("3c3831")
const GOLD := Color("d1a462")
var frame := Transform3D.IDENTITY
var parts := {}
var rng := RandomNumberGenerator.new()
static var _materials := {}


static func surface(key: String) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.87
	if key == "metal":
		mat.metallic = 0.62
		mat.roughness = 0.41
	elif key == "glass":
		mat.emission_enabled = true
		mat.emission = Color("ffc575")
		mat.emission_energy_multiplier = 0.12
		mat.roughness = 0.31
	elif key in [WOOD, STONE, LIME, "slate"]:
		var id := LIME if key == "slate" else key
		var path := "res://assets/polyhaven/textures/%s/%s_" % [id, id]
		mat.albedo_texture = load(path + "diff_1k.jpg")
		mat.normal_enabled = true
		mat.normal_texture = load(path + "nor_1k.jpg")
		mat.normal_scale = 0.54 if key == STONE else 0.22
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * (0.32 if key == STONE else (0.17 if key == LIME else 0.45))
		mat.albedo_color = Color(1.47, 1.47, 1.47) if key != LIME else Color(1.17, 1.17, 1.17)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials[key] = mat
	return mat


func piece(kind: String, at: Vector3, size: Vector3, color: Color, material: String, rotation := Basis.IDENTITY) -> void:
	var transform := frame * Transform3D(rotation.scaled_local(size), at)
	parts.get_or_add(kind + "/" + material, []).append([transform, color])


func box(at: Vector3, size: Vector3, color := DARK, material := WOOD, roll := 0.0) -> void:
	piece("block", at, size, color, material, Basis(Vector3.BACK, roll))


func beam(a: Vector3, b: Vector3, width: float, depth: float, color := DARK, material := WOOD) -> void:
	var d := b - a
	box((a+b)*0.5, Vector3(d.length(), width, depth), color, material, atan2(d.y, d.x))


func disc(at: Vector3, radius: float, depth: float, color: Color, key: String) -> void:
	piece("round", at, Vector3(radius * 2.0, depth, radius * 2.0), color, key, Basis(Vector3.RIGHT, PI / 2.0))


func finish(parent: Node3D) -> void:
	for key: String in parts:
		var mesh: PrimitiveMesh
		match key.get_slice("/", 0):
			"round":
				var cylinder := CylinderMesh.new()
				cylinder.height = 1.0
				cylinder.radial_segments = 24
				mesh = cylinder
			"gable":
				var prism := PrismMesh.new()
				prism.size = Vector3.ONE
				mesh = prism
			_:
				mesh = BoxMesh.new()
		mesh.material = surface(key.get_slice("/", 1))
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.mesh = mesh
		group.use_colors = true
		group.instance_count = parts[key].size()
		for i in group.instance_count:
			group.set_instance_transform(i, parts[key][i][0])
			group.set_instance_color(i, parts[key][i][1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = group
		parent.add_child(node)
	parts.clear()


static func prop(parent: Node3D, id: String, at: Vector3, yaw := 0.0, scale_ := 1.0) -> Node3D:
	var scene := load("res://assets/polyhaven/models/%s/%s.gltf" % [id, id]) as PackedScene
	var node := scene.instantiate() as Node3D
	node.position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE * scale_
	parent.add_child(node)
	return node
