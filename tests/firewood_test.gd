extends "res://tests/flow3d_test.gd"
const Oven := preload("res://scripts/world/bakery.gd")


func _ready() -> void:
	get_viewport().size = Vector2i(1280,720)
	World.reset()
	var main := preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await _wait(0.35)
	var player := main.get_node("Player") as CharacterBody3D
	var pages = main.get_node("Chronicle")._travel
	var c := World.content
	var s := World.state
	var who := Net.local_player_id()
	var day := int(c.rules.day_ticks)
	var tree := World.Firewood.nearest(s,day,player.position)
	var spot := World.Firewood.spot(tree)
	var pos := Vector3(spot.x,Terrain3D.height(spot.x,spot.y),spot.y)
	_check("reject remote gather",not World.apply(who,{"cmd":"gather","tree":tree.id}).ok)
	await _key(KEY_K)
	_check("craft tab",pages.kitchen.is_visible_in_tree() and not pages.gather.disabled)
	pages.gather.pressed.emit()
	_check("mark nearest pile",pages.atlas.pin.is_equal_approx(spot) and pages.atlas.valley)
	await _key(KEY_ESCAPE)
	await _go_to(player,pos+Vector3.UP*0.25)
	await _press("interact")
	Input.flush_buffered_events()
	await _wait(0.25)
	var wallet := TradeRules.wallet(s,c,who)
	_check("pickup adds one bundle",wallet.items.get("wood")==1)
	_check("pickup removes model and marker",not get_tree().get_first_node_in_group("firewood")._piles.has(tree.id) and pages.atlas.pin == Vector2.INF)
	_check("shared pile",not World.Firewood.gather(s,c,"p2",pos,tree.id))
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	copy.tick += day-1
	_check("cooldown persists",not World.Firewood.gather(copy,c,"p2",pos,tree.id))
	copy.tick += 1
	_check("fresh branches",World.Firewood.gather(copy,c,"p2",pos,tree.id))
	_check("incomplete batch costs nothing",not World.Firewood.batch(s,c,who).ok and wallet.items.get("wood")==1)
	World.trade(who,"bram","buy","grain",1)
	Economy.stock(s,c,"elda","bread")
	s.stocks.elda.bread = 10
	_check("no waste if full",not World.Firewood.batch(s,c,who).ok and wallet.items.get("grain")==1 and wallet.items.get("wood")==1)
	s.stocks.elda.bread = 1
	s.stocks.elda.grain = 0
	World.apply(who,{"cmd":"promise","npc":"elda","item":"bread","quantity":1})
	var inn = get_tree().get_nodes_in_group("village_rooms").filter(func(room): return room.shop=="Inn")[0]
	await _go_to(player,inn.to_global(Vector3.ZERO))
	await _key(KEY_K)
	pages.batch.pressed.emit()
	_check("shared batch",wallet.items.get("bread")==1 and s.stocks.elda.bread==2 and not wallet.items.has("grain") and not wallet.items.has("wood"))
	PromiseRules.tick(s,c)
	_check("promise kept",s.promises.back().status==PromiseRules.KEPT)
	_check("remembered by Elda","shared a loaf" in NpcView.attitude_text(s,c,"elda",who))
	_check("firewood sale parsed",TradeParser.parse(c,"I want to sell one bundle of firewood").get("item")=="wood")
	_check("no fuel without delivery",Oven.choices(s,c).is_empty())
	wallet.items.wood = 1
	_check("firewood sold",World.trade(who,"elda","sell","wood",1).ok and s.stocks.elda.wood==1)
	var before := Economy.purse(s,c,"bram")
	var coins := Economy.purse(s,c,"elda")
	var grain := Economy.stock(s,c,"bram","grain")
	_check("no invented batch",not Oven.decide(s,c,"bake"))
	s.purses.elda = 0
	_check("no overdraft",not Oven.decide(s,c,"buy_and_bake"))
	s.purses.elda = coins
	var reserve := WorldState.from_dict(s.to_dict())
	_check("saving fuel",Oven.decide(reserve,c,"save") and reserve.stocks.elda.wood==1 and Oven.choices(reserve,c).is_empty())
	reserve.tick += 7
	_check("no repeated saving",Oven.choices(reserve,c).is_empty())
	reserve.stocks.elda.bread = 1
	_check("reconsider when bread sells","buy_and_bake" in Oven.choices(reserve,c))
	reserve.stocks.bram.grain = 1
	_check("recheck mill at settlement",not Oven.decide(reserve,c,"buy_and_bake") and reserve.purses.elda==coins and reserve.stocks.elda.wood==1)
	World.advance()
	await _wait(0.3)
	var director = get_tree().get_first_node_in_group("resident_director")
	var elda = main.get_node("Elda")
	_check("no payment on departure",s.facts.has("bakery:trip") and s.purses.elda==coins and s.stocks.bram.grain==grain)
	var departure := JSON.stringify(s.to_dict())
	var interrupted := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	interrupted.stocks.elda.grain = 1
	Oven.arrive(interrupted,c,"mill")
	Oven.arrive(interrupted,c,"inn")
	_check("grain donation cancels purchase",interrupted.purses.elda==coins and interrupted.stocks.bram.grain==grain and not interrupted.facts.has("bakery:trip"))
	for i in 1200:
		director._physics_process(1.0/60)
		if elda.errand == "Carrying grain":
			break
	_check("paid at mill before baking",elda.global_position.distance_to(director.homes.bram)<2.0 and s.stocks.elda.bread==2 and s.stocks.bram.grain==grain-1 and elda._grain_pack.visible)
	var transit := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	transit.stocks.elda.bread = 10
	Oven.arrive(transit,c,"mill")
	Oven.arrive(transit,c,"inn")
	Oven.arrive(transit,c,"inn")
	_check("paid sack stored exactly once",transit.stocks.elda.grain==1 and transit.stocks.elda.wood==1 and transit.purses.bram==s.purses.bram)
	World.state = WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	s = World.state
	for i in 1100:
		director._physics_process(1.0/60)
	_check("resume home route",elda.global_position.is_equal_approx(director.homes.elda) and not elda._grain_pack.visible and not s.facts.has("bakery:trip"))
	_check("independent bakery",s.stocks.elda.wood==0 and s.stocks.elda.bread==4 and s.stocks.bram.grain==grain-1)
	_check("mill paid from till",s.purses.bram>before and s.purses.bram+s.purses.elda==before+coins)
	pages._kitchen()
	_check("delivery linked in craft panel","After your delivery" in pages.bakery.text and "baked two loaves" in pages.bakery.text)
	_check("news recorded","baked two loaves" in " ".join(Chronicle.render(s,c,who)))
	World.state = WorldState.from_dict(JSON.parse_string(departure))
	s = World.state
	pages._find_elda()
	for i in 190:
		director._physics_process(1.0/60)
	pages.atlas._process(0.2)
	var stop: Vector3 = elda.global_position
	_check("moving waypoint",pages.atlas.pin_name=="Elda" and pages.atlas.pin.is_equal_approx(Vector2(stop.x,stop.z)) and stop.distance_to(director.homes.elda)>2)
	pages.atlas.focus(Vector2.ZERO,"Waypoint")
	main.get_node("Chronicle")._switch(0)
	var box = main.get_node("DialogueBox")
	box.open_thinking("Elda")
	box.focus_3d = elda
	for i in 300:
		director._physics_process(1.0/60)
	_check("conversation pauses trip",elda.global_position==stop and s.facts["bakery:trip"].phase=="out")
	TradeRules.wallet(s,c,who).items.grain = 1
	var wish := TradeParser.parse(c,"I give you one sack of grain")
	_check("roadside gift parsed",wish.get("deal")=="gift" and wish.get("item")=="grain" and wish.get("quantity")==1)
	var gift := {"cmd":"gift","npc":"elda","item":"grain","quantity":1}
	var session := NpcSession.new(NpcProfile.load_file("res://data/npcs/elda.json"),who)
	session.begin()
	var response := await session.reply_to("I give you one sack of grain.")
	_check("gift redirected by dialogue","take the grain home" in response.receipt and not World.apply(who,gift).ok)
	director._physics_process(1.0/60)
	_check("gift travels with Elda",elda._grain_pack.visible and s.stocks.elda.grain==0 and s.stocks.elda.bread==2 and elda.global_position==stop)
	box.close()
	var saved := JSON.stringify(s.to_dict())
	World.state = WorldState.from_dict(JSON.parse_string(saved))
	s = World.state
	for i in 600:
		director._physics_process(1.0/60)
	pages.atlas._process(0.2)
	_check("manual waypoint replaces tracking",pages.atlas.pin==Vector2.ZERO)
	_check("gift bypasses mill",s.stocks.bram.grain==grain and s.purses.elda==coins and s.purses.bram==before)
	_check("donated batch after reload",s.stocks.elda.bread==4 and s.stocks.elda.wood==0 and not s.facts.has("bakery:trip") and not elda._grain_pack.visible)
	pages._kitchen()
	_check("donor sees consequence","After your delivery" in pages.bakery.text and "donated grain" in pages.bakery.text)
	World.state = WorldState.from_dict(JSON.parse_string(saved))
	s = World.state
	s.stocks.elda.bread = Economy.stock_max(c,"elda","bread")
	s.stocks.elda.grain = Economy.stock_max(c,"elda","grain")
	for i in 600:
		director._physics_process(1.0/60)
	_check("full pantry keeps sack",s.facts.get("bakery:trip",{}).get("phase")=="waiting")
	TradeRules.wallet(s,c,who).items.grain = 1
	_check("declined grain stays in bag",not World.apply(who,gift).ok and TradeRules.count(s,c,who,"grain")==1)
	World.state = WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	s = World.state
	Economy.take(s,c,"elda","grain",1)
	await _wait(0.2)
	_check("automatic storage on reload",not s.facts.has("bakery:trip") and Economy.room_for(s,c,"elda","grain")==0)
	World.bakery_arrived("inn")
	World.bakery_arrived("inn")
	_check("waiting sack stored once",not s.facts.has("bakery:trip") and Economy.room_for(s,c,"elda","grain")==0 and s.stocks.elda.wood==1 and s.purses.elda==coins)
	main.queue_free()
	await _wait(0.3)
	print("RESULT: %d failures"%_failures)
	get_tree().quit(_failures)
