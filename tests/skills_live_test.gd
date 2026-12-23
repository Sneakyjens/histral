extends Node
## Echtes Modell: Wissen Bewohner von Können und Ruf, und nur die, die es wissen dürfen?
## godot --headless --path . res://tests/skills_live_test.tscn (braucht Ollama)

const WHO := "p1"


func _talk(npc: String, lines: Array) -> String:
	var session := NpcSession.new(NpcProfile.load_file("res://data/npcs/%s.json" % npc), WHO)
	session.begin()
	var all := ""
	for line: String in lines:
		var reply: Dictionary = await session.reply_to(line)
		print("YOU  %s\n%s  %s%s" % [line, npc.to_upper(), reply["say"], "  (fallback)" if reply["fallback"] else ""])
		all += " " + str(reply["say"]).to_lower()
	return all


func _ready() -> void:
	AI.set_adapter("ollama")
	await AI.text.warm_up()
	var knows := RegEx.create_from_string("bak|bread|loaf|loaves|oven|crust")
	var failures := 0
	for run in 3:
		World.reset()
		for i in 5:
			World.state.tick += 36
			for j in 2:
				World.state.add_event("work", WHO, "Inn", "", -1, {"text": ""})
		for npc in ["elda", "mira"]:
			World.state.set_relation(npc, WHO, "regard", 50)
			World.state.set_relation(npc, WHO, "trust", 60)
		print("--- run %d" % run)
		var elda := await _talk("elda", ["Hello.", "What do you think I am good at?"])
		var bram := await _talk("bram", ["What do people here say about me?"])
		var digits := RegEx.create_from_string("\\d|level|percent").search(elda + bram) != null
		var ok := knows.search(elda) != null and not digits
		print(("PASS  " if ok else "FAIL  ") + "Elda knows the baker, no numbers spoken")
		failures += 0 if ok else 1
	print("RESULT: %d failure(s)" % failures)
	get_tree().quit(failures)
