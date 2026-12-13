extends "res://tests/coop3d_test.gd"
## Gleiche Ausgangslage zweimal. Nur die Reihenfolge von Pflege und Absprache wechselt.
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
