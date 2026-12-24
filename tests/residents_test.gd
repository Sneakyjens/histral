extends Node

const Plans := preload("res://scripts/world/resident_plans.gd")
const Pacts := preload("res://scripts/world/village_pacts.gd")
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


func herb_run() -> WorldState:
	World.reset()
	var s := World.state
	WorldEvents._happen(s,World.content,"elda",true)
	SituationRules.tick(s,World.content)
	World.advance()
	Economy.stock(s,World.content,"mira","herbs")
	Economy.stock(s,World.content,"elda","herbs")
	s.stocks.mira.herbs = 2
	s.stocks.elda.herbs = 4
	s.situations[Plans.ILL].plan = "bring_herbs"
	simulate(1.0)
	check("Mira leaves with a spare bundle available",main.get_node("Mira").errand=="Bringing herbs" and s.stocks.mira.herbs==2)
	return s


func test_herbs() -> void:
	var c := World.content
	var s := herb_run()
	var rule := {"watch":"mira.herbs","when":"above","threshold":1,"give":"mira.herbs.elda","reserve":1}
	check("herb pact",World.adopt_pact(rule,s.events.size()-1))
	s.tick += 1
	simulate(2.0)
	check("active aid in tracker","Mira is bringing herbs" in " ".join(SituationRules.tracker_lines(s,c)))
	check("route has a checkpoint",s.facts["village:aid_run"].step>0 and director.journey().path.size()>0)
	var saved := JSON.stringify(s.to_dict())
	Pacts.tick(s,c)
	World.state = WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	s = World.state
	simulate(0.1)
	check("reload during interruption",director.journey().get("title","")=="Returning · Herbs shared" and not s.situations.illness_in_valley.has("departed"))
	var event_count := s.events.size()
	World.state = WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	s = World.state
	simulate(10.0)
	check("return clears once",director.journey().is_empty() and not s.facts.has("village:aid_run") and s.events.size()==event_count)
	check("pact first preserves reserve",s.pact.uses==1 and s.stocks.mira.herbs==1 and s.stocks.elda.herbs==5 and s.facts["elda:since"]==0)
	check("return linked to pact",s.events.back().type=="aid_return" and s.events[s.events.back().cause].type=="pact_delivery")
	check("Mira remembers interrupted visit","reserve" in Plans.context(s,"mira") and "reserve" not in Plans.context(s,"bram"))
	World.state = WorldState.from_dict(JSON.parse_string(saved))
	s = World.state
	simulate(10.0)
	Pacts.tick(s,c)
	check("treatment first leaves no spare for pact",s.pact.uses==0 and s.stocks.mira.herbs==1 and s.stocks.elda.herbs==4 and s.facts["elda:since"]==-TradeRules.HERB_TICKS)
	World.state = WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	s = World.state
	simulate(14.0)
	check("no second treatment after arrival reload",s.stocks.mira.herbs==1 and s.facts["elda:since"]==-TradeRules.HERB_TICKS and not s.facts.has("village:aid_run"))
	s = herb_run()
	check("traveller buys the spare bundle",World.trade("p1","mira","buy","herbs",1).ok)
	simulate(3.0)
	check("sale interrupts aid",s.events.back().type=="aid_return" and s.events[s.events.back().cause].type=="trade" and s.facts["elda:since"]==0)
	var pages = main.get_node("Chronicle")._travel
	pages._select("herbs")
	check("inventory points to patient",pages.find_place.text=="Find Elda on map")
	pages._find()
	check("map follows patient",pages.atlas.pin_name=="Elda")
	main.get_node("Chronicle")._switch(0)
	s = herb_run()
	s.stocks.elda.herbs = Economy.stock_max(c,"elda","herbs")
	TradeRules.wallet(s,c,"p1").items.herbs = 2
	check("no silent overflow",not World.gift("p1","elda","herbs",2).ok and TradeRules.count(s,c,"p1","herbs")==2 and s.facts["elda:since"]==0)
	check("treat even with full shelves",World.gift("p1","elda","herbs",1).get("treated",false))
	simulate(9.0)
	check("player aid cancels Mira",s.stocks.mira.herbs==2 and s.facts["elda:since"]==-TradeRules.HERB_TICKS and s.events.back().type=="aid_return" and s.events[s.events.back().cause].type=="gift")
	check("interruption in journal","already brought herbs" in " ".join(Chronicle.render(s,c)))
	check("patient remembers treatment","already used the herbs" in SituationRules.prompt_text(s,c,"elda"))
	s = herb_run()
	TradeRules.wallet(s,c,"p1").items.herbs = 2
	check("only the second bundle enters storage",World.gift("p1","elda","herbs",2).ok and s.stocks.elda.herbs==5 and TradeRules.count(s,c,"p1","herbs")==0)


