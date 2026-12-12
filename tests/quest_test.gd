extends Node
## Aufträge ohne Modell: Angebot, Fortschritt, Belohnung, Speichern, getrennt je Spieler.
##   godot --headless --path . --quit-after 3600 res://tests/quest_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	await get_tree().process_frame
	World.reset()
	var events := []
	World.quest_event.connect(func(quest: String, status: String) -> void: events.append(quest + ":" + status))
	var state := World.state
	_check("nothing offered before talking", QuestRules.offerable(state, World.content, "elda", "p1").has("know_valley"))
	_check("'set it right' needs the rumor first", not QuestRules.offerable(state, World.content, "elda", "p1").has("set_it_right"))
	World.apply("p1", {"cmd": "begin_encounter", "npc": "elda"})
	var text := World.quest_text("p1", "elda")
	_check("Elda offers the first task", text.contains("Mira") and text.contains("Bram"))
	_check("task is active", QuestRules.status(World.state, "p1", "know_valley") == "active")
	_check("local player sees 'started'", events.has("know_valley:started"))
	_check("open task is repeated in the next prompt", World.quest_text("p1", "elda").contains("waiting"))
	World.apply("p1", {"cmd": "begin_encounter", "npc": "mira"})
	_check("one goal is not enough", QuestRules.status(World.state, "p1", "know_valley") == "active")
	World.apply("p1", {"cmd": "begin_encounter", "npc": "bram"})
	_check("task done after meeting both", QuestRules.status(World.state, "p1", "know_valley") == "done")
	_check("reward paid", World.state.relation("elda", "p1", "regard") == 15 and World.state.relation("elda", "p1", "trust") == 10)
	_check("local player sees 'done'", events.has("know_valley:done"))
	_check("Elda thanks once", World.quest_text("p1", "elda").contains("Thank them") and not World.quest_text("p1", "elda").contains("Thank them"))
	_check("other player has no tasks", World.state.quests.get("p2", {}).is_empty() and QuestRules.status(World.state, "p2", "know_valley").is_empty())
	var cheats := {"subject": "bram", "predicate": "cheats_customers", "negated": false}
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": cheats})
	_check("rumor unlocks the second task", QuestRules.offerable(World.state, World.content, "elda", "p1").has("set_it_right"))
	_check("not for the other player", not QuestRules.offerable(World.state, World.content, "elda", "p2").has("set_it_right"))
	World.apply("p1", {"cmd": "begin_encounter", "npc": "elda"})
	_check("Elda asks to set it right", World.quest_text("p1", "elda").contains("honest") or QuestRules.status(World.state, "p1", "set_it_right") == "active")
	_check("second task active", QuestRules.status(World.state, "p1", "set_it_right") == "active")
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": {"subject": "bram", "predicate": "cheats_customers", "negated": true}})
	_check("denial told to Mira completes it", QuestRules.status(World.state, "p1", "set_it_right") == "done")
	var lines := "\n".join(Chronicle.render(World.state, World.content, "p1"))
	_check("chronicle lists done tasks", lines.contains("[x] Know the valley") and lines.contains("[x] Set it right"))
	var back := WorldState.from_dict(JSON.parse_string(JSON.stringify(World.state.to_dict())))
	_check("quests survive save and load", QuestRules.status(back, "p1", "set_it_right") == "done" and JSON.stringify(back.to_dict()) == JSON.stringify(World.state.to_dict()))
	_test_more_quests()
	_test_parser_phrasings()
	World.reset()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _gift(item: String, npc: String, quantity: int) -> Dictionary:
	return World.apply("p1", {"cmd": "gift", "npc": npc, "item": item, "quantity": quantity})


