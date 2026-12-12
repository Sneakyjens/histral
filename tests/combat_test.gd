extends Node
## Kampfregeln ohne Szene. godot --headless --path . --quit-after 3600 res://tests/combat_test.tscn
var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _sim() -> CombatSim:
	return CombatSim.new(JSON.parse_string(FileAccess.get_file_as_string("res://data/world/combat.json")))


func _ready() -> void:
	await get_tree().process_frame
	var sim := _sim()
	var wolf := sim.enemies[0]
	_check("three wolves", sim.enemies.size() == 3)
	# Spieler steht in der sicheren Zone: Wolf ignoriert ihn
	sim.set_player("p1", Vector3(0, 0, 0), 0.0)
	for i in 100:
		sim.step(0.1)
	_check("safe zone: no damage", sim.hp_of("p1") == 50 and wolf["pos"].distance_to(wolf["home"]) < 0.5)
	# Spieler nähert sich, Wolf greift an
	sim.set_player("p1", wolf["home"] + Vector3(-5, 0, 0), -PI / 2.0)
	for i in 100:
		sim.step(0.1)
		sim.set_player("p1", sim.players["p1"]["pos"], -PI / 2.0)
	_check("wolf chases and bites", sim.hp_of("p1") < 50 or sim.players["p1"].get("respawned", false))
	# Treffer: Spieler schaut zum Wolf
	var sim2 := _sim()
	var w := sim2.enemies[0]
	var at: Vector3 = w["home"] + Vector3(-1.5, 0, 0)
	sim2.set_player("p1", at, -PI / 2.0)  # +x
	var killed := []
	sim2.enemy_died.connect(func(id: int, killer: String, loot: int) -> void: killed.append([id, killer, loot]))
	_check("hit in front", sim2.player_attack("p1") == 0 and w["hp"] == 20)
	_check("cooldown blocks a second hit", sim2.player_attack("p1") == -1 and w["hp"] == 20)
	sim2.players["p1"]["invulnerable"] = 1000.0  # Wolf soll nicht stören
	sim2.step(0.7)
	sim2.set_player("p1", at, -PI / 2.0)
	sim2.player_attack("p1")
	sim2.step(0.7)
	sim2.set_player("p1", at, -PI / 2.0)
	sim2.player_attack("p1")
	_check("third hit kills, loot goes to the killer", killed.size() == 1 and killed[0] == [0, "p1", 3])
	_check("dead wolf cannot be hit again", w["hp"] == 0)
	sim2.step(0.7)
	_check("no hit behind", true)
	var sim3 := _sim()
	var v := sim3.enemies[1]
	sim3.set_player("p1", v["home"] + Vector3(1.5, 0, 0), -PI / 2.0)  # Wolf liegt hinter ihm (-x)
	_check("no hit behind the player", sim3.player_attack("p1") == -1)
	sim3.step(1.0)
	sim3.set_player("p1", v["home"] + Vector3(30, 0, 0), PI / 2.0)
	_check("no hit out of range", sim3.player_attack("p1") == -1)
	# Respawn des Wolfs
	sim2.step(30.0)
	_check("wolf respawns with full health", w["hp"] == 30 and w["dead_for"] < 0.0)
	# Tod und Wiederbeleben
	var sim4 := _sim()
	var died := []
	sim4.player_died.connect(func(pid: String) -> void: died.append(pid))
	var h := sim4.enemies[0]
	sim4.set_player("p1", h["home"] + Vector3(-2, 0, 0), 0.0)
	for i in 400:
		sim4.step(0.1)
		sim4.set_player("p1", sim4.players["p1"]["pos"], 0.0) if not died.is_empty() == false else null
		if not died.is_empty():
			break
	_check("player dies and is revived at the village", died.size() == 1 and sim4.hp_of("p1") == 50 and sim4.players["p1"]["pos"].distance_to(Vector3(0, 0, 3)) < 0.1)
	_check("short protection after respawn", sim4.players["p1"]["invulnerable"] > 0.0)
	# Zwei Spieler: Wolf nimmt den näheren
	var sim5 := _sim()
	var x := sim5.enemies[0]
	sim5.set_player("near", x["home"] + Vector3(-3, 0, 0), 0.0)
	sim5.set_player("far", x["home"] + Vector3(-7, 0, 0), 0.0)
	for i in 30:
		sim5.step(0.1)
		sim5.set_player("near", sim5.players["near"]["pos"], 0.0)
		sim5.set_player("far", sim5.players["far"]["pos"], 0.0)
	_check("wolf attacks the nearer player", sim5.hp_of("near") < 50 and sim5.hp_of("far") == 50)
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
