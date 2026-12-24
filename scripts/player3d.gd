extends CharacterBody3D
## Spielfigur in 3D mit Verfolgerkamera (Blick hinter der Figur).
## WASD/Pfeile: laufen relativ zur Kamera. Leertaste: springen. Umschalt: rennen. Rechte Maustaste halten: umsehen. Mausrad: Zoom.

const SPEED := 3.7  # Meter pro Sekunde, lockerer Trab
const SPRINT := 5.4  # mit Umschalt
const ACCEL := 16.0  # Meter pro Sekunde zum Quadrat beim Anlaufen
const DECEL := 22.0  # beim Abbremsen

const TURN_SPEED := 10.0  # wie schnell sich die Figur zur Laufrichtung dreht
const PITCH_LIMITS := Vector2(-1.2, -0.1)  # Blick nach unten (Radiant)
var DISTANCE_LIMITS := Vector2(2.5, 10.0)
const GRAVITY := 24.0
const JUMP_SPEED := 6.75  # ergibt knapp einen Meter Höhe, genug für die Zäune
const JUMP_GRACE := 0.12  # so lange zählt ein Druck kurz vor der Landung oder nach einer Kante
const ROLL_SPEED := 8.5
const ROLL_TIME := 0.42
const ROLL_COOLDOWN_MSEC := 1100  # wie combat.json (roll_cooldown)

var indoors := false
var down := false  # am Boden: keine Bewegung, nur umsehen (setzt der Kampf)
var _yaw := 0.0
var _pitch := -0.22
var _distance := 4.65
var _bounce := OmniLight3D.new()
var _figure := Figure3D.new()
var _pivot := Node3D.new()
var _arm := SpringArm3D.new()
var _camera := Camera3D.new()
var _jump_wanted := 0.0
var _jumped := false
var _air_time := 0.0
var _roll_left := 0.0
var _roll_direction := Vector3.ZERO
var _roll_ready_msec := 0
var _swing_until_msec := 0
var _shake := 0.0
var _step_sounds: Array = []
var _wood_step := Sfx._thump(0.145,173,71,0.35,0.22)
var _stone_step := Sfx._noise(0.096,2200,0.10,0.34)
var _step_player := AudioStreamPlayer.new()


func _ready() -> void:
	InputBindings.register()
	_step_sounds = Sfx.variants("step")
	_step_player.volume_db = -14.0
	add_child(_step_player)
	add_to_group("player")
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.2
	shape.shape = capsule
	shape.position.y = 0.6
	add_child(shape)
	_figure.color = Color(0.93, 0.75, 0.3)
	_figure.character = "player"
	_figure.armed = true
	add_child(_figure)
	_figure.stepped.connect(_step_sound)
	# Kamera hängt an einem Arm, der vor Wänden und Bäumen zurückweicht
	_pivot.position.y = 1.5
	add_child(_pivot)
	_arm.add_excluded_object(get_rid())
	_arm.margin = 0.3
	var probe := SphereShape3D.new()
	probe.radius = 0.26
	_arm.shape = probe
	_arm.collision_mask = 1 | 128  # Ebene 128: Baumkronen (nur die Kamera sieht sie)
	_pivot.add_child(_arm)

	_camera.fov = 60.0
	_arm.add_child(_camera)
	_camera.make_current()
	_bounce.omni_range = 3.25
	_bounce.light_energy = 0.0
	_bounce.light_color = Color("ffdfa9")
	_bounce.position = Vector3(0, 0.65, 1.15)
	_pivot.add_child(_bounce)
	_apply_camera()


