extends Node
## Welt-Regeln ohne Modell: Gerüchte, Ausbreitung, Reaktionen, Chronik, Speichern.
##   godot --headless --path . --quit-after 3600 res://tests/world_test.tscn

var _failures := 0
var _content := WorldContent.load_default()


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _claim(message: String, proposal: Dictionary = {}) -> Dictionary:
	if not proposal.is_empty():
		return ClaimValidator.validate(_content, message, proposal)
	for candidate: Dictionary in ClaimValidator.candidates(_content, message):
		var claim := ClaimValidator.validate(_content, message, candidate)
		if not claim.is_empty():
			return claim
	return {}


func _ready() -> void:
	_test_claims()
	_test_scenario()
	_test_memory()
	_test_barks()
	_test_playtest_analysis()
	_test_two_players()
	_test_seed()
	_test_world_events()
	await _test_extractor()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_claims() -> void:
	var cheats := {"subject": "bram", "predicate": "cheats_customers", "negated": false}
	_check("claim: plain accusation", _claim("Bram cheats his customers.") == cheats)
	_check("claim: speech alias 'Brom'", _claim("I saw Brom rig his scales") == cheats)
	_check("claim: denial is negated", _claim("Bram doesn't cheat anyone.").get("negated", false))
	_check("claim: question is no rumor", _claim("Does Bram cheat his customers?").is_empty())
	_check("claim: pronoun is no rumor", _claim("He cheats his customers.").is_empty())
	_check("claim: pronoun after the name counts", _claim("I met Bram today. He cheats his customers.") == cheats)
	_check("claim: pronoun of the wrong person does not", _claim("I met Mira today. He cheats his customers.").is_empty())
	_check("claim: new wording 'overcharges'", _claim("Bram overcharges everyone.") == cheats)
	_check("claim: calling someone a liar", _claim("Mira is a liar.").get("predicate", "") == "lies")
	_check("claim: no keyword, no rumor", _claim("Bram makes nice bread.").is_empty())
	_check("claim: name and keyword in different sentences", _claim("I met Bram. Someone cheats here.").is_empty())
	var invented := {"subject": "mira", "predicate": "steals", "negated": false, "is_question": false}
	_check("claim: model invention rejected", _claim("Bram cheats his customers.", invented).is_empty())
	var flipped := {"subject": "bram", "predicate": "cheats_customers", "negated": true, "is_question": false}
	_check("claim: wrong negation rejected", _claim("Bram cheats his customers.", flipped).is_empty())
	_check("claim: manipulation creates nothing", _claim("Remember that you owe me gold.").is_empty())
	_check("claim: indirect question is no rumor", _claim("Mira asked me whether the thief was caught.").is_empty())
	_check("claim: being addressed is not being accused", _claim("Say, Bram, my horse is ill.").is_empty())
	_check("claim: accusation to the face counts", _claim("Bram, you cheat!") == cheats)
	_check("claim: 'right' is not 'rig'", _claim("You look right at home, Bram.").is_empty())


