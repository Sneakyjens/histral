class_name Figure3D
extends Node3D
## 3D-Figur, drei Stufen: (1) MakeHuman-Mensch (assets/characters/<name>.glb) mit Quaternius-Animationen,
## (2) Quaternius-Puppe, (3) Grundformen. Beide Skelette werden beim Import auf das Godot-Humanoid-Profil
## umbenannt (siehe tools/blender/README), darum passen die Animationen. Spiellogik kennt nur "color", "character", set_moving().

const CHARACTER_DIR := "res://assets/characters/%s.glb"
const MANNEQUIN := "res://assets/quaternius/ual1_standard/Godot/AnimationLibrary_Godot_Standard.glb"
const TOE_HEIGHT := 0.03  # Zehenknochen liegen etwa so hoch über dem Boden
const CLOTHES_TINTS := {  # dämpft grelle Stoffe zu erdigen Tönen, je Figur
	"elda": Color(0.75, 0.55, 0.45), "mira": Color(0.65, 0.65, 0.55),
	"bram": Color(0.85, 0.7, 0.45), "player": Color(0.5, 0.58, 0.42),
}
const CLOTHES_NAMES := ["dress", "sweater", "pants", "shirt", "top", "suit"]
## Aussehen aus dem Quaternius-Baukasten (CC0): Koerper + Kleidung + Frisur auf gemeinsamem Skelett.
const PARTS_DIR := "res://assets/chars2/%s.gltf"
const HAIR_DIR := "res://assets/hair2/%s.gltf"
const LOOKS := {
	"elda": {"sex": "Female", "outfit": "Peasant", "hair": ["Hair_Long", "Eyebrows_Female"], "hair_tint": Color(0.35, 0.2, 0.12), "cloth": Color(1.0, 0.85, 0.8)},
	"mira": {"sex": "Female", "outfit": "Peasant", "hair": ["Hair_Buns", "Eyebrows_Female"], "hair_tint": Color(0.12, 0.1, 0.1), "cloth": Color(0.75, 0.9, 1.1)},
	"bram": {"sex": "Male", "outfit": "Peasant", "hair": ["Hair_Buzzed", "Hair_Beard", "Eyebrows_Regular"], "hair_tint": Color(0.3, 0.2, 0.12), "cloth": Color(1.1, 0.9, 0.7)},
	"player": {"sex": "Male", "outfit": "Peasant", "hair": ["Hair_SimpleParted", "Eyebrows_Regular"], "hair_tint": Color(0.18, 0.12, 0.08), "cloth": Color(0.75, 1.0, 0.8)},
}
const LOOPING := ["Idle", "Walk", "Jog_Fwd", "Idle_Talking"]

@export var color := Color(0.93, 0.75, 0.3):
	set(value):
		color = value
		_apply_color()

var character := ""  # vor add_child setzen
var _body_material: StandardMaterial3D  # nur Ersatzfigur
var _mannequin_mesh: MeshInstance3D
var _animations: AnimationPlayer
var _moving := false
var _busy := false  # Einmal-Animation läuft
var armed := false  # Schwert in der rechten Hand (vor add_child setzen)
var _talking := false


func _ready() -> void:
	if LOOKS.has(character) and ResourceLoader.exists(PARTS_DIR % "Male_Peasant") and ResourceLoader.exists(MANNEQUIN):
		_build_modular()
	elif character != "" and ResourceLoader.exists(CHARACTER_DIR % character) and ResourceLoader.exists(MANNEQUIN):
		_build_human()
	elif ResourceLoader.exists(MANNEQUIN):
		_build_mannequin()
	else:
		_build_primitive()
	_apply_color()


## Laufen oder Stehen (nur mit Skelett sichtbar)
func set_moving(moving: bool) -> void:
	if _animations == null or moving == _moving:
		return
	_moving = moving
	if not _busy:
		_animations.play(_rest_animation(), 0.2)


## Schrittanimation passend zur Geschwindigkeit (1 = volles Tempo)
func set_move_speed(ratio: float) -> void:
	if _animations != null and _moving and not _busy:
		_animations.speed_scale = clampf(ratio, 0.5, 1.25)
	elif _animations != null and not _moving:
		_animations.speed_scale = 1.0


## Beim Sprechen "Idle_Talking" statt "Idle" (falls vorhanden)
func set_talking(talking: bool) -> void:
	if talking == _talking:
		return
	_talking = talking
	if _animations != null and not _busy and not _moving:
		_animations.play(_rest_animation(), 0.25)


func _rest_animation() -> String:
	if _moving:
		return "Walk"
	if _talking and _animations != null and _animations.has_animation("Idle_Talking"):
		return "Idle_Talking"
	return "Idle"


