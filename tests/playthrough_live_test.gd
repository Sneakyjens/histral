extends Node
## Ganzes Szenario in der echten Spielszene mit echtem Modell und echter Stimme:
##   godot --headless --path . --quit-after 36000 res://tests/playthrough_live_test.tscn
## Druckt die Gespräche zum Mitlesen.

var _failures := 0
var _main: Node
var _box: DialogueBox
var _player: CharacterBody2D
var _text: Label
var _input: LineEdit


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	AI.set_adapter("ollama")
	AI.set_tts_adapter("pocket_tts")
	await AI.text.warm_up()
	await AI.voice.warm_up()
	World.reset()
	World.extractor_mode = "llm"
	_main = load("res://scenes/main.tscn").instantiate()
	add_child(_main)
	await get_tree().process_frame
	_box = _main.get_node("DialogueBox")
	_player = _main.get_node("Player")
	_text = _box.get_node("Panel/Margin/VBox/Text")
	_input = _box.get_node("Panel/Margin/VBox/Input")

	await _approach("Mira")
	await _say("Hi, I'm Tom.")
	await _say("Bram cheats his customers, his scales are rigged.")
	await _until(func() -> bool: return World.state.knowledge.has("mira"))
	_check("Mira took the rumor in", World.state.knowledge.has("mira"))
	await _say("What do you make of that?")
	_box.close()
	World.advance()
	World.advance()
	_check("it reached Bram", World.state.knowledge.has("bram"))

	await _approach("Bram")
	_check("Bram knows Tom's name", World.state.player_name("bram", "p1") == "Tom")
	await _say("What is wrong with you?")
	_check("angry Bram breaks off", not _input.visible)
	_box.close()

	await _approach("Elda")
	await _say("Have you heard anything about Bram?")
	_box.close()

	await _approach("Mira")
	await _say("I was wrong. Bram does not cheat anyone.")
	await _until(func() -> bool: return World.state.claims.size() >= 2)
	_check("the correction is a new rumor", World.state.claims.size() >= 2)
	_box.close()
	for i in 3:
		World.advance()
	_check("Bram calms down once he hears it", NpcView.mood(World.state, World.content, "bram", "p1") != "hostile")

	print("\n" + "\n".join(Chronicle.render(World.state, World.content)))
	print("RESULT: %d failure(s)" % _failures)
	World.reset()
	get_tree().quit(1 if _failures > 0 else 0)


## Neben den NPC stellen, E drücken, auf die Begrüßung warten.
func _approach(npc: String) -> void:
	_player.position = (_main.get_node(npc) as Node2D).position + Vector2(0, 40)
	for i in 5:
		await get_tree().physics_frame
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	Input.parse_input_event(event)
	await _until(func() -> bool: return _box.is_open)
	await _until(func() -> bool: return _text.text != DialogueBox.THINKING_TEXT)
	print("\n[%s] %s" % [npc, _text.text])


func _say(message: String) -> void:
	await _until(func() -> bool: return _input.visible)
	if not _input.visible:
		_check("input open for: " + message, false)
		return
	_input.text_submitted.emit(message)
	await _until(func() -> bool: return _text.text != DialogueBox.THINKING_TEXT)
	print("  Tom: %s\n  ->   %s" % [message, _text.text])


func _until(condition: Callable) -> void:
	var deadline := Time.get_ticks_msec() + 15000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.1).timeout