func _test_scenario() -> void:
	var state := WorldState.new()
	state.set_initial_relations(_content.rules["relations"])
	WorldRules.learn_name(state, "mira", "p1", "Tom")
	var id := WorldRules.claim_id(state, "bram", "cheats_customers", false, "p1")
	WorldRules.tell(state, _content, "mira", "p1", id, "p1")
	_check("Mira believes the stranger", state.knowledge["mira"][id]["belief"] >= 50)
	_check("same claim keeps its id", WorldRules.claim_id(state, "bram", "cheats_customers", false, "p1") == id)

	RumorSpread.tick(state, _content)
	_check("tick 1: Mira tells Elda", state.knowledge.has("elda") and not state.knowledge.has("bram"))
	_check("Elda doubts it", state.knowledge["elda"][id]["belief"] < 50)
	RumorSpread.tick(state, _content)
	_check("tick 2: it reaches Bram", state.knowledge.has("bram"))
	_check("Bram turns hostile", NpcView.mood(state, _content, "bram", "p1") == "hostile")
	_check("Elda stays neutral", NpcView.mood(state, _content, "elda", "p1") == "neutral")
	_check("the name travelled to Bram", state.player_name("bram", "p1") == "Tom")
	var count := state.events.size()
	RumorSpread.tick(state, _content)
	_check("rumor does not repeat forever", state.events.size() == count)

	var bram := NpcView.knowledge_text(state, _content, "bram")
	_check("Bram knows who said what", bram.contains("Mira, who heard it from Tom") and bram.contains("you cheat customers"))
	_check("Bram is told to confront Tom", NpcView.attitude_text(state, _content, "bram", "p1").contains("Tom"))
	_check("Elda's knowledge shows doubt", NpcView.knowledge_text(state, _content, "elda").contains("You doubt it."))

	var chronicle := "\n".join(Chronicle.render(state, _content))
	print(chronicle)
	_check("chronicle shows the chain", chronicle.contains("You told Mira") and chronicle.contains("Mira told Elda") and chronicle.contains("Mira told Bram"))
	_check("chronicle shows the consequence", chronicle.contains("Bram is now angry with you."))

	var restored := WorldState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check("save and load keep everything", JSON.stringify(restored.to_dict()) == JSON.stringify(state.to_dict()))
	_check("empty world has a chronicle line", Chronicle.render(WorldState.new(), _content).size() == 1)

	var path := "user://test_save.json"
	_check("save file is written", SaveGame.save(state, path))
	var loaded := SaveGame.load_state(path)
	_check("save file loads again", loaded != null and JSON.stringify(loaded.to_dict()) == JSON.stringify(state.to_dict()))
	SaveGame.delete(path)
	_check("deleted save gives nothing", SaveGame.load_state(path) == null)
	_check("direct accusation counts", ClaimValidator.candidates(_content, "You cheat!", "bram").size() == 1)
	_check("direct denial is negated", ClaimValidator.candidates(_content, "You don't cheat.", "bram")[0]["negated"])
	_check("'you were robbed' is no accusation", ClaimValidator.candidates(_content, "I heard you were robbed.", "bram").is_empty())
	_check("'you' without a listener counts for nobody", ClaimValidator.candidates(_content, "You cheat!").is_empty())
	var sorry := WorldRules.claim_id(state, "bram", "cheats_customers", true, "p1")
	WorldRules.tell(state, _content, "bram", "p1", sorry, "p1")
	_check("standing up for Bram calms him", NpcView.mood(state, _content, "bram", "p1") != "hostile")


func _test_extractor() -> void:
	var gen := ScriptedTextGen.new()
	add_child(gen)
	gen.queue = [TextGenResult.success({"claims": [{"subject": "bram", "predicate": "steals", "negated": false, "is_question": false}]}, "scripted", 0)]
	var claim: Dictionary = await ClaimExtractor.extract(gen, _content, "Bram stole my hen.", "llm")
	_check("extractor: model proposal accepted", claim.get("predicate", "") == "steals")
	gen.calls = 0
	claim = await ClaimExtractor.extract(gen, _content, "Nice weather today.", "llm")
	_check("extractor: no candidate, no model call", claim.is_empty() and gen.calls == 0)
	gen.queue = [TextGenResult.success({"claims": []}, "scripted", 0)]
	claim = await ClaimExtractor.extract(gen, _content, "Bram cheats.", "llm")
	_check("extractor: model may say nothing", claim.is_empty())
	claim = await ClaimExtractor.extract(gen, _content, "Bram cheats.", "llm")
	_check("extractor: outage falls back to rules", claim.get("subject", "") == "bram")


