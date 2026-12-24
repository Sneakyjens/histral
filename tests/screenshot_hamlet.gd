extends "res://tests/screenshot_ui.gd"
## Stonefold und der Weg. godot --path . --resolution 1600x900 res://tests/screenshot_hamlet.tscn -- preview


func _ready() -> void:
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.5).timeout
	var scenery := scene.get_node("Scenery")
	var player := scene.get_node("Player") as Node3D
	var stand := func(x: float, z: float, yaw: float, pitch: float, away: float) -> void:
		player.global_position = Vector3(x, Terrain3D.height(x, z) + 0.05, z)
		player._yaw = yaw
		player._pitch = pitch
		player._distance = away
		player._apply_camera()
	scenery.forced_hour = 10.0
	stand.call(-1.9, 12.6, PI * 0.93, -0.16, 5.5)
	await _shot("hamlet_road_start")
	stand.call(-21.0, 30.6, PI * 0.66, -0.16, 6.0)
	await _shot("hamlet_road")
	stand.call(-39.0, 46.6, PI * 0.42, -0.18, 6.5)
	await _shot("hamlet_arrive")
	stand.call(-45.6, 47.2, 0.12, -0.12, 5.0)
	await _shot("hamlet_houses")
	stand.call(-46.2, 47.6, PI * 1.02, -0.3, 5.0)
	await _shot("hamlet_sheep")
	stand.call(-50.5, 40.6, 0.0, -0.05, 5.0)
	await _shot("hamlet_dairy")
	_key(KEY_M)
	await get_tree().create_timer(0.3).timeout
	var pages = get_tree().root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.has_method("_toggle") and n.get("atlas") != null)
	if not pages.is_empty() and not pages[0].atlas.valley:
		pages[0]._toggle()
	await _shot("hamlet_map")
	get_tree().quit()