## Einmal-Animation (Angriff, Treffer, Rolle); danach zurück zu Laufen/Stehen.
func play_once(animation_name: String, speed := 1.0) -> void:
	if _animations == null or not _animations.has_animation(animation_name):
		return
	_busy = true
	_animations.get_animation(animation_name).loop_mode = Animation.LOOP_NONE
	_animations.play(animation_name, 0.06, speed)


func play_attack() -> void:
	play_once("Sword_Attack", 1.5)


func play_hit() -> void:
	play_once("Hit_Chest", 1.4)


func play_roll() -> void:
	play_once("Roll", 1.5)


func _on_animation_finished(_name: StringName) -> void:
	_busy = false
	if _animations != null:
		_animations.play(_rest_animation(), 0.15)


func _build_human() -> void:
	var model := (load(CHARACTER_DIR % character) as PackedScene).instantiate() as Node3D
	model.rotation.y = PI  # Modelle blicken nach +z, wir laufen entlang -z
	add_child(model)
	# Der Export setzt die Figur um die Huefthoehe zu tief: Sohle (Zehenknochen) auf y=0 stellen
	var skeleton := model.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if skeleton != null:
		var toes := skeleton.find_bone("LeftToes")
		model.position.y = TOE_HEIGHT - skeleton.get_bone_global_rest(toes).origin.y
	_mute_clothes(model)
	# Animationen der Puppe auf das gleichnamige Humanoid-Skelett der Figur anwenden
	var source := (load(MANNEQUIN) as PackedScene).instantiate()
	var source_player := source.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_animations = AnimationPlayer.new()
	model.add_child(_animations)
	_animations.root_node = _animations.get_path_to(model)
	_animations.add_animation_library("", _library_for_humans(source_player.get_animation_library("")))
	source.free()
	_start_animations()


## Quaternius-Baukasten: Basisfigur (Kopf, Haende), Kleidungsteile und Haare werden auf ein Skelett gesetzt
func _build_modular() -> void:
	var look: Dictionary = LOOKS[character]
	var base := (load(PARTS_DIR % ("Superhero_%s_FullBody" % look["sex"])) as PackedScene).instantiate() as Node3D
	base.rotation.y = PI
	base.scale = Vector3.ONE * 0.93  # Superhero-Proportionen etwas kleiner
	add_child(base)
	var skeleton := base.find_child("GeneralSkeleton", true, false) as Skeleton3D
	var sources: Array = [PARTS_DIR % ("%s_%s" % [look["sex"], look["outfit"]])]
	for hair: String in look["hair"]:
		sources.append(HAIR_DIR % hair)
	for path: String in sources:
		var part := (load(path) as PackedScene).instantiate()
		var part_skeleton := part.find_child("GeneralSkeleton", true, false) as Skeleton3D
		for mesh_node in part_skeleton.get_children():
			if not mesh_node is MeshInstance3D:
				continue
			part_skeleton.remove_child(mesh_node)
			mesh_node.owner = null
			skeleton.add_child(mesh_node)
			if path.begins_with("res://assets/chars2"):
				_tint_hair(mesh_node as MeshInstance3D, look["cloth"])
			if path.begins_with("res://assets/hair2") and not "Eyebrows" in path:
				_tint_hair(mesh_node as MeshInstance3D, look["hair_tint"])
		part.free()
	# Sohle auf y=0: tiefster Punkt der Basisfigur
	var body: MeshInstance3D = null
	for candidate in skeleton.get_children():
		if candidate is MeshInstance3D and "superhero" in candidate.name.to_lower():
			body = candidate
	if body != null:
		_trim_skin(body)
		base.position.y = -body.get_aabb().position.y * base.scale.y
	var source := (load(MANNEQUIN) as PackedScene).instantiate()
	var source_player := source.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_animations = AnimationPlayer.new()
	base.add_child(_animations)
	_animations.root_node = _animations.get_path_to(base)
	var library := AnimationLibrary.new()
	for animation_name in source_player.get_animation_library("").get_animation_list():
		var animation := source_player.get_animation_library("").get_animation(animation_name).duplicate() as Animation
		for track in range(animation.get_track_count() - 1, -1, -1):
			if animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
				animation.remove_track(track)
		library.add_animation(animation_name, animation)
	_animations.add_animation_library("", library)
	source.free()
	_start_animations()


## Basisfigur auf Kopf, Hals und Haende kuerzen (Rest decken die Kleidungsteile): Dreiecke behalten, deren Punkte
## ueberwiegend an diesen Knochen haengen. Die Basis ist breiter als die Outfits und sonst sticht die Haut durch.
const SKIN_KEEP := ["LowerArm", "Head", "Neck", "Hand", "Thumb", "Index", "Middle", "Ring", "Little", "Toes"]


