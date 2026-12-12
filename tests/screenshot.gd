extends Node
## Sichtprüfung mit Fenster: spielt das Gerüchte-Szenario und speichert Bilder.
##   godot --path . --quit-after 900 res://tests/screenshot.tscn -- out=<Ordner>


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
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	World.player_tells(World.LOCAL_PLAYER_ID, "mira", {"subject": "bram", "predicate": "cheats_customers", "negated": false})
	World.advance()
	World.advance()
	await _save(out.path_join("valley.png"))
	# Zuruf: Spieler läuft zu Bram
	(main.get_node("Player") as Node2D).position = Vector2(360, -195)
	await _save(out.path_join("bark.png"))
	var key := InputEventKey.new()
	key.keycode = KEY_J
	key.pressed = true
	Input.parse_input_event(key)
	await _save(out.path_join("chronicle.png"))
	get_tree().quit()


func _save(path: String) -> void:
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)
