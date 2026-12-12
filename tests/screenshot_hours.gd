extends Node
## Bilder zu verschiedenen Tageszeiten. godot --path . --resolution 1280x720 res://tests/screenshot_hours.tscn


func _ready() -> void:
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(2.0).timeout
	var scenery := scene.find_child("Scenery*", true, false)
	if scenery == null:
		for n in scene.get_children():
			if n.has_method("apply_hour"):
				scenery = n
	for hour in [8.0, 13.0, 18.5, 22.0]:
		scenery.forced_hour = hour
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png("user://hour_%d.png" % int(hour))
	get_tree().quit()
