extends Node
## Ablauf in der 3D-Probeszene (Mock, ohne Fenster):
##   godot --headless --path . --quit-after 3600 res://tests/flow3d_test.tscn
## Nähe, Gespräch, Gerücht bis Bram, Zuruf, Erinnerung - wie im 2D-Test.

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _press(action: String) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().physics_frame
	await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _go_to(player: Node3D, spot: Vector3) -> void:
	player.position = spot
	for i in 6:
		await get_tree().physics_frame


func _ready() -> void:
	var main: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	AI.set_adapter("mock")
	AI.set_tts_adapter("mock")
	World.reset()
	World.extractor_mode = "rules"
	var mock := AI.text as MockTextGen
	mock.delay_sec = 0.0

	var player: CharacterBody3D = main.get_node("Player")
	var box: DialogueBox = main.get_node("DialogueBox")
	var speaker: Label = box.find_child("Speaker", true, false)
	var input: LineEdit = box.get_node("Panel/Margin/VBox/Input")
	_check("the 3D scene has a camera", get_viewport().get_camera_3d() != null)

	await _press("interact")
	_check("far away: E does nothing", not box.is_open)
	await _go_to(player, Vector3(2.8, 0, 2.4))
	await _press("interact")
	await _wait(0.2)
	_check("near Elda: E opens the talk", box.is_open and speaker.text == "Elda")
	_check("input field after the reply", input.visible)
	await _press("ui_cancel")
	_check("Esc closes", not box.is_open)
	var scales := get_tree().get_first_node_in_group("mill_scales") as Node3D
	await _go_to(player, scales.global_position + Vector3(0, 0, 1.2))
	await _wait(0.1)
	await _press("interact")
	_check("the scales can be inspected", box.is_open and speaker.text == "Mill scales")
	_check("camera targets the scales", box.focus_3d == scales)
	_check("the journal records the evidence", "\n".join(Chronicle.render(World.state, World.content)).contains(WorldRules.scale_clue(World.state)))
	await _press("ui_cancel")
	_check("no accusation made by looking", World.state.claims.is_empty())

	# Gerücht: Mira erzählen, Zeit vergeht, Bram wird wütend
	await _go_to(player, Vector3(-4.4, 0, -1.0))
	await _press("interact")
	await _wait(0.2)
	_check("talking to Mira", speaker.text == "Mira")
	_check("camera targets Mira", box.focus_3d == main.get_node("Mira"))
	input.text_submitted.emit("Bram cheats his customers.")
	await _wait(0.2)
	_check("Mira heard the rumor", World.state.knowledge.has("mira"))
	await _press("ui_cancel")
	await _key(KEY_F9)
	await _key(KEY_F9)
	_check("it reached Bram", World.state.knowledge.has("bram"))
	var bram: Node = main.get_node("Bram")
	await _go_to(player, Vector3(7.2, 0, -4.2))
	var bark := ""
	for label: Node in bram.get_children():
		if label is Label3D and (label as Label3D).autowrap_mode != TextServer.AUTOWRAP_OFF:
			bark = (label as Label3D).text
	_check("angry Bram calls out the accusation", bark.contains("I cheat"))
	await _press("interact")
	await _wait(0.2)
	_check("Bram's prompt carries the rumor", (bram.get("_brain") as NpcBrain).knowledge.contains("you cheat"))
	await _press("ui_cancel")
	main.queue_free()
	await _wait(0.25)
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
