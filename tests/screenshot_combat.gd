extends Node
## Bilder vom Kampf (mit Fenster): godot --path . --rendering-method forward_plus --quit-after 6000 res://tests/screenshot_combat.tscn
func _ready() -> void:
	await get_tree().process_frame
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout
	var combat := scene.get_node("Combat") as CombatController
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var wolf: Dictionary = combat.sim.enemies[0]
	player.global_position = wolf["home"] + Vector3(-2.6, 0, 0)
	player.figure().rotation.y = -PI / 2.0
	player._yaw = 0.0
	player._distance = 4.0
	player._apply_camera()
	await get_tree().create_timer(1.2).timeout
	_shot("combat_1_windup")
	await get_tree().create_timer(0.3).timeout
	player.global_position = wolf["pos"] + Vector3(-1.5, 0, 0)
	combat.attack_local()
	await get_tree().create_timer(0.22).timeout
	_shot("combat_2_swing")
	await get_tree().create_timer(0.5).timeout
	combat.sim.players["p1"]["invulnerable"] = 99.0
	for i in 2:
		combat.sim.players["p1"]["cooldown"] = 0.0
		combat._attack_ready_msec = 0
		player.global_position = wolf["pos"] + Vector3(-1.5, 0, 0)
		combat.attack_local()
		await get_tree().create_timer(0.3).timeout
	_shot("combat_3_dead")
	get_tree().quit()


func _shot(name: String) -> void:
	get_viewport().get_texture().get_image().save_png("user://%s.png" % name)
