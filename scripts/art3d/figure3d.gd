class_name Figure3D
extends Node3D
## 3D-Figur, drei Stufen: (1) MakeHuman-Mensch (assets/characters/<name>.glb) mit Quaternius-Animationen,
## (2) Quaternius-Puppe, (3) Grundformen. Beide Skelette werden beim Import auf das Godot-Humanoid-Profil
## umbenannt (siehe tools/blender/README), darum passen die Animationen. Spiellogik kennt nur "color", "character", set_moving().

const CHARACTER_DIR := "res://assets/characters/%s.glb"
signal stepped  # ein Fuß setzt auf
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
	"elda": {"sex": "Female", "outfit": "Peasant", "hair": ["Hair_Long", "Eyebrows_Female"], "hair_tint": Color(0.65, 0.54, 0.40), "cloth": Color(0.53, 0.89, 0.74)},
	"mira": {"sex": "Female", "outfit": "Peasant", "hair": ["Hair_Buns", "Eyebrows_Female"], "hair_tint": Color(0.26, 0.14, 0.11), "cloth": Color(1.05, 0.59, 0.59)},
	"bram": {"sex": "Male", "outfit": "Peasant", "hair": ["Hair_Buzzed", "Hair_Beard", "Eyebrows_Regular"], "hair_tint": Color(0.3, 0.2, 0.12), "cloth": Color(1.1, 0.9, 0.7)},
	"hazel": {"sex": "Female", "outfit": "Peasant", "hair": ["Hair_Buns", "Eyebrows_Female"], "hair_tint": Color(0.62, 0.36, 0.2), "cloth": Color(0.72, 0.84, 0.5)},
	"tess": {"sex": "Female", "outfit": "Peasant", "hair": ["Hair_Long", "Eyebrows_Female"], "hair_tint": Color(0.2, 0.13, 0.1), "cloth": Color(0.98, 0.72, 0.42)},
	"player": {"sex": "Male", "outfit": "Peasant", "hair": ["Hair_SimpleParted", "Eyebrows_Regular"], "hair_tint": Color(0.18, 0.12, 0.08), "cloth": Color(0.46, 0.83, 0.95)},
}
## Gangarten: Anteil der Laufanimation, Meter je Zyklus (am Skelett gemessen, siehe tests/gait_test), ab welchem Tempo
const GAITS := {
	"Walk": {"run": 0.0, "stride": 1.39, "from": 0.0},
	"Trot": {"run": 0.35, "stride": 2.9, "from": 2.3},
	"Run": {"run": 0.6, "stride": 3.95, "from": 4.5},
}
const LOOPING := ["Idle", "Walk", "Trot", "Run", "Jump", "Jog_Fwd", "Idle_Talking"]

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
var _turning := false
var _airborne := false
var _posture := ""  # "", "down" (liegt) oder "help" (kniet bei jemandem)
var _gait := "Walk"
var _step_half := 0
var _feet: SkeletonModifier3D
var _gaze: SkeletonModifier3D
var _gaze_goal := 0.0
var _shawl: MeshInstance3D
var _face: MeshInstance3D
var _brows: MeshInstance3D
var _expression := 0.0
var _mood := "neutral"
var _face_time := 0.0
var _blink_in := 2.0


func _ready() -> void:
	add_to_group("treads")  # das Gras weicht aus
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


## Gangart und Schrittfolge passend zum Tempo in Metern pro Sekunde, damit die Füße nicht rutschen.
func set_ground_speed(speed: float) -> void:
	if _animations == null or _busy or _airborne:
		return
	if not _moving:
		_animations.speed_scale = 0.8 if _turning else 1.0
		return
	var gait := _gait
	for title: String in GAITS:
		# Etwas Spielraum, damit die Gangart an der Grenze nicht flackert
		var from: float = GAITS[title]["from"]
		if speed > from + (0.15 if title != _gait else -0.15) or from == 0.0:
			gait = title
	if not _animations.has_animation(gait):
		gait = "Walk"
	if gait != _gait:
		_gait = gait
		_play_gait(0.2)
	var length := _animations.get_animation(_gait).length
	_animations.speed_scale = clampf(speed * length / float(GAITS[_gait]["stride"]), 0.4, 1.7)


