extends "res://tests/screenshot_ui.gd"


func _ready() -> void:
	if not AI.preview:
		get_tree().quit(1)
		return
	var main := preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	main.get_node("Scenery").forced_hour = 10
	# "-- pack" zeigt nur das Tragebild, "-- pack dusk" in der Dämmerung.
	if "pack" in OS.get_cmdline_user_args():
		if "dusk" in OS.get_cmdline_user_args():
			main.get_node("Scenery").forced_hour = 19.5
		await get_tree().create_timer(1).timeout
		await _pack(main)
		main.queue_free()
		await get_tree().create_timer(0.4).timeout
		get_tree().quit()
		return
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
	_key(KEY_ESCAPE)
	await _pack(main)
	main.queue_free()
	await get_tree().create_timer(0.4).timeout
	get_tree().quit()


## Elda vor der Zahlung, auf dem Rückweg, im Gespräch und nach der Ankunft. Eigene Kamera, die Spielfigur steht daneben.
func _pack(main: Node) -> void:
	World.reset()
	World._clock.paused = true
	var s := World.state
	Economy.stock(s,World.content,"elda","grain")
	Economy.stock(s,World.content,"bram","grain")
	Economy.purse(s,World.content,"elda")
	s.stocks.elda.merge({"grain":0,"bread":2,"wood":1},true)
	s.stocks.bram.grain = 5
	var director = get_tree().get_first_node_in_group("resident_director")
	director.set_physics_process(false)
	var elda = main.get_node("Elda")
	var camera := Camera3D.new()
	camera.fov = 42
	add_child(camera)
	camera.make_current()
	director._physics_process(1.0/60)
	World.bakery_decision("buy_and_bake")
	await _walk(director,func(): return elda.errand=="Going to the mill" and director._runs.elda.route.size()==1 and elda.global_position.distance_to(director._runs.elda.route[0])<0.3)
	await _angles(main,camera,"pack_before")
	print("PASS " if elda._grain_pack==null or not elda._grain_pack.visible else "FAIL ","no sack before payment")
	await _walk(director,func(): return elda.errand=="Carrying grain" and director._runs.elda.returning and director._runs.elda.route.size()==3)
	await _walk(director,func(): return false,40)
	await _angles(main,camera,"pack_return")
	print("PASS " if elda._grain_pack.visible else "FAIL ","sack on the way home")
	var box = main.get_node("DialogueBox")
	box.open_thinking("Elda")
	box.focus_3d = elda
	director._physics_process(1.0/60)
	await get_tree().create_timer(1.2).timeout
	await _angles(main,camera,"pack_talk")
	box.close()
	await _walk(director,func(): return not director._runs.has("elda"))
	await _angles(main,camera,"pack_after")
	print("PASS " if not elda._grain_pack.visible else "FAIL ","sack gone after arrival")
	camera.queue_free()
	main.get_node("Player")._apply_camera()


func _walk(director,done: Callable,limit := 3000) -> void:
	for i in limit:
		if done.call():
			break
		director._physics_process(1.0/60)
	await get_tree().physics_frame


func _angles(main: Node,camera: Camera3D,label: String) -> void:
	var elda = main.get_node("Elda")
	var away := Basis(Vector3.UP,elda._figure.rotation.y)
	if not label.ends_with("talk"):
		var beside: Vector3 = elda.global_position+away*Vector3(-1.3,0,0.2)
		main.get_node("Player").global_position = beside
	# Blickrichtung der Figur ist -Z, ihr Rücken liegt bei +Z.
	for view in [["back",Vector3(0.95,1.75,1.75)],["side",Vector3(2.1,1.35,0.1)],["front",Vector3(0.75,1.5,-1.8)]]:
		camera.global_position = elda.global_position+away*view[1]
		camera.look_at(elda.global_position+Vector3.UP*1.08)
		await _shot(label+"_"+view[0])
