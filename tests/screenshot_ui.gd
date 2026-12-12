extends Node
## Bilder aller UI-Bildschirme: godot --path . --resolution 1920x1080 res://tests/screenshot_ui.tscn


func _shot(name_: String) -> void:
	await get_tree().create_timer(0.8).timeout
	get_viewport().get_texture().get_image().save_png("user://ui_%s.png" % name_)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)


func _ready() -> void:
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await get_tree().create_timer(2.0).timeout
	var b := menu.find_children("*", "Button", true, false)[0] as Button
	await _shot("1_menu")
	menu.queue_free()
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(2.0).timeout
	World.state.inventory[Net.local_player_id()] = {"coins": 14, "items": {"bread": 2}}
	World.changed.emit()
	await _shot("2_hud")
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	box.open("Elda", ["Welcome, traveller. What can I get you?"])
	await _shot("3_dialogue")
	box.close()
	_key(KEY_J)
	await _shot("4_chronicle")
	_key(KEY_J)
	await get_tree().create_timer(0.3).timeout
	var pause := get_tree().get_first_node_in_group("pause_menu")
	if pause == null:
		for n in scene.find_children("*", "", true, false):
			if n.has_method("open") and n.has_method("is_open") and n.get_script() != null and "pause" in str(n.get_script().resource_path):
				pause = n
	if pause != null:
		pause.open()
		await _shot("5_pause")
	get_tree().quit()
