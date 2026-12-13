extends Node
## Bilder aller UI-Bildschirme: godot --path . --resolution 1920x1080 res://tests/screenshot_ui.tscn


func _shot(name_: String) -> void:
	await get_tree().create_timer(0.8).timeout
	print("Frame sample ",name_," · ",Engine.get_frames_per_second()," fps · ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576," MiB")
	var folder := "res://build/Histral-Preview/screens"
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder + "/ui_%s.png" % name_
	var error := get_viewport().get_texture().get_image().save_png(path)
	if error != OK:
		push_error("%s: %s" % [path, error_string(error)])
		get_tree().quit(1)
	print("Captured ", ProjectSettings.globalize_path(path))


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)


func _ready() -> void:
	if not AI.preview:
		push_error("Run as a standalone screenshot scene.")
		get_tree().quit(1)
		return
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await get_tree().create_timer(2.0).timeout
	await _shot("1_menu")
	menu._open_setup(false)
	await _shot("join")
	menu._back()
	menu.queue_free()
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	scene.get_node("Scenery").forced_hour = 9.0
	await get_tree().create_timer(2.0).timeout
	World.state.inventory[Net.local_player_id()] = {"coins": 14, "items": {"bread": 2}}
	World.changed.emit()
	await _shot("2_hud")
	scene.get_node("Scenery").forced_hour = 20.25
	await _shot("evening")
	scene.get_node("Scenery").forced_hour = 9.0
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var player := scene.get_node("Player") as Node3D
	player.global_position = Vector3(12.5, 0, -13.1)
	player._yaw = -0.5
	player._apply_camera()
	await _shot("woods")
	player._yaw = 0.0
	player.global_position = Vector3(0.05, 0, 6.7)
	player._pitch = -0.18
	player._distance = 4.5
	player._apply_camera()
	await _shot("square")
	player.global_position = Terrain3D.WELL + Vector3(-0.45,0,1.49)
	player._distance = 3.15
	player._apply_camera()
	await _shot("well")
	_key(KEY_E)
	await _shot("water")
	if not box.is_open:
		get_tree().quit(1)
		return
	box.close()
	player._pitch = 0.05
	player.global_position = Vector3(3.1, 0, -2.50)
	player._yaw = -0.75
	player._distance = 3.1
	player._apply_camera()
	await _shot("windmill")
	player._yaw = 0.0
	var scales := get_tree().get_first_node_in_group("mill_scales") as Node3D
	player.global_position = scales.global_position + Vector3(-0.55, 0, 1.24)
	player._distance = 3.2
	player._pitch = -0.22
	player._apply_camera()
	await _shot("mill")
	_key(KEY_E)
	await _shot("clue")
	if not box.is_open or not World.state.facts.get("p1:scales", false):
		push_error("E did not open the scales.")
		get_tree().quit(1)
		return
	box.close()
	for room in get_tree().get_nodes_in_group("village_rooms"):
		player.global_position = room.to_global(Vector3(0,0,0.84))
		player._yaw = room.global_rotation.y
		player._pitch = -0.16
		player._apply_camera()
		await _shot("room_" + room.shop)
		player.global_position = room.to_global(Vector3(0.82,0,0.29))
		player._yaw += 0.47
		player._pitch = -0.23
		player._apply_camera()
		await _shot("side_" + room.shop)
	player._pitch = -0.16
	player._yaw = 0.0
	player.global_position = Vector3(-5.38, 0, -0.5)
	player._apply_camera()
	(AI.text as MockTextGen).delay_sec = 0.0
	(AI.text as MockTextGen).simulate_failure = true
	await get_tree().create_timer(0.35).timeout
	_key(KEY_E)
	await _shot("3_dialogue")
	if not box.accepting_input():
		push_error("Mira did not reply.")
		get_tree().quit(1)
		return
	box.close()
	World.player_tells("p1", "mira", {"subject": "bram", "predicate": "cheats_customers", "negated": false})
	World.advance()
	World.advance()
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
	if pause != null:
		pause.close()
	get_tree().paused = false
	World.reset()
	World.state.seed = 3
	WorldEvents.opening(World.state,World.content)
	World.advance()
	player.global_position = Vector3(4.0,0,1.18)
	player._yaw = -0.08
	player._distance = 2.85
	player._pitch = -0.13
	player._apply_camera()
	World.advance()
	await get_tree().create_timer(2.2).timeout
	await _shot("errand")
	await get_tree().create_timer(7.5).timeout
	if not World.state.situations["bread_runs_out"].get("assisted",false):
		push_error("Missing delivery")
		get_tree().quit(1)
		return
	player.global_position = Vector3(0.54,0,3.25)
	player._yaw = -0.88
	player._distance = 2.5
	player._apply_camera()
	await _shot("delivery")
	for room in get_tree().get_nodes_in_group("village_rooms"):
		if room.shop != "Herbs":
			continue
		player.global_position = room.to_global(Vector3(0,0,0.84))
		player._yaw = room.global_rotation.y
		player._pitch = -0.16
		player._apply_camera()
		await _shot("shortage")
	scene.queue_free()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()
