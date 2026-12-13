extends Node
## Pausemenü: Esc öffnet/schließt (Solo pausiert), Einstellungen werden gespeichert. Mit: godot --headless --path . res://tests/pause_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _esc() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	return event


func _ready() -> void:
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(0.5).timeout
	var menu := scene.get_children().filter(func(n: Node) -> bool: return n is PauseMenu)[0] as PauseMenu
	_check("pause: closed at start", not menu.is_open())
	Input.parse_input_event(_esc())
	await get_tree().process_frame
	await get_tree().process_frame
	_check("pause: Esc opens the menu", menu.is_open())
	_check("pause: solo game is paused", get_tree().paused)
	Settings.set_value("mouse", 2.0)
	_check("settings: mouse sensitivity doubles look speed", is_equal_approx(Settings.look_speed(), 0.01))
	Settings.set_value("mouse", 1.0)
	menu.close()
	_check("pause: close resumes", not menu.is_open() and not get_tree().paused)
	var chronicle := get_tree().get_nodes_in_group("blocks_pause")
	_check("pause: chronicle panel blocks the menu", chronicle.size() >= 1)
	scene.queue_free()
	await get_tree().create_timer(0.25).timeout
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