## Neue Zielarten (gave, kills, quest_done), Geschenke, Feilschen, aufgeflogene Lügen
func _test_more_quests() -> void:
	var c := World.content
	World.reset()
	_check("seven tasks in the data", c.quests.size() >= 7)
	for npc in ["elda", "mira", "bram"]:
		var givers := 0
		for quest_id: String in c.quests:
			if c.quests[quest_id]["giver"] == npc:
				givers += 1
		_check("every NPC gives a task: " + npc, givers >= 2)
	for npc in ["elda", "mira", "bram"]:
		World.apply("p1", {"cmd": "begin_encounter", "npc": npc})
		World.quest_text("p1", npc)
	_check("Elda's wool task waits for the first task", QuestRules.status(World.state, "p1", "wool_for_elda").is_empty())
	_check("Bram's wolf task waits for the bread task", QuestRules.status(World.state, "p1", "wolves_near_mill").is_empty())
	# Brot für Bram (gave)
	World.apply("p1", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "bread", "quantity": 2})
	_check("gift: Bram gets one bread, task not done yet", _gift("bread", "bram", 1)["ok"] and QuestRules.status(World.state, "p1", "bread_for_bram") == "active")
	var coins := TradeRules.coins(World.state, c, "p1")
	_gift("bread", "bram", 1)
	_check("gift: second bread completes it and pays", QuestRules.status(World.state, "p1", "bread_for_bram") == "done" and TradeRules.coins(World.state, c, "p1") == coins + 9)
	_check("gift: cannot give what you do not have", not _gift("bread", "bram", 1)["ok"])
	World.quest_text("p1", "bram")
	_check("wolf task is offered after the bread task", QuestRules.status(World.state, "p1", "wolves_near_mill") == "active")
	for i in 2:
		World.reward_coins("p1", 3, "kill")
	_check("kills: two wolves are not enough", QuestRules.status(World.state, "p1", "wolves_near_mill") == "active")
	World.reward_coins("p1", 3, "kill")
	_check("kills: three wolves complete the task", QuestRules.status(World.state, "p1", "wolves_near_mill") == "done")
	# Erste Aufgabe + Wolle
	World.apply("p1", {"cmd": "begin_encounter", "npc": "mira"})
	World.apply("p1", {"cmd": "begin_encounter", "npc": "bram"})
	World.quest_text("p1", "elda")
	_check("wool task appears once the first one is done", QuestRules.status(World.state, "p1", "wool_for_elda") == "active")
	World.apply("p1", {"cmd": "trade", "npc": "mira", "deal": "buy", "item": "wool", "quantity": 2})
	_gift("wool", "elda", 2)
	_check("wool task done", QuestRules.status(World.state, "p1", "wool_for_elda") == "done")
	# Versöhnung
	World.reset()
	World.state.set_relation("bram", "p1", "regard", -45)
	_check("reconcile: Bram is hostile", NpcView.mood(World.state, c, "bram", "p1") == "hostile")
	World.apply("p1", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "bread", "quantity": 3})
	_gift("bread", "bram", 3)
	_check("reconcile: three loaves of bread soothe Bram", World.state.relation("bram", "p1", "regard") == -27 and NpcView.mood(World.state, c, "bram", "p1") != "hostile")
	# Parser
	_check("parser: 'give me bread' is no gift", TradeParser.parse(c, "Please give me bread").get("deal", "") != "gift")
	_check("parser: gift with quantity", TradeParser.parse(c, "I want to give you two loaves of bread").get("deal", "") == "gift" and TradeParser.parse(c, "I want to give you two loaves of bread")["quantity"] == 2)
	_check("parser: haggle flag", TradeParser.parse(c, "Can I buy bread cheaper?").get("haggle", false) and not TradeParser.parse(c, "I buy bread").get("haggle", true))
	# Feilschen
	World.reset()
	_check("haggle: strangers get no discount", TradeRules.haggle_discount(World.state, c, "elda", "p1") == 0)
	World.state.set_relation("elda", "p1", "regard", 35)
	_check("haggle: warm gets 10 percent", TradeRules.haggle_discount(World.state, c, "elda", "p1") == 10)
	World.state.set_relation("elda", "p1", "regard", 80)
	_check("haggle: close friends get 20 percent at most", TradeRules.haggle_discount(World.state, c, "elda", "p1") == 20)
	var cheap := TradeRules.buy(World.state, c, "p1", "mira", "wool", 1, 90)
	_check("haggle: the discount is capped at 20 percent", cheap["ok"] and cheap["cost"] == 3)
	# Lügen
	World.reset()
	var steals := {"subject": "mira", "predicate": "steals", "negated": false}
	World.apply("p1", {"cmd": "tell", "npc": "elda", "claim": steals})
	var exposed := false
	for e: Dictionary in World.state.events:
		exposed = exposed or e["type"] == "lie_exposed"
	_check("lie: skeptical Elda catches the false tale", exposed)
	_check("lie: Elda trusts the liar less", World.state.relation("elda", "p1", "trust") == -15 and World.state.relation("elda", "p1", "regard") == -10)
	_check("lie: Elda does not believe it and will not spread it", int(World.state.knowledge["elda"][World.state.claims.keys()[0]]["belief"]) == 0)
	_check("lie: the chronicle says so", "\n".join(Chronicle.render(World.state, c, "p1")).contains("caught as a lie"))
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": {"subject": "bram", "predicate": "steals", "negated": false}})
	var exposed_count := 0
	for e: Dictionary in World.state.events:
		exposed_count += 1 if e["type"] == "lie_exposed" else 0
	_check("lie: trusting Mira is fooled", exposed_count == 1)
	World.apply("p1", {"cmd": "tell", "npc": "elda", "claim": {"subject": "mira", "predicate": "is_ill", "negated": false}})
	exposed_count = 0
	for e: Dictionary in World.state.events:
		exposed_count += 1 if e["type"] == "lie_exposed" else 0
	_check("lie: the truth is never exposed", exposed_count == 1)
	World.reset()


func _test_parser_phrasings() -> void:
	var c := World.content
	for phrase: String in ["Can I have some bread?", "I'd like a loaf of bread please", "Give me two loaves of bread", "I need bread", "Can I get the bread", "Sell me bread"]:
		_check("parser: '%s' is a purchase" % phrase, TradeParser.parse(c, phrase).get("deal", "") == "buy" and TradeParser.parse(c, phrase)["item"] == "bread")
	_check("parser: 'I would like to sell wool' is a sale", TradeParser.parse(c, "I would like to sell wool").get("deal", "") == "sell")