## Sichtprüfung für die drei Arbeitsplätze und die Waage. Die Kamera kann
## hinter der Figur stehen, daher beginnt die Kollisionsprüfung auf Augenhöhe.
func sees_station(point: Vector3) -> bool:
	if not _camera.is_position_in_frustum(point):
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP*1.48, point, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _unhandled_input(event: InputEvent) -> void:
	var window := get_tree().get_first_node_in_group("blocks_pause") as Control
	if AI.preview or (window and window.visible):
		return
	if event.is_action_pressed("jump") and not event.is_echo() and not down and not _interface_open():
		_jump_wanted = JUMP_GRACE
		return
	var motion := event as InputEventMouseMotion
	if motion != null and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= motion.relative.x * Settings.look_speed()
		_pitch = clampf(_pitch - motion.relative.y * Settings.look_speed(), PITCH_LIMITS.x, PITCH_LIMITS.y)
		_apply_camera()
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_UP:
		_distance = clampf(_distance - 0.5, DISTANCE_LIMITS.x, DISTANCE_LIMITS.y)
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_distance = clampf(_distance + 0.5, DISTANCE_LIMITS.x, DISTANCE_LIMITS.y)
	elif button.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_camera()


func _interface_open() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	var pause := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	var chat := get_tree().get_first_node_in_group("chat_panel") as ChatPanel
	var barter := get_tree().get_first_node_in_group("barter_panel") as BarterPanel
	return (barter != null and barter.is_open()) or (chat != null and chat.is_typing()) or (box != null and box.is_open) or (journal != null and journal.visible) or (pause != null and pause.is_open())


func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	# Im Gespräch bleibt die Figur stehen
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	_frame_conversation(box, delta)
	if down or _interface_open():
		_roll_left = 0.0 if down else _roll_left
		_figure.set_moving(false)
		_jump_wanted = 0.0
		# Wer mitten im Sprung ein Gespräch oder Fenster öffnet, landet trotzdem.
		velocity = Vector3.ZERO if _air_time <= 0.0 else Vector3(0.0, velocity.y - GRAVITY * delta, 0.0)
		if _air_time > 0.0:
			move_and_slide()
			_track_air(delta)
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	_jump_wanted -= delta
	if _roll_left > 0.0:
		_roll_left -= delta
		velocity = _roll_direction * ROLL_SPEED
		move_and_slide()
		_figure.rotation.y = atan2(-_roll_direction.x, -_roll_direction.z)
		return
	var slow := 0.45 if Time.get_ticks_msec() < _swing_until_msec else 1.0
	# Anlaufen und Abbremsen statt sofortiger Geschwindigkeit
	var goal := direction * (SPRINT if Input.is_action_pressed("sprint") else SPEED) * slow
	var fall := velocity.y
	velocity.y = 0.0  # sonst bremst der Fall die Laufrichtung in der Luft
	var rate := ACCEL if goal.length() > velocity.length() else DECEL
	velocity = velocity.move_toward(goal, rate * delta)
	velocity.y = -2.0 if is_on_floor() else fall - GRAVITY * delta  # Schwerkraft (Hänge)
	if _jump_wanted > 0.0 and not _jumped and _air_time < JUMP_GRACE:
		_jump_wanted = 0.0
		_jumped = true
		velocity.y = JUMP_SPEED
	move_and_slide()
	_track_air(delta)
	var ground_speed := Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0
	_figure.set_moving(ground_speed > 0.35)
	_figure.set_ground_speed(ground_speed)
	if direction.length() > 0.1:
		var target := atan2(-direction.x, -direction.z)  # Figur blickt entlang -z
		_figure.rotation.y = lerp_angle(_figure.rotation.y, target, minf(1.0, TURN_SPEED * delta))


## Das Geräusch kommt genau dann, wenn ein Fuß aufsetzt.
func _step_sound() -> void:
	if _step_sounds.is_empty() or DisplayServer.get_name() == "headless":
		return
	if indoors:
		_step_player.stream = _wood_step
	elif Terrain3D.trail_edge(Vector2(global_position.x,global_position.z)) < 0:
		_step_player.stream = _stone_step
	else:
		_step_player.stream = _step_sounds[randi() % _step_sounds.size()]
	_step_player.pitch_scale = randf_range(0.92,1.08)
	_step_player.play()


