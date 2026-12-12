extends Node
## Bilder vom HUD und Dialogfeld. godot --path . --rendering-method forward_plus res://tests/screenshot_hud.tscn


func _ready() -> void:
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(2.0).timeout
	World.state.inventory[Net.local_player_id()] = {"coins": 14, "items": {"bread": 2}}
	World.changed.emit()
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png("user://hud.png")
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	box.open("Elda", ["Welcome, traveller. What can I get you?"])
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("user://hud_dialogue.png")
	get_tree().quit()
