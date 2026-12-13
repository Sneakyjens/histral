class_name InputBindings
extends RefCounted
## Tastenbelegung für 2D und 3D. Physical keys = gleiche Position auf jedem Tastaturlayout.

const KEY_BINDINGS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"interact": [KEY_E],
	"jump": [KEY_SPACE],
	"sprint": [KEY_SHIFT],
}


static func register() -> void:
	for action: String in KEY_BINDINGS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for key: Key in KEY_BINDINGS[action]:
				var event := InputEventKey.new()
				event.physical_keycode = key
				InputMap.action_add_event(action, event)
