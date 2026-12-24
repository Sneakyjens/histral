extends Node
## Musik-Wechsel Dorf/Tal/Kampf und Ducking. godot --headless --path . --quit-after 900 res://tests/audio_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(0.5).timeout
	var director := scene.get_children().filter(func(n: Node) -> bool: return n is AudioDirector)[0] as AudioDirector
	_check("audio: Music and Ambient buses exist", AudioServer.get_bus_index("Music") != -1 and AudioServer.get_bus_index("Ambient") != -1)
	var bus := AudioServer.get_bus_index("Speech")
	var music := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	Settings.set_value("speech", 0.25)
	_check("voices independent of music",bus >= 0 and is_equal_approx(AudioServer.get_bus_volume_db(bus),linear_to_db(0.25)) and AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) == music)
	Settings.set_value("speech", 1.0)
	_check("audio: three music tracks are loaded", director._tracks.size() == 3)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	player.global_position = Vector3(0, 0, 1)
	await get_tree().create_timer(0.3).timeout
	_check("audio: village theme in the village", director._targets["village"] == 0.0 and director._targets["valley"] < -50.0)
	player.global_position = Vector3(-4.4,0,-4.9)
	await get_tree().create_timer(0.65).timeout
	_check("outside sounds fade indoors", director._wind.volume_db < -30 and director._bird.volume_db < -24)
	_check("oven and mill are local ambient sources",director._mill.bus == "Ambient" and director._hearth.bus == "Ambient" and director._mill.position.distance_to(director._hearth.position)>8)
	player.global_position = Vector3(0, 0, -16)
	await get_tree().create_timer(0.3).timeout
	_check("audio: valley theme outside", director._targets["valley"] == 0.0 and director._targets["village"] < -50.0)
	# Zu einem Wolf aus dem Bestand gehen und warten, bis er erscheint
	var wolf: Dictionary = World.state.wolves[0]
	var there := Vector2(int(wolf["x"]), int(wolf["z"])) / 10.0
	player.global_position = Vector3(there.x + 4.0, Terrain3D.height(there.x + 4.0, there.y), there.y)
	for i in 30:
		if not get_tree().get_nodes_in_group("enemies").is_empty():
			break
		await get_tree().create_timer(0.1).timeout
	var shown := get_tree().get_nodes_in_group("enemies")
	_check("audio: a wolf is there", not shown.is_empty())
	if not shown.is_empty():
		player.global_position = shown[0].global_position + Vector3(2, 0, 0)
	await get_tree().create_timer(0.5).timeout
	_check("audio: combat theme near a wolf", director._targets["combat"] == 0.0)
	scene.queue_free()
	await get_tree().create_timer(0.25).timeout
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
