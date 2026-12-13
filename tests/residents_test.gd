extends Node

const Plans := preload("res://scripts/world/resident_plans.gd")
var failures := 0
var director
var main


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1


func simulate(seconds: float) -> void:
	for i in roundi(seconds*60):
		director._physics_process(1.0/60)


func shortage() -> void:
	World.reset()
	World.state.seed = 3
	WorldEvents.opening(World.state,World.content)
	World.advance()
	simulate(0.1)


func _ready() -> void:
	main = preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	director = get_tree().get_first_node_in_group("resident_director")
	director.set_physics_process(false)
	var well = get_tree().get_first_node_in_group("village_well")
	var bram = main.get_node("Bram")
	shortage()
	check("notice follows the shortage",well.notice.visible)
	var shelf = get_tree().get_nodes_in_group("village_rooms").filter(func(room): return room.shop == "Herbs")[0]
	check("one loaf left on the shelf",shelf.loaves[0].visible and not shelf.loaves[1].visible)
	check("invented action cannot change stock",Plans.choose(World.state,World.content,Plans.BREAD,"mint_coins") in ["one_sack","two_sacks"])
	director._pending = Plans.BREAD
	director._decide(World.state,Plans.BREAD,"one_sack","I still owe her for last winter.")
	check("private motive before visit",Plans.context(World.state,"bram").contains("last winter") and not Plans.context(World.state,"elda").contains("last winter"))
	check("no action before the grace period",director._actor == "")
	World.advance()
	var start := Economy.stock(World.state,World.content,"bram","grain")
	simulate(2.0)
	check("Bram leaves his shop and walks",bram.errand == "Delivering grain" and bram.global_position.distance_to(director.homes.bram) > 2.0)
	check("no transfer before arrival",Economy.stock(World.state,World.content,"elda","grain")==0)
	simulate(9.0)
	var received := Economy.stock(World.state,World.content,"elda","grain")
	check("arrival debits real stock",received>0 and start-received == Economy.stock(World.state,World.content,"bram","grain"))
	check("chronicle contains the delivery"," ".join(Chronicle.render(World.state,World.content)).contains("Bram brought"))
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(World.state.to_dict())))
	check("recipient remembers the story",Plans.context(copy,"elda").contains("last winter") and not Plans.context(copy,"mira").contains("last winter"))
	check("no repeat after reload",not Plans.deliver(copy,World.content,Plans.BREAD))
	simulate(16.0)
	check("returns home",bram.global_position.is_equal_approx(director.homes.bram))
	World.advance()
	World.advance()
	check("shelf refills after production",shelf.loaves[1].visible)
	shortage()
	World.advance()
	simulate(1.2)
	Economy.put(World.state,World.content,"elda","grain",2)
	simulate(10.0)
	check("player help cancels delivery",Economy.stock(World.state,World.content,"elda","grain")==2 and bram.errand.is_empty())
	World.reset()
	WorldEvents._happen(World.state,World.content,"elda",true)
	SituationRules.tick(World.state,World.content)
	World.advance()
	var before := Economy.stock(World.state,World.content,"mira","herbs")
	simulate(9.0)
	check("Mira treats Elda",World.state.facts["elda:since"] == -TradeRules.HERB_TICKS and Economy.stock(World.state,World.content,"mira","herbs")==before-1)
	World.reset()
	World.state.tick = 6
	simulate(1.0)
	check("Mira fetches water at midday",main.get_node("Mira").errand == "Fetching water")
	check("blink and speech shapes",main.get_node("Mira")._figure._face.get_blend_shape_count()==2)
	main.queue_free()
	await get_tree().create_timer(0.3).timeout
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
