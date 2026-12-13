extends Node
## Gras aus der Spielkamera und aus der Nähe, Mittag und Abend, mit Bildrate:
## (hour=19 stellt die Uhrzeit) godot_console --path . --resolution 1280x720 --audio-driver Dummy --quit-after 9000 res://tests/screenshot_grass.tscn -- tag=neu
const SPOTS := {"square":[Vector3(0.6,0,4.2),0.4],"yard":[Vector3(-9,0,5),-0.9],"hill":[Vector3(24,0,12),0.9],"out":[Vector3(13,0,15),2.6]}


func _ready() -> void:
	var tag := "now"
	var hour := 9.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("tag="):
			tag = arg.trim_prefix("tag=")
		elif arg.begins_with("hour="):
			hour = float(arg.trim_prefix("hour="))
	World.reset()
	World._clock.paused = true
	World.state.tick = roundi((hour-9.0)*1.5)
	var main: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var player = main.get_node("Player")
	for layer in main.find_children("*","CanvasLayer",true,false):
		layer.hide()
	for spot in SPOTS:
		var at: Vector3 = SPOTS[spot][0]
		at.y = Terrain3D.height(at.x,at.z)+0.3
		player.global_position = at
		player._yaw = SPOTS[spot][1]
		player.figure().rotation.y = SPOTS[spot][1]
		await get_tree().create_timer(1.5).timeout
		var start := Time.get_ticks_usec()
		for i in 120:
			await get_tree().process_frame
		print("%s %s %.2f ms per frame"%[tag,spot,(Time.get_ticks_usec()-start)/120000.0])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/Histral-Preview/screens/ui_grass_%s_%s.png"%[tag,spot])
	get_tree().quit()
