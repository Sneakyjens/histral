extends CharacterBody2D
## Spielfigur: Bewegung mit WASD oder Pfeiltasten.

const SPEED := 220.0

# Tasten pro Aktion. Physical keys = gleiche Position auf jedem Tastaturlayout.
const KEY_BINDINGS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"interact": [KEY_E],
}


func _ready() -> void:
	_register_input_actions()


func _physics_process(_delta: float) -> void:
	# Im Gespräch bleibt die Figur stehen
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box != null and box.is_open:
		return
	# get_vector liefert eine Richtung mit Länge max. 1 (diagonal nicht schneller)
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * SPEED
	move_and_slide()


func _register_input_actions() -> void:
	for action: String in KEY_BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: Key in KEY_BINDINGS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
