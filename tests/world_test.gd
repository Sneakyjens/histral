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