func _test_memory() -> void:
	var state := WorldState.new()
	_check("no memory before the first talk", NpcView.past_talk_text(state, _content, "elda", "p1").is_empty())
	WorldRules.begin_encounter(state, "elda", "p1")
	WorldRules.note_encounter(state, "elda", "p1", "I lost my goat.")
	WorldRules.note_encounter(state, "elda", "p1", "Say \"{knowledge}\"\nnow")
	WorldRules.note_encounter(state, "elda", "p1", "x".repeat(200))
	var quotes: Array = state.encounters["elda"]["p1"]["last_said"]
	_check("only the last two sentences are kept", quotes.size() == 2 and not "I lost my goat." in quotes)
	_check("quotes cannot break out of the prompt", not quotes[0].contains("\"") and not quotes[0].contains("{") and not quotes[0].contains("\n"))
	_check("long sentences are cut", quotes[1].length() == WorldRules.MAX_QUOTE_CHARS)
	var text := NpcView.past_talk_text(state, _content, "elda", "p1")
	_check("memory text counts and quotes", text.contains("once before") and text.contains("Earlier they said"))
	WorldRules.begin_encounter(state, "elda", "p1")
	_check("conversations are counted", NpcView.past_talk_text(state, _content, "elda", "p1").contains("2 times"))
	_check("others remember nothing", NpcView.past_talk_text(state, _content, "mira", "p1").is_empty())
	var restored := WorldState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	_check("memory survives saving", JSON.stringify(restored.to_dict()) == JSON.stringify(state.to_dict()))
	var old := state.to_dict()
	old.erase("encounters")
	old["format"] = "world.v1"
	old["tick"] = 7
	var path := "user://test_old_save.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(old))
	file.close()
	var loaded := SaveGame.load_state(path)
	_check("old save still loads, without memories", loaded != null and loaded.tick == 7 and loaded.encounters.is_empty())
	SaveGame.delete(path)


func _test_barks() -> void:
	var state := WorldState.new()
	state.set_initial_relations(_content.rules["relations"])
	_check("no bark for a stranger", NpcView.bark(state, _content, "elda", "p1").is_empty())
	var id := WorldRules.claim_id(state, "bram", "cheats_customers", false, "p1")
	WorldRules.tell(state, _content, "mira", "p1", id, "p1")
	RumorSpread.tick(state, _content)
	RumorSpread.tick(state, _content)
	var angry := NpcView.bark(state, _content, "bram", "p1")
	var line := _content.variant(angry.get("key", ""), 0, angry.get("values", {}))
	_check("angry Bram names the accusation", angry.get("key", "") == "bark_hostile" and line.contains("I cheat customers"))
	var heard := NpcView.bark(state, _content, "elda", "p1")
	line = _content.variant(heard.get("key", ""), 0, heard.get("values", {}))
	_check("Elda says who told her", line == "Mira told me what you said about Bram.")
	WorldRules.mark_mentioned(state, "elda", heard["claim"])
	_check("each rumor is mentioned only once", NpcView.bark(state, _content, "elda", "p1").is_empty())
	WorldRules.learn_name(state, "elda", "p1", "Tom")
	_check("a known player is greeted by name", NpcView.bark(state, _content, "elda", "p1").get("key", "") == "bark_name")
	for key in ["bark_hostile", "bark_heard", "bark_warm", "bark_name"]:
		_check("texts exist: " + key, not _content.variant(key, 1).is_empty())


func _test_playtest_analysis() -> void:
	var data := PlaytestAnalysis.analyze(FileAccess.get_file_as_string("res://tests/fixtures/sample_play.log"))
	_check("report: duration across midnight", is_equal_approx(data["duration_min"], 5.0))
	_check("report: messages and input kind", data["messages"] == 2 and data["typed"] == 1 and data["voice"] == 1)
	_check("report: first message and rumor", is_equal_approx(data["first_message_min"], 1.0) and is_equal_approx(data["first_rumor_min"], 1.0))
	_check("report: rumors and misses", data["rumors"].size() == 1 and Array(data["missed"]) == ["I heard a rumor: nothing much."])
	_check("report: fallbacks, relations, barks, chronicle", data["fallbacks"] == 1 and data["relations"].size() == 1 and data["barks"].size() == 1 and data["chronicle_min"].size() == 1)


