extends "res://tests/coop_herbs_test.gd"
## Eldas ganzer Rückweg, während beide verbunden sind. Danach schenkt der Gast ihr unterwegs einen Sack.
const PORT := 7794
var scene: Node


func _prepare() -> WorldState:
	World.reset()
	var s := World.state
	var c := World.content
	for id in ["elda","bram"]:
		Economy.purse(s,c,id)
		Economy.stock(s,c,id,"grain")
	Economy.stock(s,c,"elda","bread")
	s.stocks.elda.merge({"bread":2,"grain":0,"wood":1},true)
	s.stocks.bram.grain = 5
	_advance_route(2)
	World.bakery_decision("buy_and_bake")
	return s


func _until(done: Callable) -> void:
	for i in 2400:
		if done.call():
			return
		director._physics_process(1.0/60)


func _host() -> void:
	var c := World.content
	var guest: String = Net.players.values().filter(func(p): return p.id!="p1")[0].id
	var s := _prepare()
	var cash := [s.purses.elda,s.purses.bram]
	var price := TradeRules.shop_price(s,c,"bram","grain")
	_until(func(): return s.facts["bakery:trip"].step>=2)
	await _publish(1)
	_until(func(): return s.facts["bakery:trip"].phase=="carrying" and director._runs.elda.returning and director._runs.elda.route.size()==3)
	await _publish(2)
	_until(func(): return director._runs.elda.route.size()==1)
	await _publish(3)
	_until(func(): return not director._runs.has("elda"))
	_check("one purchase, two loaves",s.stocks.elda.bread==4 and s.stocks.elda.wood==0 and s.stocks.bram.grain==4 and s.purses.elda==cash[0]-price and s.purses.bram==cash[1]+price)
	await _publish(4)
	# Gleiche Ausgangslage. Diesmal schenkt der Gast, bevor Elda die Mühle erreicht.
	s = _prepare()
	TradeRules.wallet(s,c,guest).items.grain = 1
	_until(func(): return s.facts["bakery:trip"].step>=2)
	World.changed.emit()
	director._broadcast = 0.0
	director._physics_process(0.0)
	_check("gift reaches the host",await _wait_until(func() -> bool:
		director._broadcast = 0.0
		director._physics_process(0.0)
		return s.facts["bakery:trip"].get("donated",false),12.0))
	_check("gift belongs to the guest",s.events.filter(func(e): return e.type=="gift" and e.actor==guest and e.data.item=="grain").size()==1 and TradeRules.count(s,c,guest,"grain")==0)
	await _publish(5)
	await _wait_until(func() -> bool: return not sync_talks(),4.0)
	_until(func(): return not director._runs.has("elda"))
	_check("no coin moved",s.stocks.bram.grain==5 and s.purses.elda==cash[0] and s.purses.bram==cash[1] and s.stocks.elda.bread==4 and s.stocks.elda.grain==0)
	await _publish(6)
	# Dritter Fall: der Einkauf entsteht aus dem Gespräch am Brunnen.
	World.reset()
	s = World.state
	Economy.stock(s,c,"elda","bread")
	s.stocks.elda.merge({"bread":5,"grain":0,"wood":1},true)
	Economy.stock(s,c,"bram","grain")
	s.stocks.bram.grain = 5
	_advance_route(2)
	_check("talk leads to an order",World.well_meeting() and World.well_outcome(s.facts["well:conversation"],"ask_for_grain"))
	_until(func(): return s.facts["bakery:trip"].step>=2)
	await _publish(7)


func sync_talks() -> bool:
	return scene.get_node("PlayerSync").speaking_to("elda",scene.get_node("Elda").global_position)


func _pack() -> bool:
	var elda = scene.get_node("Elda")
	return elda._grain_pack!=null and elda._grain_pack.visible


func _trip() -> Dictionary:
	return World.state.facts.get("bakery:trip",{})


func _count(action: String) -> int:
	return World.state.events.filter(func(e): return e.type=="bakery" and e.data.action==action).size()


