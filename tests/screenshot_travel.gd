extends "res://tests/screenshot_ui.gd"


func _ready() -> void:
	if not AI.preview:
		get_tree().quit(1)
		return
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1).timeout
	_key(KEY_I)
	await _shot("empty")
	var wallet := TradeRules.wallet(World.state,World.content,"p1")
	for id in World.content.items.items:
		wallet.items[id] = 1 if World.content.items.items[id].has("slot") else 2
	World.apply("p1",{"cmd":"promise","npc":"elda","item":"bread","quantity":2})
	World.changed.emit()
	await _shot("bag")
	_key(KEY_M)
	await _shot("village")
	World.reshape({"site":"north","core":-4,"radius":10,"rim":2})
	var pages = scene.get_node("Chronicle")._travel
	pages.zoom.pressed.emit()
	pages.targets.get_child(-1).pressed.emit()
	await _shot("valley")
	_key(KEY_ESCAPE)
	await _shot("waypoint")
	_key(KEY_C)
	await _shot("character")
	_key(KEY_ESCAPE)
	var player = scene.get_node("Player")
	player._distance = 2.5
	player._pitch = -0.17
	player._apply_camera()
	await _shot("shawl")
	WorldEvents._happen(World.state,World.content,"elda",true)
	SituationRules.tick(World.state,World.content)
	World.changed.emit()
	_key(KEY_I)
	pages._select("herbs")
	await _shot("herbs")
	pages.find_place.pressed.emit()
	await _shot("patient")
	var s := World.state
	var director = get_tree().get_first_node_in_group("resident_director")
	director.set_physics_process(false)
	s.tick += 1
	s.situations.illness_in_valley.plan = "bring_herbs"
	Economy.stock(s,World.content,"mira","herbs")
	s.stocks.mira.herbs = 2
	for i in 145:
		director._physics_process(1.0/60)
	await _shot("route")
	pages.atlas.journey_button.pressed.emit()
	World.trade("p1","mira","buy","herbs",1)
	for i in 18:
		director._physics_process(1.0/60)
	await _shot("turnback")
	scene.queue_free()
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()
