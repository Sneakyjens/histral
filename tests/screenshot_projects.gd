extends "res://tests/screenshot_ui.gd"
## Baustellen in vier Ständen. godot --path . --resolution 1600x900 res://tests/screenshot_projects.tscn -- preview


func _ready() -> void:
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.5).timeout
	var scenery := scene.get_node("Scenery")
	var player := scene.get_node("Player") as Node3D
	var stand := func(at: Vector3, yaw: float, pitch: float, away: float) -> void:
		player.global_position = at
		player._yaw = yaw
		player._pitch = pitch
		player._distance = away
		player._apply_camera()
	var stage := func(id: String, wood: int, grain: int, done: bool) -> void:
		World.state.projects[id] = {"have": {"wood": wood, "grain": grain}, "by": {"p1": wood}, "done": 1 if done else -1, "store": grain if done else 0}
		World.changed.emit()
	TradeRules.wallet(World.state, World.content, "p1")["items"] = {"wood": 3, "grain": 2}
	scenery.forced_hour = 10.0
	stand.call(Vector3(8.6, 0, -1.4), -PI * 0.5, -0.22, 4.5)
	await _shot("projects_plot")
	stage.call("granary", 5, 1, false)
	await _shot("projects_half")
	stage.call("granary", 10, 5, true)
	await _shot("projects_granary")
	stand.call(Vector3(2.0, 0, 6.8), PI * 1.05, -0.2, 4.5)
	stage.call("watchfire", 5, 0, false)
	await _shot("projects_fire_half")
	stage.call("watchfire", 8, 6, true)
	scenery.forced_hour = 20.6
	await _shot("projects_fire")
	stand.call(Vector3(0, 0, -1.5), PI * 0.95, -0.28, 7.5)
	await _shot("projects_square")
	_key(KEY_J)
	await _shot("projects_journal")
	_key(KEY_J)
	await get_tree().create_timer(0.3).timeout
	_key(KEY_M)
	await _shot("projects_map")
	get_tree().quit()
