extends Node
## Springen: Höhe, Landung, Zaun, Sperre im Gespräch, Rolle auf R und Darstellung beim Mitspieler.
## godot --headless --path . --quit-after 6000 res://tests/jump_test.tscn (mit Fenster auch ein Bild)
var failures := 0
var player


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures += int(not ok)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func press(key: Key,down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(key: Key) -> void:
	press(key)
	await get_tree().physics_frame
	press(key,false)


## Größte Höhe über dem Start während der nächsten Schritte
func peak(steps: int) -> float:
	var start: float = player.global_position.y
	var top := 0.0
	for i in steps:
		await get_tree().physics_frame
		top = maxf(top,player.global_position.y-start)
	return top


func _ready() -> void:
	World.reset()
	World._clock.paused = true
	var main: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	get_tree().get_first_node_in_group("resident_director").set_physics_process(false)
	player = main.get_node("Player")
	player.global_position = Vector3(0.6,0.1,3.4)
	await frames(30)
	var ground: float = player.global_position.y
	await tap(KEY_SPACE)
	var top: float = await peak(8)
	check("jump pose in the air",player.figure()._airborne and player.figure()._animations.current_animation=="Jump")
	if DisplayServer.get_name() != "headless":
		var camera := Camera3D.new()
		add_child(camera)
		camera.look_at_from_position(player.global_position+Vector3(2.2,0.6,-2.2),player.global_position+Vector3.UP*0.7)
		camera.make_current()
		get_tree().paused = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/Histral-Preview/screens/ui_pose_jump.png")
		get_tree().paused = false
		player._camera.make_current()
	await tap(KEY_SPACE)
	var again: float = await peak(50)
	check("about one metre high (%.2f)"%(top+again),top+again>0.8 and top+again<1.1)
	await frames(30)
	check("lands where it started",player.is_on_floor() and absf(player.global_position.y-ground)<0.05 and not player.figure()._airborne)
	# Zaun: Laufen allein reicht nicht, mit Sprung schon
	var fence := get_tree().get_nodes_in_group("mapped_fence")[0] as StaticBody3D
	var across: Vector3 = fence.global_basis.z.normalized()
	for jump in [false,true]:
		player.global_position = fence.global_position+across*1.6
		player.global_position.y = Terrain3D.height(player.global_position.x,player.global_position.z)+0.1
		player._yaw = atan2(across.x,across.z)
		player.velocity = Vector3.ZERO
		await frames(20)
		press(KEY_W)
		await frames(10)
		if jump:
			await tap(KEY_SPACE)
		await frames(50)
		press(KEY_W,false)
		var beyond: bool = (player.global_position-fence.global_position).dot(across)<-0.35
		check("fence is crossed with a jump" if jump else "fence still stops walking",beyond==jump)
		await frames(20)
	# Gespräch sperrt den Sprung, ein laufender Sprung landet trotzdem
	player.global_position = Vector3(0.6,0.1,3.4)
	await frames(30)
	await tap(KEY_SPACE)
	await frames(6)
	var box := main.get_node("DialogueBox") as DialogueBox
	box.open_thinking("Elda")
	await frames(60)
	check("a jump finishes when a window opens",absf(player.global_position.y-ground)<0.05 and not player.figure()._airborne)
	await tap(KEY_SPACE)
	check("no jump while talking",await peak(20)<0.02)
	box.close()
	await frames(20)
	check("the pressed key is not remembered",absf(player.global_position.y-ground)<0.02)
	await tap(KEY_R)
	check("roll is on R",player._roll_left>0.0)
	await frames(60)
	# Mitspieler: Sprung wird an der Höhe erkannt, ein Hang nicht
	var remote := RemotePlayer3D.new()
	add_child(remote)
	remote.set_pose(Vector3.ZERO,0,true)
	var seen := [false,false]
	for run in 2:
		for i in 8:
			await get_tree().create_timer(0.067).timeout
			var t := (i+1)*0.067
			remote.set_pose(Vector3(t*4.4,t*2.0 if run==0 else 6.75*t-12.0*t*t,0),0,true)
			await get_tree().process_frame
			seen[run] = seen[run] or remote.figure()._airborne
		await get_tree().create_timer(0.6).timeout
		remote.set_pose(Vector3.ZERO,0,false)
		await get_tree().create_timer(0.6).timeout
	check("others see the jump",seen[1])
	check("a slope is not a jump",not seen[0])
	check("others see the landing",not remote.figure()._airborne)
	# Die Randwand muss auch einen Sprung am höchsten Hang aufhalten
	var rim := -100.0
	for i in range(-98,99,2):
		for p in [Vector2(i,97),Vector2(i,-97),Vector2(97,i),Vector2(-97,i)]:
			rim = maxf(rim,Terrain3D.height(p.x,p.y))
	check("border wall is higher than a jump at the rim (%.1f)"%rim,rim+1.0<_wall_top(main))
	main.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)


func _wall_top(main: Node) -> float:
	for node in main.find_children("*","CollisionShape3D",true,false):
		var box := node.shape as BoxShape3D
		if box != null and box.size.x > 190.0 and box.size.z < 3.0:
			return node.global_position.y+box.size.y*0.5
	return -INF
