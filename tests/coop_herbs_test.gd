extends "res://tests/coop3d_test.gd"
## Gleiche Ausgangslage zweimal. Nur die Reihenfolge von Pflege und Absprache wechselt.
const Words := preload("res://tests/well_words_gen.gd")
const Pacts := preload("res://scripts/world/village_pacts.gd")
var director
var atlas
var acknowledged := 0


@rpc("any_peer","reliable")
func _seen_stage(stage: int) -> void:
	if Net.role == Net.Role.HOST and stage == acknowledged+1:
		acknowledged = stage


func _advance_route(frames: int) -> void:
	for i in frames:
		director._physics_process(1.0/60)


func _publish(stage: int) -> void:
	World.changed.emit()
	for i in 45:
		director._broadcast = 0.0
		director._physics_process(0.0)
		await get_tree().create_timer(0.1).timeout
		if acknowledged==stage:
			break
	_check("guest confirmed stage %d"%stage,acknowledged==stage)


func _host() -> void:
	var c := World.content
	var s := World.state
	WorldEvents._happen(s,c,"elda",true)
	SituationRules.tick(s,c)
	s.situations.illness_in_valley.plan = "bring_herbs"
	Economy.stock(s,c,"mira","herbs")
	Economy.stock(s,c,"elda","herbs")
	s.stocks.mira.herbs = 2
	s.stocks.elda.herbs = 4
	var rule := {"watch":"mira.herbs","when":"above","threshold":1,"give":"mira.herbs.elda","reserve":1}
	_check("adopt herb pact",World.adopt_pact(rule,s.events.size()-1))
	s.tick += 1
	var initial := JSON.stringify(s.to_dict())
	_advance_route(135)
	await _publish(1)
	Pacts.tick(s,c)
	_advance_route(5)
	_check("pact diverts bundle",s.pact.uses==1 and s.stocks.mira.herbs==1 and s.stocks.elda.herbs==5 and s.facts["elda:since"]==0)
	await _publish(2)
	_advance_route(400)
	await _publish(3)
	World.state = WorldState.from_dict(JSON.parse_string(initial))
	s = World.state
	_advance_route(135)
	await _publish(4)
	_advance_route(450)
	Pacts.tick(s,c)
	_check("care diverts bundle",s.pact.uses==0 and s.stocks.mira.herbs==1 and s.stocks.elda.herbs==4 and s.facts["elda:since"]==-TradeRules.HERB_TICKS)
	await _publish(5)
	World.reset()
	s = World.state
	Economy.stock(s,c,"elda","bread")
	Economy.stock(s,c,"bram","grain")
	s.stocks.elda.grain = 0
	s.stocks.elda.bread = 1
	s.stocks.elda.herbs = 3
	s.stocks.bram.grain = 5
	WorldEvents._happen(s,c,"mira",true)
	SituationRules.tick(s,c)
	s.situations.illness_in_valley.plan = "bring_herbs"
	s.situations.bread_runs_out.plan = "one_sack"
	s.tick += 1
	_advance_route(180)
	await _publish(6)
	_advance_route(480)
	await _publish(7)
	_advance_route(2400)
	_check("both back with one transfer each",director.journeys().is_empty() and s.stocks.elda.herbs==2 and s.stocks.elda.grain==1 and s.stocks.bram.grain==4)
	await _publish(8)
	World.reset()
	s = World.state
	s.tick = 6
	while Dice.below(3,s.seed,0,905,13)==0:
		s.seed += 1
	Economy.stock(s,c,"elda","grain")
	s.stocks.elda.grain = 4
	var wallet := TradeRules.wallet(s,c,"p1")
	wallet.items.grain = 1
	wallet.items.wood = 1
	_check("host shares a loaf",World.Firewood.batch(s,c,"p1").ok)
	_advance_route(570)
	_check("neighbours meet",s.facts.has("well:conversation"))
	await _publish(9)
	# Zweites Treffen mit Modellworten. Diesmal hat der Gast das Brot geteilt.
	var guest: String = Net.players.values().filter(func(p): return p.id!="p1")[0].id
	var gen = Words.plug_in()
	gen.words = {"elda":"Someone left a warm loaf on my shelf.","mira":"And you haven’t eaten it yet?"}
	World.reset()
	s = World.state
	s.tick = 6
	while Dice.below(3,s.seed,0,905,13)==0:
		s.seed += 1
	Economy.stock(s,c,"elda","grain")
	s.stocks.elda.grain = 4
	TradeRules.wallet(s,c,guest).items.merge({"grain":1,"wood":1},true)
	_check("guest's loaf is shared",World.Firewood.batch(s,c,guest).ok)
	_advance_route(570)
	_check("host asked once for words",gen.requests.size()==1)
	await _publish(10)


