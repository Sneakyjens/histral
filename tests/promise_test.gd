extends Node
## Versprechen und Verhör. godot --headless --path . --quit-after 3600 res://tests/promise_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	var c := WorldContent.load_default()
	c.rules["event_chance_percent"] = 0
	for phrase: String in ["I promise to bring you two loaves of bread", "I'll bring you some bread tomorrow", "I will fetch you fish"]:
		_check("promise parser: '%s'" % phrase, not PromiseRules.parse(c, phrase).is_empty())
	for phrase: String in ["I will have bread", "I'll give you bread", "Can I buy bread", "I will buy a sword", "Please bring me bread"]:
		_check("promise parser ignores '%s'" % phrase, PromiseRules.parse(c, phrase).is_empty())
	_check("promise parser: item and quantity", PromiseRules.parse(c, "I promise to bring you two loaves of bread") == {"item": "bread", "quantity": 2})
	# gehalten
	var s := WorldState.new()
	s.set_initial_relations(c.rules.get("relations", {}))
	s.inventory["p1"] = {"coins": 20, "items": {"bread": 2}}
	_check("promise: made once", PromiseRules.make(s, c, "p1", "elda", "bread", 2) and not PromiseRules.make(s, c, "p1", "elda", "bread", 2))
	_check("promise: the prompt says Elda is waiting", PromiseRules.prompt_text(s, c, "elda", "p1").contains("promised to bring you 2 x loaf of bread"))
	TradeRules.gift(s, c, "p1", "elda", "bread", 2)
	RumorSpread.tick(s, c)
	var trust := s.relation("elda", "p1", "trust")
	_check("promise: delivery keeps it, trust rises", s.promises[0]["status"] == "kept" and trust >= 10)
	_check("promise: the news tells of it", "\n".join(SituationRules.news_lines(s, c)).contains("kept a promise"))
	# gebrochen
	var b := WorldState.new()
	b.set_initial_relations(c.rules.get("relations", {}))
	var mira_trust := b.relation("mira", "p1", "trust")
	PromiseRules.make(b, c, "p1", "elda", "bread", 1)
	for i in 13:
		RumorSpread.tick(b, c)
	_check("promise: not delivered in time, it is broken", b.promises[0]["status"] == "broken")
	_check("promise: Elda trusts less and thinks less of the player", b.relation("elda", "p1", "trust") == -15 and b.relation("elda", "p1", "regard") == -10)
	var neighbour: String = "mira"
	_check("promise: neighbours hear of it (%s: %d)" % [neighbour, b.relation(neighbour, "p1", "trust")], b.relation(neighbour, "p1", "trust") == mira_trust - 5)
	_check("promise: Elda is disappointed in the prompt", PromiseRules.prompt_text(b, c, "elda", "p1").contains("never brought"))
	_check("promise: another player is not affected", b.relation("elda", "p2", "trust") == 0)
	# Verhör
	_check("interrogation: recognises the question", Interrogation.asks("Who told you that?") and Interrogation.asks("where did you hear this") and not Interrogation.asks("Hello there"))
	var w := WorldState.new()
	w.set_initial_relations(c.rules.get("relations", {}))
	var claim := WorldRules.claim_id(w, "bram", "cheats_customers", false, "p1")
	w.player_names["mira"] = {"p1": "Tom"}
	WorldRules.tell(w, c, "mira", "p1", claim, "p1")
	var direct := Interrogation.note(w, c, "mira", "p1", "Who told you that?")
	_check("interrogation: the asker told her", direct.contains("you (the person you are talking to) told you"))
	var asker2 := Interrogation.note(w, c, "mira", "p2", "who told you?")
	_check("interrogation: for a stranger the source is Tom", asker2.contains("Tom told you"))
	var elda_known := WorldState.new()
	elda_known.set_initial_relations(c.rules.get("relations", {}))
	var cl := WorldRules.claim_id(elda_known, "bram", "cheats_customers", false, "p1")
	elda_known.player_names["mira"] = {"p1": "Tom"}
	var seq := WorldRules.tell(elda_known, c, "mira", "p1", cl, "p1")
	WorldRules.tell(elda_known, c, "elda", "mira", cl, "p1", seq)
	var chain := Interrogation.note(elda_known, c, "elda", "p3", "How do you know?")
	_check("interrogation: Elda names Mira and the origin Tom", chain.contains("Mira told you") and chain.contains("Tom"))
	_check("interrogation: nothing heard, nothing to tell", Interrogation.note(WorldState.new(), c, "elda", "p1", "Who told you?").contains("no talk"))
	_check("interrogation: ordinary chat gives no note", Interrogation.note(w, c, "mira", "p1", "Nice weather").is_empty())
	var saved := WorldState.from_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	_check("save: promises survive", saved.promises.size() == 1 and saved.promises[0]["status"] == "broken")
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
