class_name EnemyView3D
extends Node3D
## Darstellung eines Gegners (Wolf aus Grundformen) mit Namen und Leben.
## Zeigt Treffer (Blitz), Ausholen (Ducken, dann Sprung) und Tod (Umfallen).

const DEATH_VISIBLE_SECONDS := 2.0
const WOLF_MODEL := "res://assets/animals/Wolf.gltf"
const WOLF_SCALE := 0.42
const LOOPING := ["Idle", "Idle_2", "Walk", "Gallop"]

var target_position := Vector3.ZERO
const LABEL_RANGE := 18.0
var _label := Label3D.new()
var _body := Node3D.new()
var _fur := StandardMaterial3D.new()
var _name := "Wolf"
var _max_hp := 30
var kind_id := "wolf"
var _dead := false
var _walk_phase := 0.0
var _flash_tween: Tween
var _pose_tween: Tween
var _anim: AnimationPlayer = null
var _overlay: StandardMaterial3D = null
var _current := ""


func setup(kind_name: String, max_hp: int) -> void:
	add_to_group("enemies")
	_name = kind_name
	_max_hp = max_hp


## Der Leitwolf ist größer und trägt sein Amt im Schild
func lead() -> void:
	_name += " · pack leader"
	_body.scale = Vector3.ONE * 1.28


## Kopf und Brust heben, solange das Heulen dauert
func howl(seconds: float) -> void:
	if _dead:
		return
	if _pose_tween != null:
		_pose_tween.kill()
	_play("Idle_2")
	_pose_tween = create_tween()
	_pose_tween.tween_property(_body, "rotation:x", 0.42, 0.3)
	_pose_tween.tween_interval(maxf(0.1, seconds - 0.6))
	_pose_tween.tween_property(_body, "rotation:x", 0.0, 0.3)


func _ready() -> void:
	add_child(_body)
	_fur.albedo_color = Color(0.32, 0.31, 0.3)
	_fur.roughness = 1.0
	if ResourceLoader.exists(WOLF_MODEL):
		_build_model()
	else:
		_build_primitive()
	_label.pixel_size = 0.004
	_label.font_size = 48
	_label.outline_size = 8
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.position.y = 1.5
	add_child(_label)
	position = target_position


func _build_primitive() -> void:
	_add_box(Vector3(0.45, 0.45, 1.0), Vector3(0, 0.62, 0))  # Rumpf
	_add_box(Vector3(0.32, 0.3, 0.38), Vector3(0, 0.78, -0.62))  # Kopf
	_add_box(Vector3(0.14, 0.12, 0.2), Vector3(0, 0.72, -0.9))  # Schnauze
	_add_box(Vector3(0.1, 0.1, 0.55), Vector3(0, 0.7, 0.72))  # Schwanz
	for x in [-0.15, 0.15]:
		for z in [-0.35, 0.35]:
			_add_box(Vector3(0.12, 0.42, 0.12), Vector3(x, 0.21, z))


func _add_box(size: Vector3, at: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = _fur
	mesh.position = at
	_body.add_child(mesh)


func is_alive() -> bool:
	return not _dead


func show_state(pos: Vector3, hp: int, dead: bool) -> void:
	_label.text = "%s  %d/%d" % [_name, hp, _max_hp]
	if dead and not _dead:
		_die()
	elif not dead and _dead:
		_revive()
	if not dead:
		var flat := pos - target_position
		flat.y = 0.0
		if flat.length() > 0.02 and (_pose_tween == null or not _pose_tween.is_running()):
			_body.rotation.y = atan2(-flat.x, -flat.z)
	target_position = pos


func flash() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	if _overlay != null:
		_overlay.albedo_color.a = 0.55
		_flash_tween = create_tween()
		_flash_tween.tween_property(_overlay, "albedo_color:a", 0.0, 0.3)
		_play("Idle_HitReact1", 1.3)
		return
	_fur.albedo_color = Color(1.0, 0.25, 0.2)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_fur, "albedo_color", Color(0.32, 0.31, 0.3), 0.25)


