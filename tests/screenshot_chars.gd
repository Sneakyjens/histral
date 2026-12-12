extends Node3D
## Zeigt Quaternius-Teile einzeln nebeneinander: godot --path . --resolution 1600x900 res://tests/screenshot_chars.tscn


func _ready() -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -30, 0)
	add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.5, 0.6, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	add_child(env)
	var names := ["elda", "mira", "bram", "player"]
	for i in names.size():
		var figure := Figure3D.new()
		figure.character = names[i]
		figure.position = Vector3(i * -1.1 + 1.6, 0, 0)
		add_child(figure)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.1, -3.6)
	camera.rotation_degrees.y = 180
	add_child(camera)
	await get_tree().create_timer(1.0).timeout
	get_viewport().get_texture().get_image().save_png("user://chars.png")
	get_tree().quit()