func test_parallel() -> void:
	World.reset()
	main.get_node("Player").global_position = Vector3(0,0,6)
	var c := World.content
	var s := World.state
	Economy.stock(s,c,"elda","bread")
	Economy.stock(s,c,"bram","grain")
	s.stocks.elda.grain = 0
	s.stocks.elda.bread = 1
	s.stocks.elda.herbs = 3
	s.stocks.bram.grain = 5
	WorldEvents._happen(s,c,"mira",true)
	SituationRules.tick(s,c)
	s.situations[Plans.ILL].plan = "bring_herbs"
	s.situations[Plans.BREAD].plan = "one_sack"
	s.tick += 1
	simulate(2.5)
	check("both neighbours travel",director.journeys().size()==2 and director._runs.has("elda") and director._runs.has("bram"))
	var pages = main.get_node("Chronicle")._travel
	main.get_node("Chronicle")._switch(KEY_M)
	pages.atlas.refresh_journey()
	check("two map buttons",pages.atlas.journey_buttons[1].visible and not pages.atlas.journey_buttons[2].visible)
	for i in 2:
		var button = pages.atlas.journey_buttons[i]
		button.pressed.emit()
		check("follow individual route "+str(i),pages.atlas.pin_name==c.npc_name(button.get_meta("traveller")))
	main.get_node("Chronicle")._switch(0)
	var box = main.get_node("DialogueBox")
	box.open_thinking("Elda")
	box.focus_3d = main.get_node("Elda")
	var at: Vector3 = box.focus_3d.global_position
	simulate(1.0)
	check("only Elda pauses",box.focus_3d.global_position==at and main.get_node("Bram").global_position.distance_to(director.homes.bram)>4)
	box.close()
	World.state = WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	s = World.state
	simulate(0.1)
	check("both routes restored",director.journeys().size()==2)
	simulate(9.0)
	check("no handoff at an empty house",s.stocks.elda.herbs==2 and s.stocks.elda.grain==0 and s.stocks.bram.grain==5 and director._runs.bram.waiting=="Waiting for Elda")
	check("Bram knows he is waiting","waiting for elda" in Plans.context(s,"bram") and "waiting for elda" not in Plans.context(s,"mira"))
	var waiting := JSON.stringify(s.to_dict())
	var nearest := 100.0
	for i in 2400:
		director._physics_process(1.0/60)
		nearest = minf(nearest,main.get_node("Bram").global_position.distance_to(main.get_node("Elda").global_position))
	check("give way at doorway",nearest>=0.65)
	check("both finish once",director.journeys().is_empty() and s.stocks.elda.grain==1 and s.stocks.bram.grain==4 and s.stocks.elda.herbs==2 and s.facts["mira:since"]==-TradeRules.HERB_TICKS)
	check("both checkpoints cleared",not s.facts.has("village:aid_run") and not s.facts.has("village:aid_run:"+Plans.BREAD))
	World.state = WorldState.from_dict(JSON.parse_string(waiting))
	s = World.state
	TradeRules.wallet(s,c,"p1").items.grain = 1
	World.gift("p1","elda","grain",1)
	simulate(35)
	check("donation cancels only the waiting delivery",s.stocks.elda.grain==1 and s.stocks.bram.grain==5 and s.stocks.elda.herbs==2 and director.journeys().is_empty())
	check("waiting memory clears","waiting for elda" not in Plans.context(s,"bram"))
	World.reset()
	simulate(0.1)
	var a = main.get_node("Bram")
	var b = main.get_node("Mira")
	a.global_position = Vector3(3,0,-1.32)
	b.global_position = Vector3(-3,0,-1.32)
	director._start("bram",[b.global_position],"Crossing","")
	director._start("mira",[a.global_position],"Crossing","")
	nearest = 100
	for i in 360:
		director._physics_process(1.0/60)
		nearest = minf(nearest,a.global_position.distance_to(b.global_position))
	check("pass head on without overlap",nearest>=0.65 and a.global_position.x< -2.95 and b.global_position.x>2.95)
	for grain in [0,4]:
		World.reset()
		s = World.state
		s.tick = 6
		while Dice.below(3,s.seed,0,905,13)==0:
			s.seed += 1
		Economy.stock(s,c,"elda","grain")
		s.stocks.elda.grain = grain
		var gift_id := s.add_event("gift","p1","elda","",-1,{"source":"oven","item":"bread","quantity":1})
		simulate(0.5)
		var second := "bram" if grain==0 else "elda"
		check("midday with "+second,director._runs.has("mira") and director._runs.has(second))
		simulate(10.0)
		if grain==4:
			check("both stop to talk",director.journeys().size()==2 and director._runs.elda.title=="Talking to Mira")
			check("well talk remembers shared bread",s.events.back().type=="well_talk" and s.events.back().cause==gift_id and "shared oven" in Plans.context(s,"mira"))
			check("private exchange once",not World.well_meeting() and "shared oven" not in Plans.context(s,"bram"))
		else:
			check("no conversation across village",not s.facts.has("well:conversation"))
		simulate(24.0)
		check("midday errands end "+second,director._runs.is_empty() and director.people[second].global_position.is_equal_approx(director.homes[second]))


