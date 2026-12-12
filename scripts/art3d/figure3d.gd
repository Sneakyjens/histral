class_name Figure3D
extends Node3D
## Vorläufige 3D-Figur aus Grundformen. Später durch ein Modell ersetzbar:
## Die Spiellogik setzt nur "color".

@export var color := Color(0.93, 0.75, 0.3):
	set(value):
		color = value
		if _body_material != null:
			_body_material.albedo_color = value

var _body_material: StandardMaterial3D


func _ready() -> void:
	_body_material = _material(color)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.28
	capsule.height = 1.2
	capsule.radial_segments = 10
	capsule.rings = 4
	body.mesh = capsule
	body.material_override = _body_material
	body.position.y = 0.6
	add_child(body)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	sphere.radial_segments = 10
	sphere.rings = 5
	head.mesh = sphere
	head.material_override = _material(Color(0.93, 0.78, 0.62))
	head.position.y = 1.42
	add_child(head)
	var nose := MeshInstance3D.new()  # zeigt die Blickrichtung (-z)
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.07, 0.07, 0.1)
	nose.mesh = nose_mesh
	nose.material_override = head.material_override
	nose.position = Vector3(0, 1.41, -0.2)
	add_child(nose)
	var hair := MeshInstance3D.new()
	var cap := SphereMesh.new()
	cap.radius = 0.215
	cap.height = 0.3
	cap.radial_segments = 10
	cap.rings = 4
	hair.mesh = cap
	hair.material_override = _material(color.darkened(0.55))
	hair.position.y = 1.5
	add_child(hair)


func _material(albedo: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = 1.0
	return material
