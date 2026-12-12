extends Node
## Zwei Spieler sprechen gleichzeitig mit Elda: getrennte Sitzungen, Gehirne und Erinnerungen (Mock-KI).
##   godot --headless --path . --quit-after 3600 res://tests/session_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	await get_tree().process_frame
	World.reset()
	var profile := NpcProfile.load_file("res://data/npcs/elda.json")
	_check("profile loads with brain", profile != null and profile.has_brain())
	var a := NpcSession.new(profile, "p1")
	var b := NpcSession.new(profile, "p2")
	_check("sessions have separate brains", a.brain != b.brain)
	a.begin()
	b.begin()
	# beide fragen gleichzeitig (Coroutinen laufen nebeneinander)
	var results := {}
	_run(a, "Hello.", "a", results)
	_run(b, "Hello.", "b", results)
	while results.size() < 2:
		await get_tree().process_frame
	_check("both get an answer", not str(results["a"]["say"]).is_empty() and not str(results["b"]["say"]).is_empty())
	World.apply("p1", {"cmd": "learn_name", "npc": "elda", "name": "Tom"})
	_check("p1's name is not p2's name", World.state.player_name("elda", "p1") == "Tom" and World.state.player_name("elda", "p2") == "")
	_check("a's history is separate from b's", a.brain._history.size() == 2 and b.brain._history.size() == 2)
	await _run_and_wait(a, "How is the weather?")
	_check("only a's history grew", a.brain._history.size() == 4 and b.brain._history.size() == 2)
	World.reset()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _run(session: NpcSession, text: String, key: String, results: Dictionary) -> void:
	results[key] = await session.reply_to(text)


func _run_and_wait(session: NpcSession, text: String) -> void:
	await session.reply_to(text)
