extends Node
## Was heute gilt, gilt für alle: gleiche Auskunft für jeden Spieler, und sie stimmt mit der Welt überein.
## godot --headless --path . --quit-after 600 res://tests/daybook_test.tscn

var _failures := 0


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _state(seed_ := 5) -> WorldState:
	var s := WorldState.new()
	s.seed = seed_
	return s


func _ready() -> void:
	await get_tree().process_frame
	var c := WorldContent.load_default()
	var s := _state()
	# Vorrat vom ersten Morgen
	_check("the first morning's bread was baked today", Daybook.text(s, c, "elda").contains("You baked bread today") and Daybook.text(s, c, "elda").contains("still on your shelf"))
	Economy.take(s, c, "elda", "bread", Economy.stock(s, c, "elda", "bread"))
	s.stocks["elda"]["grain"] = 0
	_check("nothing left and no grain: she says why", Daybook.text(s, c, "elda").contains("because you have no grain"))
	s.stocks["elda"]["grain"] = 1
	s.tick = 2
	Economy.tick(s, c)
	_check("a fresh loaf counts as baked today", Economy.stock(s, c, "elda", "bread") == 1 and Daybook.text(s, c, "elda").contains("You baked bread today"))
	Economy.take(s, c, "elda", "bread", 1)
	_check("sold out, but baked all the same", Daybook.text(s, c, "elda").contains("You baked bread today") and Daybook.text(s, c, "elda").contains("sold or eaten"))
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check("the same after loading", Daybook.text(copy, c, "elda") == Daybook.text(s, c, "elda"))
	s.tick = 21
	_check("still today shortly before midnight", Daybook.day(c, s.tick) == 0 and Daybook.text(s, c, "elda").contains("You baked bread today"))
	s.tick = 23
	_check("after midnight it is a new day", Daybook.day(c, s.tick) == 1 and not Daybook.text(s, c, "elda").contains("You baked bread today"))
	s.facts["bram:is_ill"] = true
	s.stocks["bram"] = {"fish": 0}
	_check("the ill miller neither fishes nor mills", Daybook.text(s, c, "bram").contains("You are ill") and not Daybook.text(s, c, "bram").contains("wheel turns"))
	# Himmel: über den Tag gleich, nie Regen, und jede Uhrzeit hat ihr Wort
	for npc: String in c.npcs:
		_check("%s knows the clear sky" % npc, Daybook.text(s, c, npc).contains("No clouds and no sign of rain"))
	var winds := {}
	for tick in range(23, 58):
		s.tick = tick
		winds[Daybook.text(s, c, "tess").get_slice("rain. ", 1)] = true
	_check("one wind per day (%d)" % winds.size(), winds.size() == 1)
	s.tick = 0
	_check("the clock agrees with the game", is_equal_approx(Daybook.hour(c, 0), 9.0) and Daybook.text(s, c, "tess").begins_with("It is morning"))
	# Tess: der Weg ins Dorf
	_check("Tess has not left yet", Daybook.text(s, c, "tess").contains("not been down to the village yet"))
	s.tick = 2
	Road.leave(s, c)
	_check("Tess on her way", Daybook.text(s, c, "tess").contains("not there yet"))
	Road.arrive(s, c)
	_check("Tess in the village", Daybook.text(s, c, "tess").contains("are here now"))
	s.facts[Road.TRIP]["phase"] = Road.BACK
	_check("Tess on her way home", Daybook.text(s, c, "tess").contains("on your way home"))
	Road.arrive(s, c)
	_check("Tess back home", Daybook.text(s, c, "tess").contains("back home"))
	s.tick = 30
	_check("a new day, a new trip", Daybook.text(s, c, "tess").contains("not been down"))
	# Jeder Satz der Daten gehört zu einer Ware, die es im Laden gibt
	for npc: String in Daybook.data()["work"]:
		for lines: Dictionary in Daybook.data()["work"][npc]:
			_check("%s really makes %s" % [npc, lines["item"]], int(c.items["shops"][npc]["stock"][lines["item"]].get("every", 0)) > 0 and (lines.has("lacking") or not c.items["shops"][npc]["stock"][lines["item"]].has("needs")))
	# Meinung über Nachbarn: fest, aber geglaubtes Gerede geht vor
	_check("asked about Bram, Elda has one view", Daybook.text(s, c, "elda", "What do you think about Bram?").contains("honest, but proud"))
	_check("not asked, she keeps it to herself", not Daybook.text(s, c, "elda", "Hello.").contains("proud"))
	# Vier Spieler fragen zugleich, mit verschiedener Vorgeschichte
	World.reset()
	World._clock.paused = true
	var profile := NpcProfile.load_file("res://data/npcs/elda.json")
	var heard := {}
	for i in 4:
		var id := "p%d" % (i + 1)
		World.state.set_relation("elda", id, "regard", i * 20 - 20)
		var session := NpcSession.new(profile, id)
		session.begin()
		await session.reply_to("Have you baked bread this morning?")
		heard[session.brain.today] = true
		_check("player %d: the facts reach the prompt" % (i + 1), session.brain.build_request("x").system_prompt.contains("WHAT IS TRUE TODAY\nIt is ") and not session.brain.build_request("x").system_prompt.contains("{today}"))
	_check("four players get the same facts", heard.size() == 1)
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
