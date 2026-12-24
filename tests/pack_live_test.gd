extends "res://tests/skills_live_test.gd"
## Echtes Modell: Rät Bram zur Gruppe, und dankt er dem, der das Rudel vertrieben hat?
## godot --headless --path . res://tests/pack_live_test.tscn (braucht Ollama)


func _ready() -> void:
	AI.set_adapter("ollama")
	await AI.text.warm_up()
	var failures := 0
	for run in 4:
		print("--- run %d" % run)
		World.reset()
		var leader := Fauna.wolf_name(int(World.state.packs[0]["leader"]))
		var advice := await _talk("bram", ["Hello.", "Can I fight the wolf pack on my own?"])
		Fauna.killed(World.state, int(World.state.packs[0]["leader"]))
		World.pack_broken(int(World.state.packs[0]["id"]), leader, [World.LOCAL_PLAYER_ID])
		var thanks := await _talk("bram", ["Hello again.", "Have you heard about the wolves?"])
		for check: Array in [["Bram warns against going alone", advice, "alone|leader|other|friend|partner|together|howl"], ["Bram thanks for the broken pack", thanks, "thank|grateful|owe"]]:
			var ok := RegEx.create_from_string(check[2]).search(check[1]) != null
			print(("PASS  " if ok else "FAIL  ") + check[0])
			failures += 0 if ok else 1
	print("RESULT: %d failure(s)" % failures)
	get_tree().quit(failures)
