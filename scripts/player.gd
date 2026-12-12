extends CharacterBody2D
## Spielfigur: Bewegung mit WASD oder Pfeiltasten.

const SPEED := 220.0


func _ready() -> void:
	InputBindings.register()


func _physics_process(_delta: float) -> void:
	# Im Gespräch bleibt die Figur stehen
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box != null and box.is_open:
		return
	# get_vector liefert eine Richtung mit Länge max. 1 (diagonal nicht schneller)
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * SPEED
	move_and_slide()
