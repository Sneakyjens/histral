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
	_check("audio: three music tracks are loaded", director._tracks.size() == 3)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	player.global_position = Vector3(0, 0, 1)
	await get_tree().create_timer(0.3).timeout
	_check("audio: village theme in the village", director._targets["village"] == 0.0 and director._targets["valley"] < -50.0)
	player.global_position = Vector3(0, 0, -16)
	await get_tree().create_timer(0.3).timeout
	_check("audio: valley theme outside", director._targets["valley"] == 0.0 and director._targets["village"] < -50.0)
	player.global_position = get_tree().get_nodes_in_group("enemies")[0].global_position + Vector3(2, 0, 0) if not get_tree().get_nodes_in_group("enemies").is_empty() else Vector3(11, 0, 9)
	await get_tree().create_timer(0.5).timeout
	_check("audio: combat theme near a wolf", director._targets["combat"] == 0.0)
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
