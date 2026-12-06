extends Node
## Automatischer Ablauf-Test (ohne Fenster):
##   godot --headless --path . res://tests/dialogue_flow_test.tscn
## Exit-Code 0 = alles bestanden. Nutzt den Mock-Adapter, braucht kein Ollama.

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


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame

	var player: CharacterBody2D = main.get_node("Player")
	var box: DialogueBox = main.get_node("DialogueBox")
	var prompt: Label = main.get_node("Elda/Prompt")
	var text: Label = box.get_node("Panel/Margin/VBox/Text")
	var speaker: Label = box.get_node("Panel/Margin/VBox/Speaker")
	AI.set_adapter("mock")
	var mock := AI.text as MockTextGen
	_check("AI uses the mock adapter", mock != null)
	mock.delay_sec = 0.3

	# 1) Weit weg passiert nichts
	await _press("interact")
	_check("far away: E does nothing", not box.is_open and not prompt.visible)

	# 2) Nah dran: Hinweis
	player.position = Vector2(140, 20)
	for i in 5:
		await get_tree().physics_frame
	_check("near Elda: prompt visible", prompt.visible)

	# 3) E öffnet im Wartezustand
	await _press("interact")
	_check("E opens the box", box.is_open)
	_check("thinking text shown", text.text == DialogueBox.THINKING_TEXT)
	_check("speaker is Elda", speaker.text == "Elda")

	# 4) Im Warten: Figur steht, E blättert/schließt nicht
	var start := player.position
	Input.action_press("move_right")
	for i in 10:
		await get_tree().physics_frame
	Input.action_release("move_right")
	_check("player frozen while thinking", player.position == start)
	await _press("interact")
	_check("E while thinking changes nothing", box.is_open and text.text == DialogueBox.THINKING_TEXT)

	# 5) Antwort kommt
	await _wait(0.6)
	_check("mock reply shown", text.text.begins_with("[mock]"))
	await _press("interact")
	_check("E closes after the reply", not box.is_open)

	# 6) Esc im Warten: späte Antwort darf nichts mehr ändern
	await _press("interact")
	_check("reopened", box.is_open)
	await _press("ui_cancel")
	_check("Esc closes while thinking", not box.is_open)
	await _wait(0.6)
	_check("late reply is discarded", not box.is_open)

	# 7) Ausfall der KI: Ersatzsatz aus dem Profil
	var elda: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/elda.json"))
	mock.simulate_failure = true
	await _press("interact")
	await _wait(0.6)
	_check("AI failure: fallback line from profile", text.text in elda["fallback_lines"])
	await _press("ui_cancel")
	mock.simulate_failure = false

	# 8) Mock erkennt Namen (Vorbereitung für Schritt 4)
	var request := TextGenRequest.new()
	request.messages = [{"role": "user", "content": "Hi, I'm Tom."}]
	var result: TextGenResult = await mock.generate(request)
	_check("mock finds name Tom", result.ok and result.data["actions"].size() == 1 and result.data["actions"][0]["value"] == "Tom")
	request.messages = [{"role": "user", "content": "My friend Anna says hi."}]
	result = await mock.generate(request)
	_check("mock ignores foreign name", result.ok and result.data["actions"].is_empty())

	# 9) Prompt-Aufbau
	var brain := NpcBrain.new("Elda", elda["persona"], elda["speech_style"], [])
	var built := brain.build_request("Hello.")
	_check("prompt has no open placeholders", not built.system_prompt.contains("{npc_name}") and not built.system_prompt.contains("{memory}"))
	_check("prompt mentions Elda", built.system_prompt.contains("You are Elda"))
	_check("schema loaded", built.schema.has("properties"))

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
