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
		var valid: bool = reply.ok and reason.length() in range(1,111) and (action == "wait" or action in choices)
		print("PASS " if valid else "FAIL ",id," ",action," ",reply.latency_ms," ms ",reply.model_id," ",reason," ",reply.error_message)
		if not valid:
			failures += 1
	get_tree().quit(1 if failures else 0)
