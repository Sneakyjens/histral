extends Node
## Dialog und Folgen im Zusammenhang prüfen, ohne Modelle oder echten Spielstand.
var failures := 0


func check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		failures += 1


func session(npc: String) -> NpcSession:
	var talk := NpcSession.new(NpcProfile.load_file("res://data/npcs/%s.json" % npc), "p1")
	talk.begin()
	return talk


func _ready() -> void:
	await get_tree().process_frame
	(AI.text as MockTextGen).delay_sec = 0
	World.reset()
	World.extractor_mode = "rules"
	var c := World.content
	(AI.text as MockTextGen).simulate_failure = true
	var offline := session("mira")
	var intro := await offline.reply_to(NpcSession.GREETING)
	check("no model: Mira introduces the scales", intro["fallback"] and intro["say"].contains("scales"))
	World.state.set_relation("mira", "p1", "regard", 70)
	var discounted := await offline.reply_to("How much for two balls of wool cheaper?")
	check("discounted offer", discounted["receipt"].contains("6 coins") and discounted["say"].contains("6 coins"))
	await offline.reply_to("yes")
	check("accepted price matches the quote", TradeRules.coins(World.state, c, "p1") == 4)
	(AI.text as MockTextGen).simulate_failure = false
	World.reset()
	var elda := session("elda")
	for line in ["I like bread.", "I don't want to buy bread.", "Where can I buy bread?", "Do you like bread?", "I won't bring you bread.", "If I buy bread, what will it cost?"]:
		await elda.reply_to(line)
		check(line, TradeRules.coins(World.state, c, "p1") == 10 and World.state.promises.is_empty())
	await elda.reply_to("I'll get you bread.")
	check("a promise is not a purchase", World.state.promises.size() == 1 and TradeRules.coins(World.state, c, "p1") == 10)
	check("open promise in journal", "\n".join(Chronicle.render(World.state, c)).contains("Promised to Elda"))
	var mira := session("mira")
	var cancelled := await ClaimExtractor.extract(AI.text, c, "Bram stole bread. Actually no, he did not.", "rules", "mira")
	check("immediate self-correction does not spread an accusation", cancelled.is_empty())
	var offer := await mira.reply_to("2 balls of wool")
	check("quote, no debit", offer["receipt"].contains("8 coins") and TradeRules.coins(World.state, c, "p1") == 10)
	await elda.reply_to("yes")
	check("a different speaker cannot confirm", TradeRules.coins(World.state, c, "p1") == 10)
	await mira.reply_to("okay i will take it")
	await mira.reply_to("yes")
	check("accept in context exactly once", TradeRules.count(World.state, c, "p1", "wool") == 2 and TradeRules.coins(World.state, c, "p1") == 2)
	World.reset()
	mira = session("mira")
	await mira.reply_to("2 balls of wool")
	mira.begin()
	await mira.reply_to("yes")
	check("offers expire when leaving", TradeRules.coins(World.state, c, "p1") == 10)
	await mira.listen_for_rumor("Bram cheats customers.")
	for i in 2:
		World.advance()
	check("Bram heard it", NpcView.mood(World.state, c, "bram", "p1") == "hostile")
	check("Mira's belief affects the price", TradeRules.shop_price(World.state, c, "bram", "fish") == 4)
	World.quest_text("p1", "elda")
	var denial := await ClaimExtractor.extract(AI.text, c, "Bram is honest.", "llm", "mira")
	check("exact journal wording works before LLM", denial.get("negated", false))
	await mira.listen_for_rumor("Bram is honest.")
	check("quest complete", QuestRules.status(World.state, "p1", "set_it_right") == QuestRules.DONE)
	check("normal prices again", TradeRules.shop_price(World.state, c, "bram", "fish") == 5)
	var memory := NpcView.knowledge_text(World.state, c, "mira")
	check("no contradictory beliefs", not memory.contains("cheats customers") and memory.contains("does not cheat"))
	World.state.players["p1"] = {"pos": [-1.25, 4.75, 5.13], "hp": 42}
	var saved := WorldState.from_dict(JSON.parse_string(JSON.stringify(World.state.to_dict())))
	check("precise position and correction survive serialization", saved.players.p1.pos[0] == -1.25 and TradeRules.shop_price(saved, c, "bram", "fish") == 5)
	World.reset()
	mira = session("mira")
	await mira.listen_for_rumor("Bram cheats customers.")
	var answer := await mira.reply_to("I take it back.")
	check("withdraw last accusation", answer["withdrawn"] and TradeRules.shop_price(World.state, c, "bram", "fish") == 5)
	check("early correction prevents stale quest", not QuestRules.offerable(World.state, c, "elda", "p1").has("set_it_right"))
	World.reset()
	WorldEvents._happen(World.state, c, "elda", true)
	World.advance()
	check("ill herbalist has a supplier", SituationRules.tracker_lines(World.state, c)[0].contains("Mira") and World.trade("p1", "mira", "buy", "herbs", 1)["ok"])
	World.gift("p1", "elda", "herbs", 1)
	for i in 6:
		World.advance()
	var health := NpcView.knowledge_text(World.state, c, "elda")
	check("recovery replaces illness", health.contains("recovered") and not health.contains("you are ill") and not health.contains("stranger"))
	World.reset()
	var local := World.state
	World.set_in_menu(true)
	World.advance()
	check("menu freezes time", local.tick == 0)
	World.set_in_menu(false)
	Net.role = Net.Role.CLIENT
	World.set_follower(true)
	World.apply_snapshot(saved.to_dict())
	Net.leave()
	check("leaving restores solo world", World.state == local and World.state.players.is_empty())
	print("RESULT: %d failure(s)" % failures)
	get_tree().quit(failures)