## Gleicher Seed, gleiche Vorräte. Nur im zweiten Lauf teilt der Spieler vorher ein Brot.
func test_shared_loaf() -> void:
	var c := World.content
	var talks := []
	for share in [false,true]:
		World.reset()
		var s := World.state
		s.tick = 6
		while Dice.below(3,s.seed,0,905,13)==0:
			s.seed += 1
		Economy.stock(s,c,"elda","grain")
		Economy.stock(s,c,"elda","bread")
		s.stocks.elda.merge({"grain":4,"bread":5},true)
		TradeRules.wallet(s,c,"p1").items.merge({"grain":1,"wood":1},true)
		if share:
			check("share a loaf at the oven",World.Firewood.batch(s,c,"p1").ok)
		simulate(10.5)
		var said := s.events.filter(func(e): return e.type=="well_talk")
		check("offline meeting, shared "+str(share),said.size()==1 and said[0].data.exchange.size()==2)
		talks.append([s.seed,said[0],s.events[said[0].cause].type if said[0].cause>=0 else ""])
	check("same seed in both runs",talks[0][0]==talks[1][0])
	check("only the shared loaf becomes the cause",talks[0][1].cause==-1 and talks[1][2]=="gift")
	check("different words for it",talks[0][1].data.exchange!=talks[1][1].data.exchange and "shared oven" in talks[1][1].data.exchange[0])


func _ready() -> void:
	main = preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	director = get_tree().get_first_node_in_group("resident_director")
	director.people.erase("tess")  # bleibt hier daheim: Ihr Weg hat einen eigenen Test (road_test)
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
	check("no action before the grace period",director._runs.is_empty())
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
	test_herbs()
	test_parallel()
	test_shared_loaf()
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
