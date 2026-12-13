extends Node
## Live-Probe, braucht Ollama: Wortlaut am Brunnen über mehrere Seeds und Anlässe.
## Aufruf: godot_console --headless --path . --quit-after 60000 res://tests/well_live_test.tscn
const Plans := preload("res://scripts/world/resident_plans.gd")


func _ready() -> void:
	await get_tree().process_frame
	World.set_in_menu(true)
	AI.set_adapter("ollama")
	AI.text.timeout_sec = 120.0
	await AI.text.warm_up()
	var c := World.content
	var times := []
	var accepted := 0
	var total := 0
	var first := 0
	var distinct := {}
	for kind in ["loaf","grain","low","small","stuck"]:
		for number in range(1,9):
			var s := WorldState.new()
			s.seed = number
			s.tick = 6
			s.set_initial_relations(c.rules.get("relations",{}))
			Economy.stock(s,c,"elda","bread")
			s.stocks.elda.merge({"bread":1 if kind=="low" else 5,"grain":4},true)
			if kind=="stuck":
				s.stocks.elda.merge({"grain":0,"wood":1},true)
			if kind=="loaf":
				TradeRules.wallet(s,c,"p1").items.merge({"grain":1,"wood":1},true)
				World.Firewood.batch(s,c,"p1")
			elif kind=="grain":
				s.add_event("bakery","elda","oven","",-1,{"action":"gift_bake"})
			if number>4:
				# Gestriges Gespräch als gemeinsame Erinnerung
				s.facts["well:conversation"] = 0
				s.events.push_front({"type":"well_talk","actor":"elda","target":"mira","claim":"","cause":-1,"tick":6,"seq":0,"data":{"exchange":["Mind that loose handle.","I know. It pinched me yesterday."]}})
				s.tick += int(c.rules.day_ticks)
				for event in s.events.slice(1):
					event.tick = s.tick
			var topic := Plans.well_topic(s,c)
			total += 1
			var reply: TextGenResult
			var words: Array[String] = []
			# Wie im Director: ein zweiter Versuch, wenn der Wortlaut unbrauchbar ist.
			for attempt in 2:
				reply = await AI.text.generate(Plans.well_request(s,c,topic,attempt))
				times.append(reply.latency_ms)
				if reply.ok:
					words = Plans.well_words(s,c,topic,reply.data)
				if not words.is_empty():
					first += 1 if attempt==0 else 0
					break
				print("     dropped: ",reply.data.get("elda",reply.error_message)," / ",reply.data.get("mira",""))
			if not words.is_empty():
				accepted += 1
				distinct[words[0]] = true
			print("OK   " if not words.is_empty() else "DROP ",kind," ",number," ",reply.latency_ms," ms | ",reply.data.get("elda",reply.error_message)," / ",reply.data.get("mira",""))
	times.sort()
	print("accepted %d/%d (first try %d), distinct openings %d, median %d ms, max %d ms"%[accepted,total,first,distinct.size(),times[times.size()/2],times.back()])
	var failures := await in_the_village()
	# Toter Server: Fehler statt Absturz, das Spiel nimmt dann die Regelfassung.
	AI.text.base_url = "http://127.0.0.1:9"
	var dead := await AI.text.generate(Plans.well_request(World.state,c,Plans.well_topic(World.state,c)))
	failures += (0 if accepted>=total*0.8 else 1)+(1 if dead.ok else 0)
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)


## Dasselbe im Dorf: rechtzeitige Antwort, verspätete Antwort und Weltwechsel mit echtem Modell.
func in_the_village() -> int:
	World.set_in_menu(false)
	World._clock.paused = true
	var main := preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	main.get_node("Player").global_position = Vector3(0,0,12)
	await get_tree().physics_frame
	var director = get_tree().get_first_node_in_group("resident_director")
	director.set_physics_process(false)
	var failures := 0
	for case in ["in time","too late","other world"]:
		World.reset()
		var s := World.state
		s.tick = 6
		while Dice.below(3,s.seed,0,905,13)==0:
			s.seed += 1
		Economy.stock(s,World.content,"elda","grain")
		s.stocks.elda.grain = 4
		TradeRules.wallet(s,World.content,"p1").items.merge({"grain":1,"wood":1},true)
		World.Firewood.batch(s,World.content,"p1")
		var fallback: Array = Plans.well_topic(s,World.content).lines
		# Schritte ohne Bildwechsel: das Modell kann erst antworten, wenn wir echte Zeit geben.
		for i in 120:
			director._physics_process(1.0/60)
		if case=="other world":
			World.reset()
			director._physics_process(1.0/60)
		if case!="too late":
			await get_tree().create_timer(4).timeout
		for i in 600:
			director._physics_process(1.0/60)
		await get_tree().create_timer(4).timeout
		var said := s.events.filter(func(e): return e.type=="well_talk")
		var ok: bool = said.size()==1 and said[0].data.exchange!=fallback and s.events[said[0].cause].type=="gift"
		if case=="too late":
			ok = said.size()==1 and said[0].data.exchange==fallback
		elif case=="other world":
			ok = said.is_empty() and World.state.events.all(func(e): return e.type!="well_talk" or "loaf" not in e.data.exchange[0])
		print("PASS " if ok else "FAIL ","village, answer ",case," ",said[0].data.exchange if not said.is_empty() else [])
		failures += 0 if ok else 1
	main.queue_free()
	await get_tree().create_timer(0.3).timeout
	return failures
