extends "res://tests/screenshot_ui.gd"
## Am Boden und Aufhelfen. godot --path . --resolution 1600x900 res://tests/screenshot_revive.tscn -- preview


func _ready() -> void:
	World.state.wolves = []
	World.state.packs = []
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout
	scene.get_node("Scenery").forced_hour = 10.0
	var combat := scene.get_node("Combat") as CombatController
	var sync := scene.get_node("PlayerSync") as PlayerSync
	var player := scene.get_node("Player") as Node3D
	var spot := Vector3(24, 0, 6)
	var stand := func(x: float, z: float) -> Vector3: return Vector3(x, Terrain3D.height(x, z) + 0.02, z)
	Net.players = {1: {"id": "p1", "name": "Tom"}, 2: {"id": "c_anna", "name": "Anna"}}
	player.global_position = stand.call(spot.x, spot.z)
	player._figure.rotation.y = -PI / 2.0
	player._yaw = 0.5
	player._pitch = -0.3
	player._distance = 4.5
	player._apply_camera()
	sync._show(2, stand.call(spot.x + 1.5, spot.z), 0.6, false)
	await get_tree().create_timer(1.0).timeout
	combat.sim._hurt_player("c_anna", 99)
	await get_tree().create_timer(1.8).timeout
	await _shot("revive_down")
	combat.sim.players["p1"]["help_percent"] = 200
	combat.sim.start_help("p1")
	await get_tree().create_timer(1.5).timeout
	await _shot("revive_help")
	combat.sim.players["p1"]["help_percent"] = 1
	await get_tree().create_timer(0.35).timeout
	await _shot("revive_up")
	combat.sim._hurt_player("p1", 99)
	await get_tree().create_timer(1.8).timeout
	combat._clean_up_msec = 1
	await _shot("revive_me")
	get_tree().quit()