func _guest() -> void:
	var elda = scene.get_node("Elda")
	var journal = scene.get_node("Chronicle")
	var pages = journal._travel
	var home: Vector3 = director.homes.elda
	_check("sees Elda leave without a sack",await _wait_until(func() -> bool: return _trip().get("phase")=="out" and elda.errand=="Going to the mill" and elda.global_position.distance_to(home)>1.0 and not _pack(),5))
	_seen_stage.rpc_id(1,1)
	_check("sees the sack on the way back",await _wait_until(func() -> bool: return _trip().get("phase")=="carrying" and elda.errand=="Carrying grain" and _pack() and World.state.stocks.bram.grain==4 and World.state.stocks.elda.bread==2,5))
	var far: float = elda.global_position.distance_to(home)
	_seen_stage.rpc_id(1,2)
	_check("walks home with it",await _wait_until(func() -> bool: return elda.global_position.distance_to(home)<far-2.0 and _pack(),5))
	_seen_stage.rpc_id(1,3)
	_check("sack gone, shelf filled",await _wait_until(func() -> bool: return _trip().is_empty() and not _pack() and World.state.stocks.elda.bread==4 and elda.global_position.distance_to(home)<0.1,5))
	_check("one pickup in the shared history",_count("pickup")==1 and _count("buy_and_bake")==1)
	journal._switch(KEY_K)
	_check("host's delivery is not mine","baked two loaves" in pages.bakery.text and "After your delivery" not in pages.bakery.text)
	journal._switch(0)
	_seen_stage.rpc_id(1,4)
	_check("second errand, sack in my bag",await _wait_until(func() -> bool: return _trip().get("phase")=="out" and TradeRules.count(World.state,World.content,Net.local_player_id(),"grain")==1 and elda.errand=="Going to the mill",6))
	await get_tree().create_timer(0.6).timeout
	scene.get_node("Player").global_position = elda.global_position+Vector3(0,0,1.1)
	var box = scene.get_node("DialogueBox")
	box.open_thinking("Elda")
	box.focus_3d = elda
	await get_tree().create_timer(0.6).timeout
	Net.talk_begin("elda")
	await Net.talk_reply
	await get_tree().create_timer(0.5).timeout
	Net.talk_say("elda","I give you one sack of grain.")
	_check("my words hand over the sack",await _wait_until(func() -> bool: return _trip().get("donated",false) and _pack() and TradeRules.count(World.state,World.content,Net.local_player_id(),"grain")==0,6))
	box.close()
	_seen_stage.rpc_id(1,5)
	_check("baked from my gift",await _wait_until(func() -> bool: return _trip().is_empty() and not _pack() and World.state.stocks.elda.bread==4 and _count("gift_bake")==1 and _count("pickup")==0,8))
	journal._switch(KEY_K)
	_check("journal credits me","After your delivery" in pages.bakery.text and "donated grain" in pages.bakery.text)
	journal._switch(0)
	_seen_stage.rpc_id(1,6)
	_check("sees the order and its reason",await _wait_until(func() -> bool:
		var orders := World.state.events.filter(func(e): return e.type=="bakery" and e.data.action=="order")
		return orders.size()==1 and World.state.events[orders[0].cause].type=="well_talk" and "After talking to Mira" in orders[0].data.text and elda.errand=="Going to the mill",8))
	_check("guest cannot decide for Elda",not World.well_outcome(World.state.facts["well:conversation"],"ask_for_grain"))
	_seen_stage.rpc_id(1,7)
	await get_tree().create_timer(0.35).timeout


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("role="):
			_role = arg.trim_prefix("role=")
	await get_tree().process_frame
	World.reset()
	World._clock.paused = true
	scene = preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	director = get_tree().get_first_node_in_group("resident_director")
	scene.get_node("Player").global_position = Vector3(3,0,6)
	if _role=="host":
		director.set_physics_process(false)
		Net.host(PORT)
	else:
		Net.join("127.0.0.1",PORT)
	var connected := await _wait_until(func() -> bool: return Net.players.size()==2,15)
	_check("connected",connected)
	if connected and _role=="host":
		await _host()
		await _wait_until(func() -> bool: return Net.players.size()==1,3)
	elif connected:
		await _guest()
	Net.leave()
	scene.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT[%s]: %d failure(s)"%[_role,_failures])
	get_tree().quit(1 if _failures else 0)
