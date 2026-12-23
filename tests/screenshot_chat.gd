extends Node
## Bild vom Chatfenster. godot --path . res://tests/screenshot_chat.tscn


func _ready() -> void:
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.5).timeout
	Net.local_name = "Tom"
	Net.host(7815)
	var chat := Net.chat
	chat.announce("Anna entered the valley.")
	chat._add("say", "c_a", "Anna", "Did you hear what Mira says about Bram?")
	chat._add("valley", "c_b", "Ben", "Anyone near the mill? [b]I have grain[/b] and need firewood before the evening comes around.")
	chat.submit("On my way.")
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().create_timer(1.0).timeout
	print("typing ", (get_tree().get_first_node_in_group("chat_panel") as ChatPanel).is_typing())
	get_viewport().get_texture().get_image().save_png("user://chat.png")
	get_tree().quit()