## Wechselt die Gangart im selben Schritt
func _play_gait(blend: float) -> void:
	var phase := 0.0
	if _animations.current_animation in GAITS:
		phase = _animations.current_animation_position / _animations.current_animation_length
	_animations.play(_gait, blend)
	_animations.seek(phase * _animations.current_animation_length)


## Schritte auf der Stelle, solange sich der Körper dreht
func set_turning(turning: bool) -> void:
	if _animations == null or turning == _turning:
		return
	_turning = turning
	if not _busy and not _moving:
		_gait = "Walk"
		_animations.play(_rest_animation(), 0.2)
		_animations.speed_scale = 0.8 if turning else 1.0


## Kopf und Hals zur Seite, in Bogenmaß gegenüber der Blickrichtung des Körpers
func look_aside(angle: float) -> void:
	_gaze_goal = clampf(angle, -1.15, 1.15)


## Sprungpose in der Luft. Beim Landen im Stand federt die Figur kurz nach.
func set_airborne(airborne: bool) -> void:
	if _animations == null or airborne == _airborne or not _posture.is_empty():
		return
	_airborne = airborne
	if airborne:
		_busy = false
		_animations.play(_rest_animation(), 0.1)
		_animations.speed_scale = 1.0
	elif not _busy:
		if _moving:
			_animations.play(_gait, 0.12)
			stepped.emit()
		else:
			play_once("Jump_Land", 1.6)


## Liegen ("down"), beim Aufhelfen knien ("help") oder wieder stehen ("").
func set_posture(posture: String) -> void:
	if _animations == null or posture == _posture:
		return
	var before := _posture
	_posture = posture
	_animations.speed_scale = 1.0
	_airborne = false
	_busy = true
	match posture:
		"down":
			_animations.get_animation("Death01").loop_mode = Animation.LOOP_NONE
			_animations.play("Death01", 0.12, 1.4)
		"help":
			_animations.get_animation("Fixing_Kneeling").loop_mode = Animation.LOOP_LINEAR
			_animations.play("Fixing_Kneeling", 0.25)
		_:
			if before == "down":
				# Rückwärts wieder aufstehen, in 0,7 s. Ab 1,1 s liegt die Figur nur noch still.
				_animations.play("Death01", 0.1, -1.5, true)
				_animations.seek(1.1)
			else:
				_busy = false
				_animations.play(_rest_animation(), 0.25)


func is_busy() -> bool:
	return _busy


## Beim Sprechen "Idle_Talking" statt "Idle" (falls vorhanden)
func set_talking(talking: bool) -> void:
	if talking == _talking:
		return
	_talking = talking
	if _animations != null and not _busy and not _moving:
		_animations.play(_rest_animation(), 0.25)


func _rest_animation() -> String:
	if _airborne and _animations != null and _animations.has_animation("Jump"):
		return "Jump"
	if _moving or _turning:
		return _gait if _moving else "Walk"
	if _talking and _animations != null and _animations.has_animation("Idle_Talking"):
		return "Idle_Talking"
	return "Idle"


## Einmal-Animation (Angriff, Treffer, Rolle); danach zurück zu Laufen/Stehen.
func play_once(animation_name: String, speed := 1.0) -> void:
	if _animations == null or not _posture.is_empty() or not _animations.has_animation(animation_name):
		return
	_busy = true
	_animations.speed_scale = 1.0
	_animations.get_animation(animation_name).loop_mode = Animation.LOOP_NONE
	_animations.play(animation_name, 0.06, speed)


func play_attack() -> void:
	play_once("Sword_Attack", 1.5)


func play_hit() -> void:
	play_once("Hit_Chest", 1.4)


