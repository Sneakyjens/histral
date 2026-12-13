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
	main.get_node("Player").position = Vector3(1,0,3)
	simulate(9.0)
	var guide: Guide = main.get_node("HUD").get_children().filter(func(node): return node is Guide)[0]
	check("overhear giver",guide._heard.text.contains("last winter"))
	if not guide._exchange.is_empty():
		guide._listen(4.1)
	check("overhear reply",guide._heard.text.contains("Elda"))
	main.get_node("Player").position = Vector3(0,0,12)
	if not guide._exchange.is_empty():
		guide._listen(0.1)
	check("leave earshot",guide._heard.text.is_empty())
	var received := Economy.stock(World.state,World.content,"elda","grain")
	check("arrival debits real stock",received>0 and start-received == Economy.stock(World.state,World.content,"bram","grain"))
	check("chronicle contains the delivery"," ".join(Chronicle.render(World.state,World.content)).contains("Bram brought"))
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(World.state.to_dict())))
	check("recipient remembers the story",Plans.context(copy,"elda").contains("last winter") and not Plans.context(copy,"mira").contains("last winter"))
	copy.situations.clear()
	check("visitor remembers after crisis",Plans.context(copy,"elda").contains("last winter"))
	copy = WorldState.from_dict(JSON.parse_string(JSON.stringify(World.state.to_dict())))
	check("no repeat after reload",not Plans.deliver(copy,World.content,Plans.BREAD))
	simulate(21.0)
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
	main.get_node("Mira").global_position = Terrain3D.WELL + Vector3.RIGHT
	World.apply("p1",{"cmd":"draw_water"})
	check("well witness remembers","draw water" in NpcView.attitude_text(World.state,World.content,"mira","p1"))
	check("witness memory is personal","draw water" not in NpcView.attitude_text(World.state,World.content,"bram","p1") and "draw water" not in NpcView.attitude_text(World.state,World.content,"mira","p2"))
	check("blink and speech shapes",main.get_node("Mira")._figure._face.get_blend_shape_count()==2)
	check("absolute shape targets",bram._figure._face.mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED)
	main.queue_free()
	await get_tree().create_timer(0.3).timeout
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
