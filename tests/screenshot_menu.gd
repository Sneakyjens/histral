extends Node
## Bild vom Startmenü (mit Fenster): godot --path . --quit-after 600 res://tests/screenshot_menu.tscn
func _ready() -> void:
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await get_tree().create_timer(0.8).timeout
	get_viewport().get_texture().get_image().save_png("user://menu.png")
	get_tree().quit()