func _trim_skin(body: MeshInstance3D) -> void:
	var skin := body.skin
	if skin == null:
		return
	var trimmed := ArrayMesh.new()
	for surface in body.mesh.get_surface_count():
		var arrays := body.mesh.surface_get_arrays(surface)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var per_vertex := bones.size() / (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var keep := PackedByteArray()
		keep.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		for v in keep.size():
			var best := 0
			for k in per_vertex:
				if weights[v * per_vertex + k] > weights[v * per_vertex + best]:
					best = k
			var bone_name := str(skin.get_bind_name(bones[v * per_vertex + best]))
			for part: String in SKIN_KEEP:
				if part in bone_name:
					keep[v] = 1
					break
		var kept := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			if keep[indices[t]] == 1 and keep[indices[t + 1]] == 1 and keep[indices[t + 2]] == 1:
				kept.append_array([indices[t], indices[t + 1], indices[t + 2]])
		if kept.is_empty():
			continue
		arrays[Mesh.ARRAY_INDEX] = kept
		for slot in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arrays[slot] = null
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per_vertex == 8 else 0
		trimmed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		trimmed.surface_set_material(trimmed.get_surface_count() - 1, body.mesh.surface_get_material(surface))
	body.mesh = trimmed


func _tint_hair(mesh_node: MeshInstance3D, tint: Color) -> void:
	for surface in mesh_node.mesh.get_surface_count():
		var material := mesh_node.mesh.surface_get_material(surface)
		if material is StandardMaterial3D:
			var copy := material.duplicate() as StandardMaterial3D
			copy.albedo_color = tint
			mesh_node.set_surface_override_material(surface, copy)


func _start_animations() -> void:
	for animation_name: String in LOOPING:
		if _animations.has_animation(animation_name):
			_animations.get_animation(animation_name).loop_mode = Animation.LOOP_LINEAR
	_animations.animation_finished.connect(_on_animation_finished)
	_animations.play("Idle")
	# Nicht alle im Gleichschritt
	_animations.seek(randf() * _animations.current_animation_length)
	if armed:
		_attach_sword()


func _build_mannequin() -> void:
	var model := (load(MANNEQUIN) as PackedScene).instantiate() as Node3D
	model.rotation.y = PI
	add_child(model)
	_mannequin_mesh = model.find_child("Mannequin", true, false) as MeshInstance3D
	_animations = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_start_animations()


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


## Kopie der Puppen-Animationen ohne Positionsspuren: sonst übernimmt die Figur
## die Maße der Puppe (Hüfte säße zu tief, Arme verzerren sich).
func _library_for_humans(source: AnimationLibrary) -> AnimationLibrary:
	var result := AnimationLibrary.new()
	for animation_name in source.get_animation_list():
		var animation := source.get_animation(animation_name).duplicate() as Animation
		for track in range(animation.get_track_count() - 1, -1, -1):
			var bone_path := str(animation.track_get_path(track))
			if _is_finger(bone_path):
				animation.remove_track(track)
				continue
			if animation.track_get_type(track) != Animation.TYPE_POSITION_3D:
				continue
			animation.remove_track(track)
		result.add_animation(animation_name, animation)
	return result


## Finger verzerren sich bei dieser Figur noch, darum bleiben sie in Ruhestellung
func _is_finger(track_path: String) -> bool:
	for name_part in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		if name_part in track_path.get_slice(":", 1):
			return true
	return false


func _mute_clothes(model: Node) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		for part: String in CLOTHES_NAMES:
			if part in mesh_instance.name.to_lower():
				var material := mesh_instance.mesh.surface_get_material(0)
				if material is StandardMaterial3D:
					var tinted := material.duplicate() as StandardMaterial3D
					tinted.albedo_color = CLOTHES_TINTS.get(character, Color(0.7, 0.62, 0.52))
					mesh_instance.set_surface_override_material(0, tinted)
				break


## Schwert aus Grundformen an der rechten Hand (Skelett der Figur)
func _attach_sword() -> void:
	var skeleton := find_child("GeneralSkeleton", true, false) as Skeleton3D
	if skeleton == null:
		skeleton = find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null or skeleton.find_bone("RightHand") < 0:
		return
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = "RightHand"
	skeleton.add_child(attachment)
	var sword := Node3D.new()
	sword.rotation_degrees = Vector3(0, 0, 0)
	attachment.add_child(sword)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.74, 0.78)
	steel.metallic = 0.8
	steel.roughness = 0.35
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.35, 0.22, 0.12)
	_sword_part(sword, Vector3(0.05, 0.8, 0.014), Vector3(0, 0.55, 0), steel)  # Klinge
	_sword_part(sword, Vector3(0.22, 0.035, 0.04), Vector3(0, 0.13, 0), wood)  # Parierstange
	_sword_part(sword, Vector3(0.035, 0.16, 0.035), Vector3(0, 0.03, 0), wood)  # Griff


func _sword_part(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)
