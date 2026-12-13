extends Node

const Plans := preload("res://scripts/world/resident_plans.gd")


func _ready() -> void:
	await get_tree().process_frame
	World.set_in_menu(true)
	AI.set_adapter("ollama")
	AI.text.timeout_sec = 120.0
	var s := World.state
	s.seed = 3
	WorldEvents.opening(s,World.content)
	WorldEvents._happen(s,World.content,"mira",true)
	SituationRules.tick(s,World.content)
	var failures := 0
	for id in [Plans.BREAD,Plans.ILL]:
		var choices := Plans.options(s,World.content,id)
		print(id," ",choices)
		var reply := await AI.text.generate(Plans.request(s,World.content,id,choices))
		var action := str(reply.data.get("action",""))
		var reason := str(reply.data.get("reason",""))
		var response := str(reply.data.get("reply",""))
		var valid: bool = reply.ok and response.length() in range(1,97) and reason.length() in range(1,111) and (action == "wait" or action in choices)
		print("PASS " if valid else "FAIL ",id," ",action," ",reply.latency_ms," ms ",reply.model_id," ",reason," / ",response," ",reply.error_message)
		if not valid:
			failures += 1
	var land := Terrain3D.Land
	var terrain := await AI.text.generate(land.request(s,land.SITES.keys()))
	print("Terrain ",terrain.data," ",terrain.latency_ms," ms")
	if not terrain.ok or not land.valid(terrain.data):
		failures += 1
	elif land.apply(s,terrain.data):
		var pacts := preload("res://scripts/world/village_pacts.gd")
		var cause := s.events.size()-1
		var generated := await AI.text.generate(pacts.request(s,World.content,cause))
		print("Pact ",generated.data," ",generated.latency_ms," ms")
		if not generated.ok or not pacts.adopt(s,World.content,generated.data,cause):
			failures += 1
		else:
			for step in int(World.content.rules.day_ticks):
				RumorSpread.tick(s,World.content)
			print("Uses after a day ",s.pact.uses)
	var oven := preload("res://scripts/world/bakery.gd")
	for bread in [1,6]:
		var kitchen := WorldState.new()
		Economy.stock(kitchen,World.content,"elda","bread")
		kitchen.stocks.elda.merge({"wood":1,"bread":bread,"grain":0 if bread==1 else 1},true)
		var options := oven.choices(kitchen,World.content)
		var reply := await AI.text.generate(oven.request(kitchen,World.content,options))
		var choice := str(reply.data.get("action",""))
		var valid: bool = reply.ok and oven.decide(kitchen,World.content,choice)
		print("PASS " if valid else "FAIL ","bakery ",bread," loaves -> ",choice," ",reply.latency_ms," ms")
		if not valid:
			failures += 1
	get_tree().quit(1 if failures else 0)
