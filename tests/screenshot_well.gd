extends "res://tests/screenshot_ui.gd"
## Brunnengespräch mit den längsten erlaubten Sätzen, mittags und in der Dämmerung.
const Words := preload("res://tests/well_words_gen.gd")


func _ready() -> void:
	if not AI.preview:
		get_tree().quit(1)
		return
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1).timeout
	World._clock.paused = true
	var gen = Words.plug_in()
	gen.words = {"elda":"I walked to the inn and found a warm loaf waiting there for me.",
		"mira":"That’s kind, but who was brave enough to light our oven for it?"}
	var director = get_tree().get_first_node_in_group("resident_director")
	var player = scene.get_node("Player")
	var width := str(DisplayServer.window_get_size().x)
	for light in [["noon",-1.0],["dusk",19.5]]:
		World.reset()
		var s := World.state
		s.tick = 6
		while Dice.below(3,s.seed,0,905,13)==0:
			s.seed += 1
		Economy.stock(s,World.content,"elda","grain")
		s.stocks.elda.grain = 4
		TradeRules.wallet(s,World.content,"p1").items.merge({"grain":1,"wood":1},true)
		World.Firewood.batch(s,World.content,"p1")
		World.game_reset.emit()
		World.changed.emit()
		for node in scene.find_children("*","",true,false):
			if "forced_hour" in node:
				node.forced_hour = light[1]
		player.global_position = Vector3(-0.2,0,2.1)
		player._yaw = PI-0.44
		player._pitch = -0.3
		player._distance = 4.0
		player._apply_camera()
		director.set_physics_process(false)
		await get_tree().create_timer(0.3).timeout
		while not s.facts.has("well:conversation"):
			director._physics_process(1.0/60)
		for i in 20:
			director._physics_process(1.0/60)
		await get_tree().create_timer(0.5).timeout
		await _shot("well_%s_%s_elda"%[light[0],width])
		await get_tree().create_timer(3.2).timeout
		await _shot("well_%s_%s_mira"%[light[0],width])
		await get_tree().create_timer(4.5).timeout
	scene.queue_free()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
