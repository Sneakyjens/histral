extends "res://tests/skills_live_test.gd"
## Echtes Modell: Kennen die Leute Stonefold, und wissen Tess und Hazel, warum das Korn fehlt?
## godot --headless --path . res://tests/road_live_test.tscn (braucht Ollama)


func _ready() -> void:
	AI.set_adapter("ollama")
	await AI.text.warm_up()
	var failures := 0
	for run in 4:
		print("--- run %d" % run)
		World.reset()
		var mira := await _talk("mira", ["Hello.", "Who lives in Stonefold?"])
		var s := World.state
		WorldRules.tell(s, World.content, "tess", "mira", WorldRules.claim_id(s, "bram", "cheats_customers", false, "p2"), "p2")
		s.facts[Road.TRIP] = {"phase": Road.THERE, "since": s.tick - 20, "step": 0}
		Road.tick(s, World.content)
		s.facts.erase(Road.TRIP)
		Economy.take(s, World.content, "hazel", "grain", Economy.stock(s, World.content, "hazel", "grain"))
		var tess := await _talk("tess", ["Hello.", "How was your last trip to the village?"])
		var hazel := await _talk("hazel", ["Hello.", "How is the cheese coming along?"])
		for check: Array in [["Mira names Hazel or Tess", mira, "hazel|tess"], ["Tess tells about Bram", tess, "bram"], ["Hazel misses her grain", hazel, "grain"]]:
			var ok := RegEx.create_from_string(check[2]).search(check[1]) != null
			print(("PASS  " if ok else "FAIL  ") + check[0])
			failures += 0 if ok else 1
	print("RESULT: %d failure(s)" % failures)
	get_tree().quit(failures)
