extends Node
## Live-Probe, braucht Ollama: Was macht Elda nach dem Gespräch, je nach Brot im Regal?
## Aufruf: godot_console --headless --path . --quit-after 60000 res://tests/well_outcome_live_test.tscn
const Oven := preload("res://scripts/world/bakery.gd")
const Plans := preload("res://scripts/world/resident_plans.gd")


func _ready() -> void:
	await get_tree().process_frame
	World.set_in_menu(true)
	AI.set_adapter("ollama")
	AI.text.timeout_sec = 120.0
	await AI.text.warm_up()
	var c := World.content
	var times := []
	var valid := 0
	var went := {}
	# Regal und Kasse. Die letzten beiden Lagen unterscheiden sich nur in der Kasse.
	for case in [[0,30],[2,8],[4,30],[6,30],[6,4]]:
		var bread: int = case[0]
		went[case] = 0
		for number in range(1,9):
			var s := WorldState.new()
			s.seed = number
			s.tick = 6+number
			s.set_initial_relations(c.rules.get("relations",{}))
			Economy.stock(s,c,"elda","bread")
			Economy.stock(s,c,"bram","grain")
			s.stocks.elda.merge({"bread":bread,"grain":0,"wood":1},true)
			s.stocks.bram.grain = 5
			Economy.purse(s,c,"elda")
			s.purses.elda = case[1]
			var topic := Plans.well_topic(s,c)
			var talk := s.add_event("well_talk","elda","mira","",topic.cause,{"exchange":topic.lines})
			s.facts["well:conversation"] = talk
			var reply: TextGenResult = await AI.text.generate(Oven.talk_request(s,c,talk,Oven.talk_options(s,c,talk)))
			times.append(reply.latency_ms)
			var action := str(reply.data.get("action","")) if reply.ok else ""
			valid += int(action in ["nothing","ask_for_grain"])
			went[case] += int(Oven.decide_after_talk(s,c,talk,action))
	times.sort()
	print("valid %d/40, went to the mill by [loaves, coins] %s of 8, median %d ms, max %d ms"%[valid,went,times[20],times.back()])
	# Die Antwort muss innerhalb der 8,5 Sekunden Gespräch da sein.
	var failures := int(valid<40)+int(times.back()>8000)
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
