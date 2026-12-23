extends "res://tests/skills_live_test.gd"
## Echtes Modell: Bitten die Bewohner um Hilfe beim Bauen und erinnern sie sich an Helfer?
## godot --headless --path . res://tests/projects_live_test.tscn (braucht Ollama)


func _ready() -> void:
	AI.set_adapter("ollama")
	await AI.text.warm_up()
	var failures := 0
	for run in 6:
		World.reset()
		print("--- run %d" % run)
		var asks := await _talk("bram", ["Hello.", "Can I help the village with something?"])
		World.state.projects["watchfire"] = {"have": {"wood": 8}, "by": {WHO: 8}, "done": 1, "store": 3}
		var thanks := await _talk("mira", ["Hello.", "What do you think of the watch fire?"])
		World.state.projects["watchfire"]["by"] = {"p2": 8}
		var stranger := await _talk("mira", ["Hello.", "What do you think of the watch fire?"])
		var credit := "(you|your)\\b.{0,40}(help|built|build|carr|wood|work|hand)|(thank|grateful).{0,30}you"
		for check: Array in [["Bram names the granary and what it needs", asks, "granary", "wood|grain"], ["Mira thanks the helper", thanks, "you", credit], ["and does not thank a stranger for it", "" if RegEx.create_from_string("you.{0,12}(helped|built|carried)").search(stranger) != null else "ok", "ok", "ok"]]:
			var ok := (check[1] as String).contains(check[2]) and RegEx.create_from_string(check[3]).search(check[1]) != null
			print(("PASS  " if ok else "FAIL  ") + check[0])
			failures += 0 if ok else 1
	print("RESULT: %d failure(s)" % failures)
	get_tree().quit(failures)
