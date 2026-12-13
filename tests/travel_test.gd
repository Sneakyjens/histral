extends "res://tests/flow3d_test.gd"


func _ready() -> void:
	get_viewport().size = Vector2i(1280,720)
	World.reset()
	var main := preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await _wait(0.35)
	var window = main.get_node("Chronicle")
	var pages = window._travel
	var atlas = pages.atlas
	var combat = main.get_node("Combat")
	var me := Net.local_player_id()
	await _key(KEY_I)
	_check("empty inventory",pages.bag.is_visible_in_tree() and pages.selected=="")
	_check("fits screen",get_viewport().get_visible_rect().encloses(pages.get_global_rect()))
	pages.find_place.pressed.emit()
	_check("route to herbs",pages.page.is_visible_in_tree() and atlas.pin == atlas.places.Herbalist)
	await _key(KEY_ESCAPE)
	await _wait(0.25)
	_check("close without pausing",not window.is_showing() and not get_tree().paused and atlas._bearing.visible)
	var items: Dictionary = TradeRules.wallet(World.state,World.content,me).items
	items.bread = 1
	items.fish = 2
	World.apply(me,{"cmd":"promise","npc":"elda","item":"bread","quantity":1})
	await _key(KEY_I)
	_check("promise detail","Elda" in pages.detail.text and pages.eat.disabled)
	pages.eat.pressed.emit()
	_check("full health keeps food",items.bread == 1)
	combat.sim.players[me].hp = 10
	await _wait(0.3)
	_check("warning on last promised loaf",pages.eat.text == "Eat promised food")
	var hp: int = combat.sim.hp_of(me)
	pages.eat.pressed.emit()
	_check("only chosen food used",not items.has("bread") and items.fish==2 and combat.sim.hp_of(me)==hp+12)
	await _wait(0.3)
	_check("selection advances",pages.selected=="fish")
	await _key(KEY_M)
	_check("five destinations",pages.targets.get_child_count()==5)
	for pressed in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = atlas.global_position + atlas.project(Vector2(-4.4,-5.5))
		click.pressed = pressed
		get_viewport().push_input(click,true)
	_check("house clicks lead to door",atlas.pin==atlas.places.Inn)
	pages.zoom.pressed.emit()
	_check("valley view",atlas.valley and pages.targets.get_child_count()==1)
	World.reshape({"site":"north","radius":10,"core":-3,"rim":1})
	_check("new destination without reopening",pages.targets.get_child_count()==2)
	pages.targets.get_child(1).pressed.emit()
	_check("north points up",atlas.pin==Vector2(0,-64) and atlas.project(atlas.pin).y < atlas.size.y/2)
	await _key(KEY_J)
	_check("switch to journal",window._book.is_visible_in_tree() and not pages.visible)
	await _press("ui_cancel")
	Input.flush_buffered_events()
	await _wait(0.1)
	_check("cancel action closes",not window.is_showing())
	await _key(KEY_M)
	await _wait(0.1)
	_check("map reopened",pages.page.is_visible_in_tree())
	World.new_game()
	await _wait(0.1)
	_check("new game clears flag",not window.is_showing() and atlas.pin == Vector2.INF)
	var lines: Array[String] = ["Hello"]
	main.get_node("DialogueBox").open("Test",lines)
	await _key(KEY_I)
	await _wait(0.1)
	_check("no inventory over dialogue",not window.is_showing())
	main.queue_free()
	await _wait(0.35)
	print("RESULT: %d failures"%_failures)
	get_tree().quit(_failures)