func play_roll() -> void:
	play_once("Roll", 1.5)


func _on_animation_finished(_name: StringName) -> void:
	if not _posture.is_empty():
		return  # letzte Haltung bleibt stehen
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
	# Die Basis hat bereits Brauen. Das zusätzliche Haarteil ersetzt sie.
	for child in skeleton.get_children():
		if child.name == "Eyebrows":
			child.hide()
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
				var dye: Color = look["cloth"] if str(mesh_node.name).ends_with("_Body") else Color("f5e1c4")
				_tint_hair(mesh_node as MeshInstance3D, dye)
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
		_face = body
		_face_time = float(absi(hash(character)) % 100)/17.0
		_blink_in += _face_time*0.52
		for child in skeleton.get_children():
			if child is MeshInstance3D and str(child.name).begins_with("Eyebrows_"):
				_brows = child
				_shape_brows(child)
				_tint_hair(child,look["hair_tint"].darkened(0.35))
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
				# Die Hüfte trägt Schritt, Ausfallschritt, Rolle und Landung. Der gelöste Stand braucht sie nicht.
				if animation_name in ["Idle", "Idle_Talking"] or not str(animation.track_get_path(track)).ends_with(":Hips"):
					animation.remove_track(track)
			elif animation_name in ["Idle", "Idle_Talking"] and animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				_relax_stance(animation, track, skeleton)
		library.add_animation(animation_name, animation)
	for gait: String in GAITS:
		if GAITS[gait]["run"] > 0.0:
			library.add_animation(gait, _mixed_gait(library.get_animation("Walk"), library.get_animation("Jog_Fwd"), GAITS[gait]["run"]))
	_animations.add_animation_library("", library)
	source.free()
	if armed:
		_keep_grip(library)
	_feet = preload("res://scripts/art3d/ground_feet.gd").new()
	_feet.figure = self
	skeleton.add_child(_feet)
	_gaze = preload("res://scripts/art3d/gaze.gd").new()
	skeleton.add_child(_gaze)
	_start_animations()


## Mischt Gehen und Laufen zu einer neuen Gangart. Beide stehen dabei im selben Moment auf demselben Fuß.
func _mixed_gait(walk: Animation, run: Animation, weight: float) -> Animation:
	const KEYS := 28
	const OFFSET := -0.125  # linkes Standbein: Gehen bei 0,233 des Zyklus, Laufen bei 0,108
	var mixed := Animation.new()
	mixed.length = lerpf(walk.length, run.length, weight)
	mixed.loop_mode = Animation.LOOP_LINEAR
	for track in walk.get_track_count():
		var kind := walk.track_get_type(track)
		var other := run.find_track(walk.track_get_path(track), kind)
		if other < 0 or kind not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D]:
			continue
		var target := mixed.add_track(kind)
		mixed.track_set_path(target, walk.track_get_path(track))
		for key in KEYS + 1:
			var phase := fposmod(float(key) / KEYS, 1.0)
			var from := phase * walk.length
			var to := fposmod(phase + OFFSET, 1.0) * run.length
			var at := mixed.length * key / KEYS
			if kind == Animation.TYPE_ROTATION_3D:
				mixed.rotation_track_insert_key(target, at, walk.rotation_track_interpolate(track, from).slerp(run.rotation_track_interpolate(other, to), weight))
			else:
				mixed.position_track_insert_key(target, at, walk.position_track_interpolate(track, from).lerp(run.position_track_interpolate(other, to), weight))
	return mixed


## Rolle und Treffer öffnen sonst die Faust um den Griff.
func _keep_grip(library: AnimationLibrary) -> void:
	var fist := {}
	var idle := library.get_animation("Idle")
	for track in idle.get_track_count():
		var path := str(idle.track_get_path(track))
		if ":Right" in path and _is_finger(path) and idle.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			fist[path] = idle.track_get_key_value(track, 0)
	for title in library.get_animation_list():
		var animation := library.get_animation(title)
		for track in animation.get_track_count():
			var path := str(animation.track_get_path(track))
			if fist.has(path) and animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				for key in animation.track_get_key_count(track):
					animation.track_set_key_value(track, key, fist[path])


