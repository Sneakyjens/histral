extends Node
## Übersichtsbild vom Dorf (mit Fenster): godot --path . --rendering-method forward_plus --quit-after 6000 res://tests/screenshot_village.tscn
func _ready() -> void:
	await get_tree().process_frame
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	for view in [["village_a", 0.0, -0.55, 11.0, Vector3(0, 0, -1)], ["village_b", PI * 0.75, -0.3, 8.0, Vector3(2, 0, 4)], ["village_c", -PI * 0.5, -0.25, 6.0, Vector3(-3.5, 0, 2)]]:
		player.global_position = view[4]
		player._yaw = view[1]
		player._pitch = view[2]
		player._distance = view[3]
		player.DISTANCE_LIMITS = Vector2(1, 30)
		player._apply_camera()
		await get_tree().create_timer(0.6).timeout
		get_viewport().get_texture().get_image().save_png("user://%s.png" % view[0])
	get_tree().quit()