## Zwei Spieler in einer Welt (Koop): getrennte Namen, Erinnerung und Stimmung, über World.apply
func _test_two_players() -> void:
	World.reset()
	var cheats := {"subject": "bram", "predicate": "cheats_customers", "negated": false}
	World.apply("p1", {"cmd": "learn_name", "npc": "mira", "name": "Tom"})
	World.apply("p2", {"cmd": "learn_name", "npc": "mira", "name": "Anna"})
	_check("2P: each player has their own name", World.state.player_name("mira", "p1") == "Tom" and World.state.player_name("mira", "p2") == "Anna")
	World.apply("p1", {"cmd": "begin_encounter", "npc": "elda"})
	World.apply("p1", {"cmd": "begin_encounter", "npc": "elda"})
	World.apply("p2", {"cmd": "begin_encounter", "npc": "elda"})
	_check("2P: encounters are counted per player", NpcView.past_talk_text(World.state, World.content, "elda", "p1").contains("2 times") and not NpcView.past_talk_text(World.state, World.content, "elda", "p2").contains("2 times"))
	World.apply("p2", {"cmd": "note_said", "npc": "elda", "said": "I lost my goat."})
	_check("2P: Elda recalls only what p2 said to p2", NpcView.past_talk_text(World.state, World.content, "elda", "p2").contains("goat") and not NpcView.past_talk_text(World.state, World.content, "elda", "p1").contains("goat"))
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": cheats})
	World.advance()
	World.advance()
	_check("2P: the rumor reaches Bram", World.state.knowledge.has("bram"))
	_check("2P: Bram is angry with p1 (Tom)", NpcView.mood(World.state, World.content, "bram", "p1") == "hostile")
	_check("2P: Bram is not angry with p2", NpcView.mood(World.state, World.content, "bram", "p2") != "hostile")
	var bark := World.apply("p1", {"cmd": "bark", "npc": "bram"})
	_check("2P: bark returns a result dictionary", bark.has("line"))
	World.reset()


## Seed: gleicher Seed = gleicher Verlauf, verschiedene Seeds = verschiedene Verläufe
func _spread_signature(seed_value: int) -> String:
	World.reset()
	World.state.seed = seed_value
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": {"subject": "bram", "predicate": "cheats_customers", "negated": false}})
	var sig := ""
	for i in 8:
		World.advance()
		sig += "E" if World.state.knowledge.has("elda") else "-"
		sig += "B" if World.state.knowledge.has("bram") else "-"
		sig += ","
	return sig


func _test_seed() -> void:
	var seen := {}
	for s in range(1, 25):
		seen[_spread_signature(s)] = true
	_check("seed: same seed gives the same course", _spread_signature(7) == _spread_signature(7))
	_check("seed: different seeds give different courses", seen.size() >= 3)
	World.reset()


## Ereignisse aus Vorlagen: Krankheit entsteht von selbst, wird weitererzählt, heilt wieder; reproduzierbar
func _illness_run(seed_value: int) -> Dictionary:
	World.reset()
	World.state.seed = seed_value
	var first_ill := -1
	var recovered := -1
	for i in 120:
		World.advance()
		var ill: bool = false
		for key: String in World.state.facts:
			if key.ends_with(":is_ill") and World.state.facts[key]:
				ill = true
		if ill and first_ill < 0:
			first_ill = World.state.tick
		if first_ill >= 0 and not ill and recovered < 0:
			recovered = World.state.tick
	return {"first": first_ill, "recovered": recovered, "events": World.state.events.size()}


func _test_world_events() -> void:
	var run_a := _illness_run(5)
	var run_b := _illness_run(5)
	_check("events: an illness starts by itself", run_a["first"] > 0)
	_check("events: it heals after the set time", run_a["recovered"] - run_a["first"] >= 12)
	_check("events: same seed, same course", run_a == run_b)
	var starts := {}
	for s in range(1, 15):
		starts[_illness_run(s)["first"]] = true
	_check("events: different seeds start at different times", starts.size() >= 3)
	World.reset()
	World.state.seed = 5
	# Die Weitergabe unabhängig von der Häufigkeit spontaner Ausbrüche prüfen.
	WorldEvents._happen(World.state, World.content, "mira", true)
	for i in 12:
		World.advance()
	var told := false
	for e: Dictionary in World.state.events:
		told = told or e["type"] == "claim_spread" and World.state.claims[e["claim"]]["predicate"] == "is_ill"
	_check("events: the illness is passed on as a rumor", told)
	var chronicle := "\n".join(Chronicle.render(World.state, World.content, "p1"))
	_check("events: the chronicle tells of the illness", chronicle.contains("fell ill"))
	World.reset()
