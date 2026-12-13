extends "res://tests/screenshot_ui.gd"


func _ready() -> void:
	if not AI.preview:
		get_tree().quit(1)
		return
	World.reset()
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	scene.get_node("Scenery").forced_hour = 10.0
	scene.get_node("HUD").visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 58
	cam.make_current()
	var focus := Vector3(0,Terrain3D.height(0,-64),-64)
	cam.global_position = focus + Vector3(9,17,15)
	cam.look_at(focus)
	await get_tree().create_timer(1.0).timeout
	await _shot("land_before")
	World.reshape({"site":"north","core":-4,"radius":10,"rim":2})
	await _shot("land_after")
	scene.queue_free()
	await get_tree().create_timer(0.35).timeout
	get_tree().quit()
