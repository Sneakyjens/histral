extends Node3D
## Kleine Formen im Dorf, nach Bewegung und Material zu wenigen Zeichenaufrufen gebündelt.
const TIMBER := Color("573421")
const OAK := Color("92522e")
const IRON := Color("382f29")
const FLAX := Color("ebd1a0")
const BRASS := Color("d6994c")
const Detail := preload("res://scripts/art3d/village_mesh.gd")
var _joinery := Detail.new()
var _static_parts: Array = []
var _rotor := Node3D.new()
var _glass := StandardMaterial3D.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1877
	_glass.albedo_color = Color("ffc879")
	_glass.emission_enabled = true
	_glass.emission = Color("ffac4a")
	_mill()
	_front(Vector3(-4.4, 0, -2.9), 0.0, "inn")
	_front(Vector3(7.2, 0, -6.04), 0.0, "mill")
	_front(Vector3(4.4, 0, 2.2), -PI / 2.0, "herbs")
	_joinery.finish(self)
	_batch(self, _static_parts)
	_static_parts.clear()


func set_daylight(day: float) -> void:
	_glass.emission_energy_multiplier = lerpf(3.2, 0.22, day)


func _process(delta: float) -> void:
	_rotor.rotation.z -= delta * 0.23


func _batch(parent: Node3D, parts: Array) -> void:
	var shape := BoxMesh.new()
	shape.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.92
	shape.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = shape
	batch.instance_count = parts.size()
	for i in parts.size():
		batch.set_instance_transform(i, parts[i][0])
		batch.set_instance_color(i, parts[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	parent.add_child(node)


func _block(frame: Transform3D, at: Vector3, size_: Vector3, color: Color, tilt := 0.0) -> void:
	_static_parts.append([frame * Transform3D(Basis(Vector3.BACK, tilt).scaled_local(size_), at), color])


func _mill() -> void:
	_rotor.position = Vector3(7.2, 4.35, -5.23)
	_rotor.rotation.z = 0.68
	add_child(_rotor)
	for i in 4:
		var frame := Transform3D(Basis(Vector3.BACK, PI * 0.5 * i), Vector3.ZERO)
		_block(frame, Vector3(0, 1.04, 0), Vector3(0.10, 2.12, 0.10), TIMBER)
		_block(frame, Vector3(0.46, 1.32, 0), Vector3(0.046, 1.54, 0.055), OAK)
		for j in 7:
			_block(frame, Vector3(0.235, 0.59 + j * 0.248, 0.02), Vector3(0.55, 0.028, 0.04), TIMBER)
			if j < 6:
				_block(frame, Vector3(0.23, 0.715 + j * 0.248, -0.02), Vector3(0.435, 0.239, 0.02), FLAX.darkened(0.045 * (j % 2)))
		_block(frame, Vector3(0.23, 1.92, 0.0), Vector3(0.40, 0.07, 0.03), Color("9d4830"))
	_block(Transform3D.IDENTITY, Vector3.ZERO, Vector3(0.32, 0.32, 0.34), OAK)
	_block(Transform3D.IDENTITY, Vector3(0, 0, 0.19), Vector3(0.19, 0.19, 0.075), IRON, PI / 4.0)
	_batch(_rotor, _static_parts)
	_static_parts.clear()
	_block(Transform3D.IDENTITY, _rotor.position - Vector3.BACK * 0.5, Vector3(0.2, 0.2, 0.90), TIMBER)


func _front(center: Vector3, yaw: float, shop: String) -> void:
	var f := Transform3D(Basis(Vector3.UP, yaw), center)
	# Laterne an einer geschmiedeten Konsole neben der Tür.
	var at := Vector3(0.90, 2.13, 0.55)
	_block(f, at + Vector3(0, 0.32, -0.21), Vector3(0.055, 0.066, 0.64), IRON)
	_block(f, at + Vector3(0, 0.22, 0), Vector3(0.027, 0.16, 0.027), IRON)
	Detail.prop(self, "wooden_lantern_01", f * (at - Vector3.UP*0.215), yaw, 0.88)
	var bulb := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = 0.069
	shape.height = 0.23
	bulb.mesh = shape
	bulb.material_override = _glass
	bulb.position = f * at
	add_child(bulb)
	# Schmale, versetzte Stufen aus Stein vor der Schwelle.
	for i in 5:
		_block(f, Vector3((i - 2) * 0.34, 0.012, 0.36), Vector3(0.33, 0.046, _rng.randf_range(0.6, 0.78)), Color("9e8d77").darkened(_rng.randf_range(0, 0.15)))
	if shop == "mill":
		_planter(f, 2.0)
		return
	var tint := Color("913833") if shop == "inn" else Color("24514b")
	var sign := f.translated_local(Vector3(-1.06, 2.02, 0.85))
	_joinery.frame = f
	_joinery.box(Vector3(-1.06,2.67,0.54),Vector3(0.10,0.12,1.14))
	for side: int in [-1,1]:
		_joinery.box(Vector3(-1.06+0.14*side,2.47,0.85), Vector3(0.018,0.33,0.018),IRON,"metal")
	_joinery.box(Vector3(-1.06,2.64,0.85),Vector3(0.39,0.059,0.056),IRON,"metal")
	_joinery.frame = sign
	_joinery.disc(Vector3.ZERO,0.376,0.09,TIMBER,Detail.WOOD)
	_joinery.disc(Vector3.BACK*0.05,0.344,0.032,BRASS,"metal")
	_joinery.disc(Vector3.BACK*0.069,0.316,0.022,tint,"paint")
	for i in 28:
		var theta := TAU*i/28.0
		_joinery.disc(Vector3(0.285*cos(theta),0.285*sin(theta),0.084),0.008,0.01,FLAX,"metal")
	if shop == "inn":
		_joinery.disc(Vector3(0.125,0.015,0.09),0.093,0.018,FLAX,"paint")
		_joinery.disc(Vector3(0.125,0.015,0.105),0.065,0.018,tint,"paint")
		_joinery.box(Vector3(-0.035,0,0.119),Vector3(0.21,0.252,0.015),BRASS,"metal")
		for i in 4:
			_joinery.disc(Vector3(-0.109+i*0.053,0.13,0.138),0.047,0.018,FLAX,"paint")
		for h: float in [-0.12,0.084]:
			_joinery.box(Vector3(-0.035,h,0.14),Vector3(0.24,0.023,0.014),FLAX,"paint")
	else:
		_joinery.box(Vector3(0,0,0.095),Vector3(0.014,0.44,0.02),FLAX,"paint",-0.34)
		for i in 6:
			var side := 1 if i%2 else -1
			var leaf := Vector3(0.072*side+0.017*(i-3),0.048*(i-2),0.094)
			_joinery.piece("round",leaf,Vector3(0.141,0.018,0.05),FLAX,"paint",Basis(Vector3.BACK,side*0.7)*Basis(Vector3.RIGHT,PI/2))
	_planter(f,-2.0)
	if shop == "inn":
		_planter(f,2.0)


func _planter(f: Transform3D,x: float) -> void:
	_joinery.frame = f.translated_local(Vector3(x,0.64,0.34))
	for i in 3:
		_joinery.box(Vector3(0,0.1*i,0),Vector3(1.46,0.093,0.38),Color("c39162").darkened(i*0.06))
	for side: int in [-1,1]:
		_joinery.box(Vector3(0.54*side,0.06,0),Vector3(0.056,0.40,0.405),IRON,"metal")
		_joinery.disc(Vector3(0.54*side,0.08,0.214),0.021,0.02,BRASS,"metal")
