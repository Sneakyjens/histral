class_name Figure3D
extends Node3D
## 3D-Figur. Mit den Quaternius-Dateien (assets/quaternius/ual1_standard, CC0) ist es
## eine animierte Puppe mit Skelett, sonst eine einfache Figur aus Grundformen.
## Die Spiellogik kennt nur "color" und set_moving().

const MANNEQUIN := "res://assets/quaternius/ual1_standard/Godot/AnimationLibrary_Godot_Standard.glb"
const LOOPING := ["Idle", "Walk", "Jog_Fwd", "Idle_Talking"]

@export var color := Color(0.93, 0.75, 0.3):
	set(value):
		color = value
		_apply_color()

var _body_material: StandardMaterial3D  # nur Ersatzfigur
var _mannequin_mesh: MeshInstance3D
var _animations: AnimationPlayer
var _moving := false


func _ready() -> void:
	if ResourceLoader.exists(MANNEQUIN):
		_build_mannequin()
	else:
		_build_primitive()
	_apply_color()


## Laufen oder Stehen (nur mit Puppe sichtbar)
func set_moving(moving: bool) -> void:
	if _animations == null or moving == _moving:
		return
	_moving = moving
	_animations.play("Walk" if moving else "Idle", 0.2)


func _build_mannequin() -> void:
	var model := (load(MANNEQUIN) as PackedScene).instantiate() as Node3D
	model.rotation.y = PI  # Modelle blicken nach +z, wir laufen entlang -z
	add_child(model)
	_mannequin_mesh = model.find_child("Mannequin", true, false) as MeshInstance3D
	_animations = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for animation_name: String in LOOPING:
		if _animations.has_animation(animation_name):
			_animations.get_animation(animation_name).loop_mode = Animation.LOOP_LINEAR
	_animations.play("Idle")
	# Nicht alle im Gleichschritt
	_animations.seek(randf() * _animations.current_animation_length)


func _apply_color() -> void:
	if _body_material != null:
		_body_material.albedo_color = color
	if _mannequin_mesh != null and _mannequin_mesh.mesh != null:
		var main := _mannequin_mesh.mesh.surface_get_material(0)
		if main is StandardMaterial3D:
			var tinted := main.duplicate() as StandardMaterial3D
			tinted.albedo_color = color
			_mannequin_mesh.set_surface_override_material(0, tinted)


func _build_primitive() -> void:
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


func _material(albedo: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = 1.0
	return material
