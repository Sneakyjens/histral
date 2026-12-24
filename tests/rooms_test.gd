extends Node

var failed := 0


func check(name_: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name_)
	if not ok:
		failed += 1


func walk(action: String, frames: int) -> void:
	Input.action_press(action)
	for i in frames:
		await get_tree().physics_frame
	Input.action_release(action)
	for i in 12:
		await get_tree().physics_frame


func _ready() -> void:
	get_viewport().size = Vector2i(1280,720)
	var main := preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	World.reset()
	var player = main.get_node("Player")
	var box: DialogueBox = main.get_node("DialogueBox")
	var rooms := get_tree().get_nodes_in_group("village_rooms")
	check("three rooms in the village, one in Stonefold", rooms.size() == 4)
	check("no grain", not World.apply("p1", {"cmd":"work","station":"Inn"}).ok)
	World.state.inventory["p1"] = {"coins":14,"items":{"grain":1}}
	for room in rooms:
		player.global_position = room.to_global(Vector3(room.door_x,0,3.8))
		player._yaw = room.global_rotation.y
		player._apply_camera()
		await walk("move_up",roundi(229.0/player.SPEED))  # gleicher Weg bei jedem Lauftempo
		var spot: Vector3 = room.to_local(player.global_position)
		check("%s inside %s" % [room.shop,spot], player.indoors and spot.z < 0.6 and spot.z > -0.8 and not player.figure().visible)
		var e := InputEventAction.new()
		e.action = "interact"
		e.pressed = true
		player._yaw += PI
		player._apply_camera()
		await get_tree().physics_frame
		var before := World.state.events.size()
		Input.parse_input_event(e)
		await get_tree().physics_frame
		await get_tree().physics_frame
		check(room.shop + " facing exit blocks E", not box.is_open and World.state.events.size() == before and not room.hint(player).begins_with("[E] "))
		player._yaw = room.global_rotation.y
		player._apply_camera()
		await get_tree().physics_frame
		check(room.shop + " facing station shows E",room.hint(player).begins_with("[E] "))
		Input.parse_input_event(e.duplicate())
		await get_tree().physics_frame
		await get_tree().physics_frame
		check(room.shop + " E", box.is_open)
		if box.is_open:
			box.close()
		if room.shop == "Herbs":
			await get_tree().physics_frame
			check("empty rack has no action", not room.can_use(player) and not room.hint(player).begins_with("[E] "))
		await walk("move_down",58)
		check("%s outside %s" % [room.shop,room.to_local(player.global_position)], not player.indoors and room.to_local(player.global_position).z > 3.2)
	check("baking",TradeRules.count(World.state,World.content,"p1","bread")==1 and TradeRules.count(World.state,World.content,"p1","grain")==0)
	Economy.stock(World.state,World.content,"elda","bread")
	World.state.stocks["elda"]["bread"] = 0
	World.state.stocks["elda"]["grain"] = 0
	World.advance()
	check("gift baked bread",World.gift("p1","elda","bread",1).ok)
	World.advance()
	check("bread shortage credits baker",World.state.situations.get("bread_runs_out",{}).get("points",{}).get("p1",0) == 1)
	check("ledger",World.state.facts.get("p1:ledger",false) and World.state.claims.is_empty())
	check("herb",TradeRules.count(World.state,World.content,"p1","herbs")==1)
	var gather := {"cmd":"work","station":"Herbs"}
	check("no double harvest", not World.apply("p1",gather).ok)
	check("other visitor",World.apply("p2",gather).ok)
	World.state.tick += int(World.content.rules.get("day_ticks",36))
	check("next day",World.apply("p1",gather).ok)
	main.queue_free()
	await get_tree().create_timer(0.3).timeout
	print("RESULT: %d failures" % failed)
	get_tree().quit(1 if failed else 0)
