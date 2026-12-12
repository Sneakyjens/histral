class_name EnemyView3D
extends Node3D
## Darstellung eines Gegners (Wolf aus Grundformen) mit Namen und Leben. Position wird geglättet.

var target_position := Vector3.ZERO
var _label := Label3D.new()
var _body := Node3D.new()
var _name := "Wolf"
var _max_hp := 30


func setup(kind_name: String, max_hp: int) -> void:
	_name = kind_name
	_max_hp = max_hp


func _ready() -> void:
	add_child(_body)
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.32, 0.31, 0.3)
	fur.roughness = 1.0
	_add_box(Vector3(0.45, 0.45, 1.0), Vector3(0, 0.62, 0), fur)  # Rumpf
	_add_box(Vector3(0.32, 0.3, 0.38), Vector3(0, 0.78, -0.62), fur)  # Kopf
	_add_box(Vector3(0.14, 0.12, 0.2), Vector3(0, 0.72, -0.9), fur)  # Schnauze
	_add_box(Vector3(0.1, 0.1, 0.55), Vector3(0, 0.7, 0.72), fur)  # Schwanz
	for x in [-0.15, 0.15]:
		for z in [-0.35, 0.35]:
			_add_box(Vector3(0.12, 0.42, 0.12), Vector3(x, 0.21, z), fur)
	_label.pixel_size = 0.004
	_label.font_size = 48
	_label.outline_size = 8
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 1.5
	add_child(_label)
	position = target_position


func _add_box(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	_body.add_child(mesh)


func show_state(pos: Vector3, hp: int, dead: bool) -> void:
	visible = not dead
	_label.text = "%s  %d/%d" % [_name, hp, _max_hp]
	if pos.distance_to(target_position) > 0.01:
		var flat := pos - target_position
		flat.y = 0.0
		if flat.length() > 0.02:
			_body.rotation.y = atan2(-flat.x, -flat.z)
	target_position = pos


func _process(delta: float) -> void:
	position = position.lerp(target_position, minf(1.0, 12.0 * delta))