func _track_air(delta: float) -> void:
	if is_on_floor():
		if _air_time > 0.25 and DisplayServer.get_name() != "headless" and not _step_sounds.is_empty():
			_step_player.stream = _wood_step if indoors else _step_sounds[0]
			_step_player.pitch_scale = 0.8
			_step_player.play()
		_air_time = 0.0
		_jumped = false
	else:
		_air_time += delta
	_figure.set_airborne(_jumped or _air_time > 0.25)


## Beide Figuren im Bild halten und danach den alten Blickwinkel wiederherstellen.
func _frame_conversation(box: DialogueBox, delta: float) -> void:
	var center := Vector3.UP * 1.5
	var angle := _yaw
	var pitch := _pitch
	indoors = false
	for room in get_tree().get_nodes_in_group("village_rooms"):
		if room.contains(global_position):
			indoors = true
			break
	var distance := 0.06 if indoors else _distance
	_figure.visible = not indoors and _arm.get_hit_length() > 0.68
	_camera.fov = float(Settings.get_value("fov")) + (12.0 if indoors and not Settings.get_value("steady") else 0.0)
	if not Settings.get_value("steady") and box != null and box.is_open and is_instance_valid(box.focus_3d):
		var to_target := box.focus_3d.global_position - global_position
		center += to_target * 0.5
		var direct := atan2(-to_target.x, -to_target.z)
		_figure.rotation.y = lerp_angle(_figure.rotation.y, direct, minf(1.0, TURN_SPEED * delta))
		var side := 1.0 if angle_difference(direct, _yaw) >= 0.0 else -1.0
		angle = direct + side * 0.93
		distance = 2.07
		pitch = -0.20
	var weight := 1.0 - exp(-6.0 * delta)
	_bounce.light_energy = lerpf(_bounce.light_energy, 0.78 if box != null and box.is_open else 0.0, weight)
	_pivot.position = _pivot.position.lerp(center, weight)
	_pivot.rotation.y = lerp_angle(_pivot.rotation.y, angle, weight)
	_pivot.rotation.x = lerpf(_pivot.rotation.x, pitch, weight)
	_arm.spring_length = 0.06 if indoors else lerpf(_arm.spring_length, distance, weight)


func _apply_camera() -> void:
	_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	_arm.spring_length = 0.06 if indoors else _distance
	_camera.fov = float(Settings.get_value("fov"))


## Pose für das Netz (PlayerSync)
func network_pose() -> Dictionary:
	return {"position": global_position, "yaw": _figure.rotation.y, "moving": velocity.length() > 0.1}


func figure() -> Figure3D:
	return _figure


## Ausweichrolle in Laufrichtung (ohne Eingabe: Blickrichtung). Gibt false zurück, solange sie wartet.
func try_roll() -> bool:
	if down or _roll_left > 0.0 or _jumped or Time.get_ticks_msec() < _roll_ready_msec:
		return false
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	if direction.length() < 0.1:
		direction = Vector3(-sin(_figure.rotation.y), 0.0, -cos(_figure.rotation.y))
	_roll_direction = direction.normalized()
	_roll_left = ROLL_TIME
	_roll_ready_msec = Time.get_ticks_msec() + ROLL_COOLDOWN_MSEC
	_figure.play_roll()
	return true


## Beim Schlagen kurz langsamer
func note_swing() -> void:
	_swing_until_msec = Time.get_ticks_msec() + 350
	_figure.play_attack()


func shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _process(delta: float) -> void:
	if Settings.get_value("steady"):
		_shake = 0.0
	if _shake > 0.001:
		_camera.h_offset = randf_range(-_shake, _shake)
		_camera.v_offset = randf_range(-_shake, _shake)
		_shake = maxf(0.0, _shake - delta * 1.2)
	elif _camera.h_offset != 0.0 or _camera.v_offset != 0.0:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


## Figur sofort zu einem Punkt drehen (weiches Zielen beim Angriff)
func face_point(point: Vector3) -> void:
	var offset := point - global_position
	_figure.rotation.y = atan2(-offset.x, -offset.z)