func _guest() -> void:
	var titles := ["Bringing herbs","Returning · Herbs shared","","Bringing herbs","Herbs delivered"]
	for index in titles.size():
		var seen := await _wait_until(func() -> bool:
			var s := World.state
			var trip: Dictionary = director.journey()
			if trip.get("title","")!=titles[index] or s.pact.is_empty():
				return false
			if index in [0,3]:
				return s.stocks.mira.herbs==2 and trip.path.size()>0
			if index in [1,2]:
				return s.pact.uses==1 and s.stocks.elda.herbs==5 and s.stocks.mira.herbs==1 and s.facts["elda:since"]==0 and "only the reserve remained" in " ".join(Chronicle.render(s,World.content))
			return s.pact.uses==0 and s.stocks.mira.herbs==1 and s.stocks.elda.herbs==4 and s.facts["elda:since"]==-TradeRules.HERB_TICKS,5.0)
		_check("matching route and balance %d"%(index+1),seen)
		atlas.refresh_journey()
		_check("map visibility %d"%(index+1),atlas.journey_button.visible==(index!=2))
		if index==0:
			atlas.journey_button.pressed.emit()
			_check("tracks Mira",atlas.pin_name=="Mira")
		if index==1:
			_check("pact is the cause on guest",World.state.events[World.state.events.back().cause].type=="pact_delivery")
		_seen_stage.rpc_id(1,index+1)
	_check("two simultaneous routes",await _wait_until(func() -> bool:
		var trips: Array = director.journeys()
		return trips.size()==2 and trips[0].path.size()>0 and trips[1].path.size()>0 and World.state.stocks.elda.herbs==3,5))
	atlas.refresh_journey()
	for i in 2:
		var button = atlas.journey_buttons[i]
		button.pressed.emit()
		_check("select guest route "+str(i),button.visible and atlas.pin_name==World.content.npc_name(button.get_meta("traveller","")))
	_seen_stage.rpc_id(1,6)
	_check("guest sees Bram wait",await _wait_until(func() -> bool:
		return director.journeys().any(func(t): return t.title=="Waiting for Elda") and World.state.stocks.elda.herbs==2 and World.state.stocks.elda.grain==0,5))
	_seen_stage.rpc_id(1,7)
	_check("guest sees both finish",await _wait_until(func() -> bool:
		return director.journeys().is_empty() and World.state.stocks.elda.grain==1 and World.state.stocks.bram.grain==4,5))
	_seen_stage.rpc_id(1,8)
	_check("guest sees the meeting",await _wait_until(func() -> bool:
		return World.state.facts.has("well:conversation") and director.journeys().size()==2 and director.journeys().all(func(t): return t.title.begins_with("Talking")),5))
	var plans := preload("res://scripts/world/resident_plans.gd")
	_check("only participants remember the loaf", "shared oven" in plans.context(World.state,"mira") and "shared oven" not in plans.context(World.state,"bram"))
	_seen_stage.rpc_id(1,9)
	var gen = Words.plug_in()
	_check("guest hears the host's words",await _wait_until(func() -> bool:
		var said := World.state.events.filter(func(e): return e.type=="well_talk")
		return said.size()==1 and said[0].data.exchange==["Someone left a warm loaf on my shelf.","And you haven’t eaten it yet?"],5))
	var talk: Dictionary = World.state.events[World.state.facts["well:conversation"]]
	var gift: Dictionary = World.state.events[talk.cause]
	_check("the guest's own gift is the cause",gift.type=="gift" and gift.actor==Net.local_player_id() and gift.actor!="p1")
	_check("guest never asks the model",gen.requests.is_empty())
	_seen_stage.rpc_id(1,10)
	await get_tree().create_timer(0.35).timeout


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("role="):
			_role = arg.trim_prefix("role=")
	await get_tree().process_frame
	World.reset()
	World._clock.paused = true
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	director = get_tree().get_first_node_in_group("resident_director")
	director.people.erase("tess")  # bleibt hier daheim: Ihr Weg hat einen eigenen Test (coop_road_test)
	scene.get_node("Player").global_position = Vector3(3,0,6)
	if _role=="host":
		director.set_physics_process(false)
		Net.host(7793)
	else:
		Net.join("127.0.0.1",7793)
	var connected := await _wait_until(func() -> bool: return Net.players.size()==2,15)
	_check("connected",connected)
	if connected and _role=="host":
		await _host()
		await _wait_until(func() -> bool: return Net.players.size()==1,3)
	elif connected:
		scene.get_node("Chronicle")._switch(KEY_M)
		atlas = scene.get_node("Chronicle")._travel.atlas
		await _guest()
	Net.leave()
	scene.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT[%s]: %d failure(s)"%[_role,_failures])
	get_tree().quit(1 if _failures else 0)
