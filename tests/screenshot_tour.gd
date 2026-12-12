extends Node
## Bilderreihe "Spielrundgang" für die Qualitätsbewertung. godot --path . --resolution 1920x1080 res://tests/screenshot_tour.tscn


func _shot(name_: String) -> void:
	await get_tree().create_timer(1.2).timeout
	get_viewport().get_texture().get_image().save_png("user://tour_%s.png" % name_)


func _ready() -> void:
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(2.0).timeout
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var scenery: Node = null
	for n in scene.get_children():
		if n.has_method("apply_hour"):
			scenery = n
	scenery.forced_hour = 11.0
	# 1 Standardansicht am Start
	await _shot("1_start")
	# 2 Blick über den Platz, flach
	player.global_position = Vector3(0, 0, 9)
	player._yaw = 0.0
	player._pitch = -0.18
	player._distance = 6.0
	await _shot("2_street")
	# 3 NPC-Nahaufnahme
	var npc := get_tree().get_nodes_in_group("npcs")[0] as Node3D
	player.global_position = npc.global_position + Vector3(0.0, 0, 2.4)
	player._yaw = 0.0
	player._pitch = -0.1
	player._distance = 2.6
	await _shot("3_npc")
	# 4 Dialog
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	box.open("Elda", ["Welcome, traveller. What can I get you?"])
	await _shot("4_dialogue")
	box.close()
	# 5 Wolf
	var wolf := get_tree().get_nodes_in_group("enemies")
	if not wolf.is_empty():
		var w := wolf[0] as Node3D
		player.global_position = w.global_position + Vector3(3.5, 0, 3.5)
		player._yaw = 0.8
		player._pitch = -0.25
		player._distance = 4.5
		await _shot("5_wolf")
	# 6 Weite Sicht ins Tal
	player.global_position = Vector3(0, 0, 14)
	player._yaw = 0.0
	player._pitch = -0.08
	player._distance = 5.0
	await _shot("6_valley")
	scenery.forced_hour = 19.0
	player.global_position = Vector3(0, 0, 3)
	player._pitch = -0.25
	await _shot("7_dusk")
	get_tree().quit()