## Den weiten Ausfallschritt nur beim Stehen und Sprechen lösen.
func _relax_stance(animation: Animation, track: int, skeleton: Skeleton3D) -> void:
	var bone := str(animation.track_get_path(track)).get_slice(":", 1)
	if bone != "Hips" and not bone.ends_with("Leg") and not bone.ends_with("Foot"):
		return
	var index := skeleton.find_bone(bone)
	if index < 0:
		return
	var rest := skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
	var weight := 0.60 if character == "player" else 0.76
	for i in animation.track_get_key_count(track):
		var pose: Quaternion = animation.track_get_key_value(track, i)
		animation.track_set_key_value(track, i, pose.slerp(rest, weight))


## Basisfigur auf Kopf, Hals und Haende kuerzen (Rest decken die Kleidungsteile): Dreiecke behalten, deren Punkte
## ueberwiegend an diesen Knochen haengen. Die Basis ist breiter als die Outfits und sonst sticht die Haut durch.
const SKIN_KEEP := ["LowerArm", "Head", "Neck", "Hand", "Thumb", "Index", "Middle", "Ring", "Little", "Toes"]


func _trim_skin(body: MeshInstance3D) -> void:
	var skin := body.skin
	if skin == null:
		return
	var trimmed := ArrayMesh.new()
	# Die Ziele enthalten vollständige Positionen, keine Differenzen.
	trimmed.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	trimmed.add_blend_shape("Speech")
	trimmed.add_blend_shape("Blink")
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
			# Die langen Ärmel der beiden Frauen reichen bis über die Unterarme.
			if "LowerArm" in bone_name and LOOKS[character]["sex"] == "Female" and absf(arrays[Mesh.ARRAY_VERTEX][v].x) < 0.635:
				keep[v] = 0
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
		var jaw := _shape(arrays)
		var blink := _shape(arrays)
		var eye_y := 1.656 if LOOKS[character].sex == "Female" else 1.699
		for i in keep.size():
			var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
			if p.z < 0.025 or absf(p.x) > 0.084 or p.y < eye_y-0.15:
				continue
			var front := smoothstep(0.025,0.07,p.z) * (1.0-smoothstep(0.04,0.08,absf(p.x)))
			var lower := (1.0-smoothstep(eye_y-0.069,eye_y-0.041,p.y))*smoothstep(eye_y-0.15,eye_y-0.095,p.y)
			jaw[Mesh.ARRAY_VERTEX][i] = p+Vector3(0,-0.009,-0.002)*front*lower
			var lid := (1.0-smoothstep(0.012,0.031,absf(p.y-eye_y)))*(1.0-smoothstep(0.012,0.025,absf(absf(p.x)-0.033)))
			blink[Mesh.ARRAY_VERTEX][i] = p+Vector3(0,(eye_y-p.y)*0.97,0.004)*front*lid
		trimmed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [jaw,blink], {}, flags)
		trimmed.surface_set_material(trimmed.get_surface_count() - 1, body.mesh.surface_get_material(surface))
	body.mesh = trimmed


func _shape(arrays: Array) -> Array:
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT]:
		if arrays[slot] != null:
			shape[slot] = arrays[slot].duplicate()
	return shape


func _shape_brows(node: MeshInstance3D) -> void:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Frown")
	mesh.add_blend_shape("Lift")
	for i in node.mesh.get_surface_count():
		var a := node.mesh.surface_get_arrays(i)
		for slot in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			a[slot] = null
		var frown := _shape(a)
		var lift := _shape(a)
		for j in a[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = a[Mesh.ARRAY_VERTEX][j]
			frown[Mesh.ARRAY_VERTEX][j] = p + Vector3.UP*(absf(p.x)-0.038)*0.21
			lift[Mesh.ARRAY_VERTEX][j] = p + Vector3.UP*0.005
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if a[Mesh.ARRAY_BONES].size() == 8*a[Mesh.ARRAY_VERTEX].size() else 0
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[frown,lift],{},flags)
		mesh.surface_set_material(i,node.mesh.surface_get_material(i))
	node.mesh = mesh


