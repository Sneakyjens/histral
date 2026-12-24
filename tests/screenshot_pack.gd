extends "res://tests/screenshot_ui.gd"
## Rudel, Leitwolf und Bau. godot --path . --resolution 1600x900 res://tests/screenshot_pack.tscn -- preview


func _ready() -> void:
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout
	scene.get_node("Scenery").forced_hour = 10.0
	var combat := scene.get_node("Combat") as CombatController
	var player := scene.get_node("Player") as Node3D
	var pack: Dictionary = World.state.packs[0]
	var den := Vector2(int(pack["dx"]), int(pack["dz"])) / 10.0
	var toward := -den.normalized()  # vom Dorf her
	var stand := func(away: float, distance: float, pitch: float) -> void:
		var at := den + toward * away
		player.global_position = Vector3(at.x, Terrain3D.height(at.x, at.y) + 0.05, at.y)
		player._yaw = atan2(toward.x, toward.y)
		player._pitch = pitch
		player._distance = distance
		player._apply_camera()
		combat.sim.players["p1"]["invulnerable"] = 999.0
	stand.call(9.0, 5.0, -0.15)
	await get_tree().create_timer(2.5).timeout
	await _shot("pack_den")
	stand.call(6.0, 5.0, -0.3)
	await get_tree().create_timer(2.0).timeout
	await _shot("pack_ring")
	for id: int in combat.sim.packs:
		combat.sim.packs[id]["howl_wait"] = 0.0
	await get_tree().create_timer(0.5).timeout
	for enemy in combat.sim.enemies:
		if enemy["kind"] == "leader":
			player._yaw = atan2(player.global_position.x - enemy["pos"].x, player.global_position.z - enemy["pos"].z)
			player._apply_camera()
	await _shot("pack_howl")
	_key(KEY_M)
	await get_tree().create_timer(0.3).timeout
	await _shot("pack_map")
	get_tree().quit()
