extends Node
## Der Spieler steht auf dem Gelände und kommt bis ins Wolfsgebiet (bis ~90 m); die Wand steht erst dahinter.
## godot --headless --path . --quit-after 3600 res://tests/terrain_walk_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	await get_tree().process_frame
	World.reset()
	var scene := (load("res://scenes/main3d.tscn") as PackedScene).instantiate()
	add_child(scene)
	await _frames(5)
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	for spot: Vector2 in [Vector2(45, 10), Vector2(0, -65), Vector2(-70, 40), Vector2(80, 80)]:
		var h := Terrain3D.height(spot.x, spot.y)
		player.global_position = Vector3(spot.x, h + 1.0, spot.y)
		await _frames(30)
		_check("player stands on the ground at %s (y %.1f, terrain %.1f)" % [spot, player.global_position.y, h], absf(player.global_position.y - h) < 1.0)
	# laufen: von (40, 0) nach +x bis 85 m; die Wand (98) darf nicht vorher blocken
	player.global_position = Vector3(40, Terrain3D.height(40, 0) + 1.0, 0)
	await _frames(10)
	for i in 120:
		player.velocity = Vector3(6.0, player.velocity.y, 0)
		player.move_and_slide()
		await get_tree().physics_frame
	_check("the wolf region is reachable (x %.1f)" % player.global_position.x, player.global_position.x > 60.0)
	scene.queue_free()
	await get_tree().create_timer(0.25).timeout
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(_failures)
