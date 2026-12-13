extends Node
## Laufen: Füße rutschen nicht, Gangart passt zum Tempo, Füße stehen auf Hang und Stufe.
## godot --headless --path . --quit-after 8000 res://tests/gait_test.tscn (mit Fenster auch Bilder)
var failures := 0
var player
var rig: Skeleton3D


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures += int(not ok)


func bone(title: String) -> Vector3:
	return (rig.global_transform*rig.get_bone_global_pose(rig.find_bone(title))).origin


## Fertige Pose nach Boden- und Blickkorrektur
func settled() -> void:
	await rig.skeleton_updated


func key(code: Key,down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func shot(title: String,from: Vector3,at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 42
	camera.look_at_from_position(from,at)
	camera.make_current()
	get_tree().paused = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://build/Histral-Preview/screens/ui_gait_%s.png"%title)
	get_tree().paused = false
	player._camera.make_current()
	camera.queue_free()


## Das Gelände ist gröber vernetzt als Terrain3D.height, darum zählt die sichtbare Fläche.
func floor_under(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at+Vector3.UP,at+Vector3.DOWN,1,[player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(query).get("position",Vector3(0,-99,0)).y


## Wie schnell der stehende Fuß über den Boden wandert, im Verhältnis zum Tempo
func slip(figure: Figure3D,gait: String) -> float:
	var play: AnimationPlayer = figure._animations
	play.play(gait,0.0)
	play.pause()
	var length := play.get_animation(gait).length
	var rows := []
	for i in 61:
		play.seek(length*i/60.0,true)
		rows.append([bone("LeftToes"),bone("RightToes")])
	var low := INF
	for row in rows:
		low = minf(low,minf(row[0].y,row[1].y))
	var natural: float = Figure3D.GAITS[gait].stride/length
	var front: Vector3 = figure.global_basis*Vector3.FORWARD
	var found := []
	for i in 60:
		for side in 2:
			if rows[i][side].y < low+0.025 and rows[i+1][side].y < low+0.025:
				found.append(-(rows[i+1][side]-rows[i][side]).dot(front)/(length/60.0))
	found.sort()
	var median: float = found[found.size()/2]
	print("  %s: foot %.2f m/s, body %.2f m/s, stride should be %.2f"%[gait,median,natural,median*length])
	return absf(median-natural)/natural


func _ready() -> void:
	World.reset()
	World._clock.paused = true
	var main: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	get_tree().get_first_node_in_group("resident_director").set_physics_process(false)
	player = main.get_node("Player")
	player.global_position = Vector3(0.6,0.1,3.4)
	var figure: Figure3D = player.figure()
	rig = figure.find_child("GeneralSkeleton",true,false)
	await get_tree().create_timer(0.6).timeout
	player.set_physics_process(false)
	for gait in Figure3D.GAITS:
		check("feet do not slide, "+gait,slip(figure,gait)<0.12)
	figure._animations.play("Idle",0.0)
	# Echte Tasten: Trab, Rennen, Stehen
	player.set_physics_process(true)
	player.global_position = Vector3(30,Terrain3D.height(30,0)+0.2,0)
	player._yaw = 0.0
	await get_tree().create_timer(0.5).timeout
	var steps := [0]
	figure.stepped.connect(func() -> void: steps[0] += 1)
	for run in [["trot",false,player.SPEED,"Trot"],["run",true,player.SPRINT,"Run"]]:
		key(KEY_W,true)
		key(KEY_SHIFT,run[1])
		await get_tree().create_timer(0.7).timeout
		steps[0] = 0
		var from: Vector3 = player.global_position
		await get_tree().create_timer(1.6).timeout
		var pace := Vector2(player.velocity.x,player.velocity.z).length()
		check("%s at %.1f m/s, %d steps"%[run[0],pace,steps[0]],absf(pace-run[2])<0.25 and figure._gait==run[3] and steps[0]>=3 and steps[0]<=6)
		var side: Vector3 = figure.global_basis.x
		await shot(run[0],player.global_position+side*3.2+Vector3.UP*0.9,player.global_position+Vector3.UP*0.8)
		key(KEY_W,false)
		key(KEY_SHIFT,false)
		await get_tree().create_timer(0.6).timeout
		check("stands still after "+run[0],Vector2(player.velocity.x,player.velocity.z).length()<0.05 and figure._animations.current_animation=="Idle")
	# Hang: beide Sohlen liegen auf dem Gelände
	var slope := Vector3.ZERO
	for i in range(24,70):
		if Terrain3D.slope(i,0)>0.3:
			slope = Vector3(i,0,0)
			break
	print("  slope ",Terrain3D.slope(slope.x,0)," at ",slope.x)
	for turn in 4:
		player.global_position = Vector3(slope.x,Terrain3D.height(slope.x,0)+0.2,0)
		figure.rotation.y = turn*PI/2
		await get_tree().create_timer(0.9).timeout
		await settled()
		var worst := 0.0
		for title in ["LeftToes","RightToes"]:
			var at := bone(title)
			worst = maxf(worst,absf(at.y-0.022-floor_under(at)))
		check("both feet on the slope, turned %d (%.3f m)"%[turn*90,worst],worst<0.05)
		await shot("slope%d"%turn,player.global_position+Vector3(0,0.9,3.0),player.global_position+Vector3.UP*0.6)
	# Ohne die Korrektur würde derselbe Test durchfallen
	figure._feet.active = false
	await get_tree().create_timer(0.3).timeout
	await settled()
	var loose := maxf(absf(bone("LeftToes").y-0.022-floor_under(bone("LeftToes"))),absf(bone("RightToes").y-0.022-floor_under(bone("RightToes"))))
	check("without the correction a foot is off the ground (%.3f m)"%loose,loose>0.05)
	figure._feet.active = true
	# Schlag: ein Fuß bleibt am Boden statt in der Luft zu hängen
	player.global_position = Vector3(0.6,0.1,3.4)
	figure.rotation.y = 0.5
	await get_tree().create_timer(0.5).timeout
	for move in [["Sword_Attack",0.4,0.75],["Jump_Land",0.15,0.6],["Roll",0.5,0.5]]:
		figure._busy = true
		figure._animations.play(move[0],0.0)
		figure._animations.seek(figure._animations.current_animation_length*move[1],true)
		figure._animations.speed_scale = 0.0
		await get_tree().create_timer(0.3).timeout
		await settled()
		var low := INF
		for title in ["LeftToes","RightToes","LeftFoot","RightFoot","Hips"]:
			low = minf(low,bone(title).y-floor_under(bone(title)))
		var hips := bone("Hips").y-floor_under(bone("Hips"))
		check("%s touches the ground (%.3f m), hips at %.2f m"%[move[0],low,hips],absf(low)<0.11 and hips<move[2])
		await shot(move[0].to_lower(),player.global_position+Vector3(2.4,1.0,-2.0),player.global_position+Vector3.UP*0.7)
	main.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
