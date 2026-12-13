extends Node
## Kampf in der echten 3D-Szene (solo): Wolf besiegen, Beute, Tod und Wiederbeleben.
##   godot --headless --path . --quit-after 3600 res://tests/combat3d_test.tscn
var _failures := 0


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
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
	var combat := scene.get_node("Combat") as CombatController
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	# Natur-Wölfe an feste Orte setzen; die Brücke macht sie zu Gegnern
	World.state.wolves = []
	World.state.packs = []
	Fauna.fauna_seq_bump(World.state)
	Fauna.spawn_wolf_for_test(World.state, 0, 40, Vector2i(110, 90))
	Fauna.spawn_wolf_for_test(World.state, 1, 40, Vector2i(-110, 80))
	combat._bridge_wait = 0.0
	await _frames(4)
	var wolf: Dictionary = combat.sim.enemies[0]
	var coins := TradeRules.coins(World.state, World.content, "p1")
	player.global_position = wolf["pos"] + Vector3(-1.4, 0, 0)
	player._figure.rotation.y = -PI / 2.0
	await _frames(2)
	for i in 3:
		combat._attack_ready_msec = 0
		player.global_position = wolf["pos"] + Vector3(-1.4, 0, 0)
		combat.attack_local()
		await get_tree().create_timer(0.7).timeout
		player.global_position = wolf["pos"] + Vector3(-1.4, 0, 0)
		combat.sim.players["p1"]["invulnerable"] = 100.0
	_check("wolf is dead after three hits", wolf["hp"] == 0)
	_check("loot reached the wallet", TradeRules.coins(World.state, World.content, "p1") == coins + 3)
	_check("dead wolf lies there for a moment", combat._views[0].visible)
	await get_tree().create_timer(2.6).timeout
	_check("wolf is hidden in the scene", not combat._views[0].visible)
	# Tod: Spieler lässt sich beißen
	combat.sim.players["p1"]["invulnerable"] = 0.0
	combat.sim.players["p1"]["hp"] = 1
	var other: Dictionary = combat.sim.enemies[1]
	player.global_position = other["home"] + Vector3(-1.0, 0, 0)
	await get_tree().create_timer(2.0).timeout
	_check("player woke up in the village", player.global_position.distance_to(Vector3(0, 0, 3)) < 1.0)
	_check("health restored", combat.sim.hp_of("p1") == 50)
	scene.queue_free()
	await get_tree().create_timer(0.25).timeout
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
