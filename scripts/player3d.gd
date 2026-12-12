extends CharacterBody3D
## Spielfigur in 3D: WASD oder Pfeiltasten, feste schräge Kamera von oben.

const SPEED := 4.4  # Meter pro Sekunde (2D: 220 Pixel bei 50 Pixel pro Meter)
const CAMERA_OFFSET := Vector3(0, 12, 8)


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
	var figure := Figure3D.new()
	figure.color = Color(0.93, 0.75, 0.3)
	add_child(figure)
	var camera := Camera3D.new()
	camera.fov = 45.0
	camera.position = CAMERA_OFFSET
	camera.rotation.x = -atan2(CAMERA_OFFSET.y, CAMERA_OFFSET.z)
	add_child(camera)
	camera.make_current()


func _physics_process(_delta: float) -> void:
	# Im Gespräch bleibt die Figur stehen
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box != null and box.is_open:
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = Vector3(direction.x, 0.0, direction.y) * SPEED
	move_and_slide()
