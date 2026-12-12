extends Node
## Sichtprüfung der 3D-Probeszene (mit Fenster):
##   godot --path . --quit-after 6000 res://tests/screenshot3d.tscn -- out=<Ordner>


func _ready() -> void:
	# Nie den echten Spielstand anfassen
	World.save_enabled = false
	World.play_log = PlayLog.new()
	World.reset()
	AI.set_adapter("mock")
	AI.set_stt_adapter("mock")
	AI.set_tts_adapter("mock")
	var out := "user://"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.trim_prefix("out=")
	var main: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	World.player_tells(World.LOCAL_PLAYER_ID, "mira", {"subject": "bram", "predicate": "cheats_customers", "negated": false})
	World.advance()
	World.advance()
	(main.get_node("Player") as Node3D).position = Vector3(1.5, 0, 1.5)
	await _save(out.path_join("valley3d.png"))
	(main.get_node("Player") as Node3D).position = Vector3(7.2, 0, -4.2)
	await _save(out.path_join("bark3d.png"))
	get_tree().quit()


func _save(path: String) -> void:
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
