extends CharacterBody3D
## Spielfigur in 3D mit Verfolgerkamera (Blick hinter der Figur).
## WASD/Pfeile: laufen relativ zur Kamera. Rechte Maustaste halten: umsehen. Mausrad: Zoom.

const SPEED := 4.4  # Meter pro Sekunde (2D: 220 Pixel bei 50 Pixel pro Meter)
const LOOK_SPEED := 0.005
const TURN_SPEED := 10.0  # wie schnell sich die Figur zur Laufrichtung dreht
const PITCH_LIMITS := Vector2(-1.2, -0.1)  # Blick nach unten (Radiant)
const DISTANCE_LIMITS := Vector2(2.5, 10.0)

var _yaw := 0.0
var _pitch := -0.45
var _distance := 5.0
var _figure := Figure3D.new()
var _pivot := Node3D.new()
var _arm := SpringArm3D.new()


func _ready() -> void:
	InputBindings.register()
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
	add_child(_figure)
	# Kamera hängt an einem Arm, der vor Wänden und Bäumen zurückweicht
	_pivot.position.y = 1.5
	add_child(_pivot)
	_arm.add_excluded_object(get_rid())
	_arm.margin = 0.3
	_pivot.add_child(_arm)
	var camera := Camera3D.new()
	camera.fov = 60.0
	_arm.add_child(camera)
	camera.make_current()
	_apply_camera()


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= motion.relative.x * LOOK_SPEED
		_pitch = clampf(_pitch - motion.relative.y * LOOK_SPEED, PITCH_LIMITS.x, PITCH_LIMITS.y)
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
	if box != null and box.is_open:
		_figure.set_moving(false)
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := Basis(Vector3.UP, _yaw) * Vector3(input.x, 0.0, input.y)
	velocity = direction * SPEED
	move_and_slide()
	_figure.set_moving(direction.length() > 0.1)
	if direction.length() > 0.1:
		var target := atan2(-direction.x, -direction.z)  # Figur blickt entlang -z
		_figure.rotation.y = lerp_angle(_figure.rotation.y, target, minf(1.0, TURN_SPEED * delta))


func _apply_camera() -> void:
	_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	_arm.spring_length = _distance


## Pose für das Netz (PlayerSync)
func network_pose() -> Dictionary:
	return {"position": global_position, "yaw": _figure.rotation.y, "moving": velocity.length() > 0.1}