func set_expression(mood: String) -> void:
	_mood = mood


func _process(delta: float) -> void:
	if _feet != null:
		_feet.active_goal = 0.0 if _airborne or _posture == "down" or (_busy and _animations.current_animation in ["Roll", "Death01"]) else 1.0
	if _animations != null and _moving and not _busy and not _airborne and _animations.current_animation in GAITS:
		# Die Füße setzen bei etwa 0,15 und 0,65 des Zyklus auf
		var half := int(floorf((_animations.current_animation_position / _animations.current_animation_length - 0.15) * 2.0))
		if half != _step_half:
			_step_half = half
			if half >= 0:
				stepped.emit()
	if _gaze != null:
		_gaze.yaw = lerpf(_gaze.yaw, _gaze_goal, 1.0-exp(-5.0*delta))
	if _face == null or not is_visible_in_tree():
		return
	_face_time += delta
	_blink_in -= delta
	if _blink_in < -0.10:
		_blink_in = 3.6+1.23*sin(_face_time*0.73)
	var blink := 1.0-smoothstep(0.01,0.095,absf(_blink_in))
	var speech := 0.46+0.29*sin(23*_face_time)+0.21*sin(37*_face_time) if _talking else 0.0
	_face.set_blend_shape_value(0,lerpf(_face.get_blend_shape_value(0),speech,1.0-exp(-26*delta)))
	_face.set_blend_shape_value(1,blink)
	if _brows != null:
		var goal := -1.0 if _mood == "hostile" else (0.56 if _mood == "warm" else 0.0)
		_expression = lerpf(_expression,goal,1.0-exp(-5*delta))
		_brows.set_blend_shape_value(0,maxf(0,-_expression))
		_brows.set_blend_shape_value(1,clampf(_expression+speech*0.46,0,1))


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
	# Die Faust schließt sich um die x-Achse der Hand. Die Klinge tritt zwischen Daumen und Zeigefinger aus,
	# die Schneide zeigt in Richtung der Knöchel. Maße am Spielerskelett genommen.
	var blade := Vector3(0.966, 0.259, 0.0)
	sword.basis = Basis(Vector3(-0.259, 0.966, 0.0), blade, Vector3(-0.259, 0.966, 0.0).cross(blade))
	sword.position = Vector3(0.003, 0.086, 0.027)
	attachment.add_child(sword)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.74, 0.78)
	steel.metallic = 0.8
	steel.roughness = 0.35
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.35, 0.22, 0.12)
	_sword_part(sword, Vector3(0.05, 0.8, 0.014), Vector3(0, 0.49, 0), steel)  # Klinge
	_sword_part(sword, Vector3(0.19, 0.03, 0.036), Vector3(0, 0.08, 0), wood)  # Parierstange
	_sword_part(sword, Vector3(0.028, 0.17, 0.024), Vector3(0, -0.01, 0), wood)  # Griff
	_sword_part(sword, Vector3(0.042, 0.034, 0.036), Vector3(0, -0.105, 0), steel)  # Knauf


func _sword_part(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	parent.add_child(mesh)


func dress_traveller(who: String) -> void:
	var worn: bool = World.state.inventory.get(who,{}).get("items",{}).get("wool_wrap",0)>0
	if worn and _shawl == null:
		var rig := find_child("GeneralSkeleton",true,false) as Skeleton3D
		if rig != null:
			_shawl = preload("res://scripts/art3d/wool_shawl.gd").attach(rig)
	if _shawl != null:
		_shawl.visible = worn
