extends CharacterBody3D
## Spielfigur in 3D mit Verfolgerkamera (Blick hinter der Figur).
## WASD/Pfeile: laufen relativ zur Kamera. Rechte Maustaste halten: umsehen. Mausrad: Zoom.

const SPEED := 4.4  # Meter pro Sekunde (2D: 220 Pixel bei 50 Pixel pro Meter)
const ACCEL := 26.0  # Meter pro Sekunde zum Quadrat beim Anlaufen
const DECEL := 34.0  # beim Abbremsen

const TURN_SPEED := 10.0  # wie schnell sich die Figur zur Laufrichtung dreht
const PITCH_LIMITS := Vector2(-1.2, -0.1)  # Blick nach unten (Radiant)
var DISTANCE_LIMITS := Vector2(2.5, 10.0)
const ROLL_SPEED := 8.5
const ROLL_TIME := 0.42
const ROLL_COOLDOWN_MSEC := 1100  # wie combat.json (roll_cooldown)

var _yaw := 0.0
var _pitch := -0.45
var _distance := 5.0
var _figure := Figure3D.new()
var _pivot := Node3D.new()
var _arm := SpringArm3D.new()
var _camera := Camera3D.new()
var _roll_left := 0.0
var _roll_direction := Vector3.ZERO
var _roll_ready_msec := 0
var _swing_until_msec := 0
var _shake := 0.0
var _step_distance := 0.0
var _step_sounds: Array = []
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
	# Kamera hängt an einem Arm, der vor Wänden und Bäumen zurückweicht
	_pivot.position.y = 1.5
	add_child(_pivot)
	_arm.add_excluded_object(get_rid())
	_arm.margin = 0.3
	_arm.collision_mask = 1 | 128  # Ebene 128: Baumkronen (nur die Kamera sieht sie)
	_pivot.add_child(_arm)

	_camera.fov = 60.0
	_arm.add_child(_camera)
	_camera.make_current()
	_apply_camera()


func _unhandled_input(event: InputEvent) -> void:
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


func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and not button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	# Im Gespräch bleibt die Figur stehen
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	# Im Gespräch fährt die Kamera näher heran, danach zurück
	var wanted := minf(_distance, 3.2) if box != null and box.is_open else _distance
	_arm.spring_length = lerpf(_arm.spring_length, wanted, minf(1.0, 4.0 * delta))
	if box != null and box.is_open:
		_figure.set_moving(false)
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	if _roll_left > 0.0:
		_roll_left -= delta
		velocity = _roll_direction * ROLL_SPEED
		move_and_slide()
		_figure.rotation.y = atan2(-_roll_direction.x, -_roll_direction.z)
		return
	var slow := 0.45 if Time.get_ticks_msec() < _swing_until_msec else 1.0
	# Anlaufen und Abbremsen statt sofortiger Geschwindigkeit
	var goal := direction * SPEED * slow
	var rate := ACCEL if goal.length() > velocity.length() else DECEL
	var fall := velocity.y
	velocity = velocity.move_toward(goal, rate * delta)
	velocity.y = -2.0 if is_on_floor() else fall - 24.0 * delta  # Schwerkraft (Hänge)
	move_and_slide()
	_figure.set_moving(velocity.length() > 0.35)
	_figure.set_move_speed(velocity.length() / SPEED)
	_step_distance += velocity.length() * delta
	if _step_distance > 1.9 and not _step_sounds.is_empty() and DisplayServer.get_name() != "headless":
		_step_distance = 0.0
		_step_player.stream = _step_sounds[randi() % _step_sounds.size()]
		_step_player.play()
	if direction.length() > 0.1:
		var target := atan2(-direction.x, -direction.z)  # Figur blickt entlang -z
		_figure.rotation.y = lerp_angle(_figure.rotation.y, target, minf(1.0, TURN_SPEED * delta))


func _apply_camera() -> void:
	_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	_arm.spring_length = _distance
	_camera.fov = float(Settings.get_value("fov"))


## Pose für das Netz (PlayerSync)
func network_pose() -> Dictionary:
	return {"position": global_position, "yaw": _figure.rotation.y, "moving": velocity.length() > 0.1}


func figure() -> Figure3D:
	return _figure


## Ausweichrolle in Laufrichtung (ohne Eingabe: Blickrichtung). Gibt false zurück, solange sie wartet.
func try_roll() -> bool:
	if _roll_left > 0.0 or Time.get_ticks_msec() < _roll_ready_msec:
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
