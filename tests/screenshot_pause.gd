extends Node
## Bild vom Pausemenü: godot --path . --rendering-method forward_plus --quit-after 3000 res://tests/screenshot_pause.tscn
func _ready() -> void:
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout
	for node in scene.get_children():
		if node is PauseMenu:
			node.open()
	await get_tree().create_timer(0.4).timeout
	get_viewport().get_texture().get_image().save_png("user://pause.png")
	get_tree().quit()
