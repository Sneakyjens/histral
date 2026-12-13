extends "res://tests/screenshot_ui.gd"


func _ready() -> void:
	if not AI.preview:
		get_tree().quit(1)
		return
	var main := preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	main.get_node("Scenery").forced_hour = 10
	var player = main.get_node("Player")
	var tree := World.Firewood.nearest(World.state,int(World.content.rules.day_ticks),Vector3.ZERO)
	var p := World.Firewood.spot(tree)
	var dir := Vector2.from_angle(tree.id*2.4)
	var pos := p+dir*1.3+dir.orthogonal()*1.25
	player.position = Vector3(pos.x,Terrain3D.height(pos.x,pos.y)+0.3,pos.y)
	player._yaw = atan2(dir.x,dir.y)
	player._pitch = -0.62
	player._distance = 3.2
	player._apply_camera()
	await get_tree().create_timer(1).timeout
	await _shot("branches")
	_key(KEY_E)
	await get_tree().create_timer(0.4).timeout
	World.trade("p1","bram","buy","grain",1)
	var inn = get_tree().get_nodes_in_group("village_rooms").filter(func(room): return room.shop=="Inn")[0]
	player.global_position = inn.to_global(Vector3.ZERO)
	await get_tree().create_timer(0.4).timeout
	_key(KEY_K)
	await _shot("kitchen")
	main.get_node("Chronicle")._travel.batch.pressed.emit()
	await _shot("share")
	var s := World.state
	TradeRules.wallet(s,World.content,"p1").items.wood = 1
	s.stocks.elda.grain = 0
	s.stocks.elda.bread = 1
	World.trade("p1","elda","sell","wood",1)
	World.bakery_decision("buy_and_bake")
	TradeRules.wallet(s,World.content,"p1").items.grain = 1
	World.changed.emit()
	await _shot("intercept")
	main.get_node("Chronicle")._travel._find_elda()
	await _shot("follow")
	var director = get_tree().get_first_node_in_group("resident_director")
	_key(KEY_ESCAPE)
	for i in 1100:
		director._physics_process(1.0/60)
		if main.get_node("Elda").errand == "Carrying grain":
			break
	player.global_position = Vector3(5.2,0,-1.35)
	player._yaw = -0.24
	player._pitch = -0.24
	player._distance = 4.1
	player._apply_camera()
	await _shot("carrier")
	for i in 800:
		director._physics_process(1.0/60)
	_key(KEY_K)
	await _shot("bakery")
	main.queue_free()
	await get_tree().create_timer(0.4).timeout
	get_tree().quit()