## Ausholen: duckt sich zurück und springt dann nach vorn (Zeit = Dauer des Ausholens)
func windup(seconds: float) -> void:
	if _dead:
		return
	if _pose_tween != null:
		_pose_tween.kill()
	_pose_tween = create_tween()
	# Ducken, dann Biss-Animation starten; der Sprung endet genau zum Zeitpunkt des Treffers (windup)
	_pose_tween.tween_property(_body, "position:z", 0.3, seconds * 0.55)
	_pose_tween.parallel().tween_property(_body, "rotation:x", -0.25, seconds * 0.55)
	_pose_tween.tween_callback(func() -> void: _play("Attack", 1.6))
	_pose_tween.tween_interval(maxf(0.0, seconds * 0.45 - 0.07))
	_pose_tween.tween_property(_body, "position:z", -0.45, 0.07)
	_pose_tween.parallel().tween_property(_body, "rotation:x", 0.12, 0.07)
	_pose_tween.tween_property(_body, "position:z", 0.0, 0.2)
	_pose_tween.parallel().tween_property(_body, "rotation:x", 0.0, 0.2)


func _die() -> void:
	_dead = true
	if _pose_tween != null:
		_pose_tween.kill()
	_pose_tween = create_tween()
	if _anim != null and _anim.has_animation("Death"):
		_current = "Death"
		_anim.play("Death", 0.1)
	else:
		_pose_tween.tween_property(_body, "rotation:z", PI / 2.0, 0.35)
		_pose_tween.parallel().tween_property(_body, "position:y", -0.15, 0.35)
	_pose_tween.tween_interval(DEATH_VISIBLE_SECONDS)
	_pose_tween.tween_callback(func() -> void: visible = false)


func _revive() -> void:
	_dead = false
	_current = ""
	_play("Idle")
	if _pose_tween != null:
		_pose_tween.kill()
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	visible = true


func _process(delta: float) -> void:
	# Aus der Ferne wäre das Schild nur ein heller Strich am Horizont.
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_label.visible = not _dead and player != null and global_position.distance_to(player.global_position) < LABEL_RANGE
	var before := position
	position = position.lerp(target_position, minf(1.0, 12.0 * delta))
	if not _dead and (_pose_tween == null or not _pose_tween.is_running()):
		var speed := (position - before).length() / maxf(delta, 0.0001)
		_walk_phase += delta * 11.0 * clampf(speed / 3.0, 0.0, 1.5)
		if _anim != null:
			_play("Gallop" if speed > 2.6 else ("Walk" if speed > 0.35 else "Idle"))
		else:
			_body.position.y = absf(sin(_walk_phase)) * 0.06 * clampf(speed, 0.0, 1.0)


## Echtes Modell (Quaternius, CC0) mit Animationen; Rot-Überzug für den Trefferblitz
func _build_model() -> void:
	var model := (load(WOLF_MODEL) as PackedScene).instantiate() as Node3D
	model.rotation.y = PI  # Modell blickt nach +z, wir laufen entlang -z
	model.scale = Vector3.ONE * WOLF_SCALE
	_body.add_child(model)
	_overlay = StandardMaterial3D.new()
	_overlay.albedo_color = Color(1.0, 0.1, 0.1, 0.0)
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh: Node in model.find_children("*", "MeshInstance3D"):
		(mesh as MeshInstance3D).material_overlay = _overlay
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim != null:
		for animation_name: String in LOOPING:
			if _anim.has_animation(animation_name):
				_anim.get_animation(animation_name).loop_mode = Animation.LOOP_LINEAR
		_play("Idle")


func _play(animation_name: String, speed := 1.0) -> void:
	if _anim == null or not _anim.has_animation(animation_name) or _current == animation_name and animation_name in LOOPING:
		return
	_current = animation_name
	_anim.play(animation_name, 0.15, speed)
