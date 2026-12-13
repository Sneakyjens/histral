extends Node
## Schwert in der Hand und Blick der Dorfbewohner. Ohne Fenster nur die Prüfungen, mit Fenster auch Bilder:
## godot_console --path . --resolution 1280x720 --audio-driver Dummy --quit-after 8000 res://tests/poses_test.tscn
const OUT := "res://build/Histral-Preview/screens/ui_pose_%s.png"
var camera := Camera3D.new()
var player
var failures := 0


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures += int(not ok)


func shot(title: String,from: Vector3,at: Vector3,fov := 40.0) -> void:
	if DisplayServer.get_name()=="headless":
		return
	camera.fov = fov
	camera.look_at_from_position(from,at)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OUT%title)


func pose(animation: String,part: float) -> void:
	var play: AnimationPlayer = player.figure()._animations
	play.play(animation,0.0)
	play.seek(play.current_animation_length*part,true)
	play.pause()
	for i in 2:
		await get_tree().process_frame


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/Histral-Preview/screens"))
	World.reset()
	World._clock.paused = true
	var main: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	get_tree().get_first_node_in_group("resident_director").set_physics_process(false)
	player = main.get_node("Player")
	add_child(camera)
	camera.make_current()
	for layer in main.find_children("*","CanvasLayer",true,false):
		layer.hide()
	player.global_position = Vector3(0.6,0.05,3.4)
	player.set_physics_process(false)
	var figure: Figure3D = player.figure()
	figure.rotation.y = 0.5
	await get_tree().create_timer(1.0).timeout
	var rig := figure.find_child("GeneralSkeleton",true,false) as Skeleton3D
	for item in [["idle","Idle",0.2],["walk","Walk",0.25],["swing","Sword_Attack",0.4],["roll","Roll",0.5]]:
		await pose(item[1],item[2])
		var hand := (rig.global_transform*rig.get_bone_global_pose(rig.find_bone("RightMiddleProximal"))).origin
		var side := figure.global_basis
		# Der Griff muss zwischen Handfläche und Fingerkuppen liegen, in jeder Bewegung gleich.
		var grip := rig.find_children("*","BoneAttachment3D",true,false).filter(func(n): return n.bone_name=="RightHand")[0].get_child(0) as Node3D
		# Alles relativ zum Handknochen: die Bodenkorrektur verschiebt die fertige Pose gegenüber der Animation.
		var wrist := rig.get_bone_global_pose(rig.find_bone("RightHand")).affine_inverse()
		var knuckle := (wrist*rig.get_bone_global_pose(rig.find_bone("RightMiddleProximal"))).origin
		var tips := (wrist*rig.get_bone_global_pose(rig.find_bone("RightMiddleDistal"))).origin
		check("grip inside the fist, "+item[0],grip.position.distance_to((knuckle+tips)*0.5)<0.035 and knuckle.distance_to(tips)<0.06)
		await shot(item[0],figure.global_position+side*Vector3(1.9,1.3,-2.0),figure.global_position+Vector3.UP*0.95)
		await shot(item[0]+"_hand",hand+side*Vector3(0.45,0.2,-0.5),hand,32.0)
	# Vorbeigehen: der Körper bleibt, der Kopf folgt.
	player.figure()._animations.play("Idle")
	var elda = main.get_node("Elda")
	var body: Figure3D = elda._figure
	var front := body.global_basis*Vector3.FORWARD
	var right := body.global_basis*Vector3.RIGHT
	for item in [["left",-2.2],["ahead",0.0],["right",2.2]]:
		player.global_position = elda.global_position+front*1.6+right*item[1]
		await get_tree().create_timer(1.3).timeout
		check("body stays, "+item[0],absf(angle_difference(body.rotation.y,elda._rest_yaw))<0.01 and not elda._turning)
		await shot("pass_"+item[0],elda.global_position+front*3.4+right*0.5+Vector3.UP*1.7,elda.global_position+Vector3.UP*1.15)
	player.global_position = elda.global_position+right*1.4-front*0.6
	await get_tree().create_timer(1.3).timeout
	check("nobody looks through the back of the head",absf(body._gaze.yaw)<1.16)
	var box := main.get_node("DialogueBox") as DialogueBox
	box.open_thinking("Elda")
	box.focus_3d = elda
	await get_tree().create_timer(0.3).timeout
	check("steps while turning to talk",body._turning)
	await shot("turn_step",elda.global_position+front*3.4+right*0.5+Vector3.UP*1.7,elda.global_position+Vector3.UP*1.0)
	await get_tree().create_timer(1.5).timeout
	check("faces the speaker",absf(angle_difference(body.rotation.y,elda._yaw_to(player)))<0.4 and not body._turning)
	await shot("talk",elda.global_position+front*3.4+right*0.5+Vector3.UP*1.7,elda.global_position+Vector3.UP*1.0)
	box.close()
	player.global_position = elda.global_position+front*9
	await get_tree().create_timer(2.0).timeout
	check("back at her place",absf(angle_difference(body.rotation.y,elda._rest_yaw))<0.06 and absf(body._gaze.yaw)<0.05 and not body._turning)
	main.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
