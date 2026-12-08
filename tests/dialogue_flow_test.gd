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


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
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
	var echo: Label = box.get_node("Panel/Margin/VBox/Echo")
	var input: LineEdit = box.get_node("Panel/Margin/VBox/Input")
	var elda_brain := main.get_node("Elda").get("_brain") as NpcBrain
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
	_check("no input field while thinking", not input.visible)

	# 4) Im Warten: Figur steht, E blättert/schließt nicht
	var start := player.position
	Input.action_press("move_right")
	for i in 10:
		await get_tree().physics_frame
	Input.action_release("move_right")
	_check("player frozen while thinking", player.position == start)
	await _press("interact")
	_check("E while thinking changes nothing", box.is_open and text.text == DialogueBox.THINKING_TEXT)

	# 5) Antwort kommt, Eingabefeld erscheint
	await _wait(0.6)
	_check("mock reply shown", text.text.begins_with("[mock]"))
	_check("input field shown after reply", input.visible)
	await _press("interact")
	_check("E does not close while the input is open", box.is_open)

	# 6) Leere Eingabe wird ignoriert
	input.text_submitted.emit("   ")
	_check("empty message ignored", input.visible and text.text.begins_with("[mock]"))

	# 7) Spieler stellt sich vor
	input.text = "Hi, I'm Tom."
	input.text_submitted.emit(input.text)
	_check("player line echoed", echo.visible and echo.text == "You: Hi, I'm Tom.")
	_check("thinking again after sending", text.text == DialogueBox.THINKING_TEXT and not input.visible)
	await _wait(0.6)
	_check("Elda answers with the name", text.text == "[mock] Pleased to meet you, Tom.")
	_check("name stored in Elda's memory", elda_brain.player_name == "Tom")
	_check("input field back for the next message", input.visible)

	# 8) Esc schließt
	await _press("ui_cancel")
	_check("Esc closes the conversation", not box.is_open and not input.visible)

	# 9) Esc im Warten: späte Antwort darf nichts mehr ändern
	await _press("interact")
	_check("reopened", box.is_open)
	await _press("ui_cancel")
	_check("Esc closes while thinking", not box.is_open)
	await _wait(0.6)
	_check("late reply is discarded", not box.is_open and not input.visible)

	# 10) Ausfall der KI: Ersatzsatz aus dem Profil
	var elda: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/elda.json"))
	mock.simulate_failure = true
	await _press("interact")
	await _wait(0.6)
	_check("AI failure: fallback line from profile", text.text in elda["fallback_lines"])
	await _press("ui_cancel")
	mock.simulate_failure = false

	# 10b) Spracheingabe: Ctrl halten, sprechen, loslassen
	var voice: VoiceInput = main.get_node("VoiceInput")
	var fake := FakeRecorder.new()
	add_child(fake)
	voice.recorder = fake
	var stt := AI.speech as MockStt
	_check("AI uses the mock speech adapter", stt != null)
	stt.fixed_text = "Hi, I'm Mira."
	await _key(KEY_CTRL, true)
	_check("Ctrl does nothing while the box is closed", not fake.recording)
	await _key(KEY_CTRL, false)
	await _press("interact")
	await _wait(0.6)
	await _key(KEY_CTRL, true)
	_check("holding Ctrl records", fake.recording)
	await _key(KEY_CTRL, false)
	_check("spoken text is sent like typed text", echo.text == "You: Hi, I'm Mira.")
	await _wait(0.6)
	_check("name from speech is remembered", elda_brain.player_name == "Mira")
	fake.amplitude = 0
	await _key(KEY_CTRL, true)
	await _key(KEY_CTRL, false)
	var hint: Label = box.get_node("Panel/Margin/VBox/Hint")
	_check("silence: message, input stays open", hint.text == VoiceInput.STATUS_NOT_HEARD and input.visible)
	fake.amplitude = 8000
	stt.delay_sec = 0.3
	await _key(KEY_CTRL, true)
	await _key(KEY_CTRL, false)
	await _press("ui_cancel")
	await _wait(0.6)
	_check("closed while transcribing: result discarded", not box.is_open)
	stt.delay_sec = 0.0

	# 10c) Sprachausgabe: Eldas Antwort wird mit ihrer Stimme gesprochen
	var tts := AI.voice as MockTts
	_check("AI uses the mock voice adapter", tts != null)
	tts.spoken.clear()
	await _press("interact")
	await _wait(0.8)
	_check("reply is spoken with Elda's voice", tts.spoken.size() >= 1 and tts.spoken[0].begins_with("elda: [mock]"))
	await _press("ui_cancel")

	# 10d) Gerücht im Spiel: Mira erzählen, Zeit vergehen lassen, Bram ist wütend
	World.reset()
	World.extractor_mode = "rules"
	mock.delay_sec = 0.0
	player.position = Vector2(-220, -50)
	for i in 5:
		await get_tree().physics_frame
	await _press("interact")
	await _wait(0.2)
	_check("talking to Mira", speaker.text == "Mira")
	input.text_submitted.emit("Bram cheats his customers.")
	await _wait(0.2)
	_check("Mira heard the rumor", World.state.knowledge.has("mira"))
	await _press("ui_cancel")
	await _key(KEY_F9, true)
	await _key(KEY_F9, true)
	_check("F9 spreads it to Bram", World.state.knowledge.has("bram"))
	var bram_node := main.get_node("Bram")
	_check("Bram's name turns red", (bram_node.get_node("NameTag") as Label).modulate != Color.WHITE)
	player.position = Vector2(360, -210)
	for i in 5:
		await get_tree().physics_frame
	await _press("interact")
	await _wait(0.2)
	_check("Bram's prompt carries the rumor", (bram_node.get("_brain") as NpcBrain).knowledge.contains("you cheat"))
	_check("angry Bram had called out", (bram_node.get_node("Bark") as Label).text.contains("I cheat"))
	_check("Bram remembers no earlier talk yet", (bram_node.get("_brain") as NpcBrain).past_talk.is_empty())
	input.text_submitted.emit("What is wrong?")
	await _wait(0.2)
	_check("angry Bram ends the talk", box.is_open and not input.visible)
	await _press("interact")
	_check("E closes after that", not box.is_open)
	await _press("interact")
	await _wait(0.2)
	_check("next talk remembers what was said", (bram_node.get("_brain") as NpcBrain).past_talk.contains("What is wrong?"))
	await _press("ui_cancel")
	var chronicle := main.get_node("Chronicle")
	await _key(KEY_J, true)
	_check("J opens the chronicle", chronicle.call("is_showing") and str(chronicle.call("shown_text")).contains("Mira told Bram"))
	await _key(KEY_J, true)
	_check("J closes it", not chronicle.call("is_showing"))
	World.reset()

	# 11) Mock erkennt Namen / ignoriert fremde
	var request := TextGenRequest.new()
	request.messages = [{"role": "user", "content": "Hi, I'm Tom."}]
	var result: TextGenResult = await mock.generate(request)
	_check("mock finds name Tom", result.ok and result.data["actions"].size() == 1 and result.data["actions"][0]["value"] == "Tom")
	request.messages = [{"role": "user", "content": "My friend Anna says hi."}]
	result = await mock.generate(request)
	_check("mock ignores foreign name", result.ok and result.data["actions"].is_empty())

	# 12) Prompt-Aufbau
	var fallbacks: Array[String] = []
	var brain := NpcBrain.new("Elda", elda["persona"], elda["speech_style"], fallbacks)
	var built := brain.build_request("Hello.")
	_check("prompt has no open placeholders", not built.system_prompt.contains("{npc_name}") and not built.system_prompt.contains("{memory}"))
	_check("prompt mentions Elda", built.system_prompt.contains("You are Elda"))
	_check("schema loaded", built.schema.has("properties"))

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
