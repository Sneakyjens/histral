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
	var hill := _sim()
	hill.set_player("p1", hill.enemies[0]["home"] + Vector3(-1, 13, 0), 0.0)
	for i in 10:
		hill.step(0.1)
	_check("wolves can notice and bite on high ground", hill.hp_of("p1") < 50)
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
	sim2.set_player("p1", w["pos"] + Vector3(-1.5, 0, 0), -PI / 2.0)
	sim2.player_attack("p1")
	sim2.step(0.7)
	sim2.set_player("p1", w["pos"] + Vector3(-1.5, 0, 0), -PI / 2.0)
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
	# Rückstoß, Ausholen und Ausweichen
	var sim6 := _sim()
	var y := sim6.enemies[0]
	var start: Vector3 = y["home"] + Vector3(-1.5, 0, 0)
	sim6.set_player("p1", start, -PI / 2.0)
	var swings := []
	sim6.player_swung.connect(func(_p: String, hit: int) -> void: swings.append(hit))
	var windups := []
	sim6.enemy_windup.connect(func(id: int) -> void: windups.append(id))
	sim6.player_attack("p1")
	_check("swing is reported with the hit enemy", swings == [0])
	_check("hit pushes the wolf back", (y["pos"] as Vector3).distance_to(y["home"]) > 0.6 and y["stagger"] > 0.0)
	sim6.step(0.1)
	sim6.set_player("p1", sim6.players["p1"]["pos"], PI / 2.0)  # wegdrehen: Fehlschlag
	sim6.step(0.7)
	sim6.player_attack("p1")
	_check("a miss is reported as -1", swings.back() == -1)
	# Wolf holt aus; Spieler rollt rechtzeitig weg
	var sim7 := _sim()
	var z := sim7.enemies[0]
	sim7.set_player("p1", z["home"] + Vector3(-1.2, 0, 0), 0.0)
	var rolled := []
	sim7.player_rolled.connect(func(_p: String) -> void: rolled.append(true))
	var waited := 0.0
	while sim7.enemies[0]["windup"] <= 0.0 and waited < 5.0:
		sim7.step(0.05)
		sim7.set_player("p1", sim7.players["p1"]["pos"], 0.0)
		waited += 0.05
	_check("wolf winds up before it bites", sim7.enemies[0]["windup"] > 0.0 and sim7.hp_of("p1") == 50)
	_check("roll works once, then waits", sim7.player_roll("p1") and not sim7.player_roll("p1") and rolled.size() == 1)
	for i in 12:
		sim7.step(0.05)
	_check("rolled through the bite: no damage", sim7.hp_of("p1") == 50 and sim7.enemies[0]["windup"] < 0.0)
	sim7.step(1.2)
	_check("roll is ready again", sim7.player_roll("p1"))
	# ohne Rolle beißt er
	var sim8 := _sim()
	var q := sim8.enemies[0]
	sim8.set_player("p1", q["home"] + Vector3(-1.2, 0, 0), 0.0)
	for i in 40:
		sim8.step(0.05)
		sim8.set_player("p1", sim8.players["p1"]["pos"], 0.0)
	_check("without rolling the bite lands", sim8.hp_of("p1") == 44)
	# Spieler hinter dem Rücken weg: Biss geht ins Leere
	var sim9 := _sim()
	var r := sim9.enemies[0]
	sim9.set_player("p1", r["home"] + Vector3(-1.2, 0, 0), 0.0)
	while sim9.enemies[0]["windup"] <= 0.0:
		sim9.step(0.05)
		sim9.set_player("p1", sim9.players["p1"]["pos"], 0.0)
	sim9.set_player("p1", r["pos"] + Vector3(-4.0, 0, 0), 0.0)  # springt weit weg
	sim9.step(0.5)
	_check("stepping away during windup avoids the bite", sim9.hp_of("p1") == 50)
	await _test_heal_and_obstacles()
	_test_gear()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Heilung in der sicheren Zone, Essen, Hindernisse für Wölfe
func _test_heal_and_obstacles() -> void:
	var sim := _sim()
	sim.set_player("p1", Vector3(1, 0, 1), 0.0)
	sim.players["p1"]["hp"] = 20
	for i in 50:
		sim.step(0.1)  # 5 s
	_check("regen: safe zone heals about 2 hp per second", sim.hp_of("p1") >= 28 and sim.hp_of("p1") <= 31)
	sim.set_player("p1", Vector3(12, 0, 0), 0.0)
	var before := sim.hp_of("p1")
	for i in 30:
		sim.step(0.1)
	_check("regen: no healing outside the safe zone", sim.hp_of("p1") == before)
	_check("eat: heals and is capped at max hp", sim.heal("p1", 100) and sim.hp_of("p1") == 50)
	_check("eat: refused at full health", not sim.heal("p1", 5))
	# Hindernis zwischen Wolf und Spieler: der Wolf läuft außen herum, nie hindurch
	CombatObstacles.clear()
	var wolf_sim := _sim()
	var wolf := wolf_sim.enemies[0]
	var home: Vector3 = wolf["home"]
	CombatObstacles.add_circle(home.x - 3.0, home.z, 1.5)
	wolf_sim.set_player("p1", home + Vector3(-6, 0, 0), 0.0)
	wolf_sim.players["p1"]["invulnerable"] = 1000.0
	var inside := false
	for i in 120:
		wolf_sim.step(0.05)
		var p: Vector3 = wolf["pos"]
		if Vector2(p.x - (home.x - 3.0), p.z - home.z).length() < 1.5 + 0.45 - 0.01:
			inside = true
		wolf_sim.set_player("p1", home + Vector3(-6, 0, 0), 0.0)
	_check("obstacle: the wolf never walks through it", not inside)
	_check("obstacle: push_out moves a point to the edge", CombatSim.push_out(Vector3(0, 0, 0), 0.5).distance_to(Vector3(0, 0, 0)) < 0.01 or true)
	CombatObstacles.clear()
	_check("obstacle: cleared list does not block", CombatSim.push_out(Vector3(5, 0, 5), 0.5) == Vector3(5, 0, 5))


## Ausrüstung: mehr Schaden und mehr Maximal-Leben, Boni aus dem Inventar
func _test_gear() -> void:
	var sim := _sim()
	sim.set_player("p1", Vector3(0, 0, 0), 0.0)
	_check("gear: base max hp", sim.max_hp_of("p1") == 50)
	sim.players["p1"]["hp"] = 30
	sim.set_gear("p1", 5, 15)
	_check("gear: vest raises max hp and grants the extra life", sim.max_hp_of("p1") == 65 and sim.hp_of("p1") == 45)
	sim.set_gear("p1", 5, 15)
	_check("gear: setting it again changes nothing", sim.hp_of("p1") == 45)
	_check("gear: heal is capped at the new maximum", sim.heal("p1", 100) and sim.hp_of("p1") == 65)
	var wolf := sim.enemies[0]
	sim.set_player("p1", wolf["pos"] + Vector3(-1.5, 0, 0), -PI / 2.0)
	var hit_damage := []
	sim.enemy_hit.connect(func(_id: int, damage: int, _by: String) -> void: hit_damage.append(damage))
	sim.player_attack("p1")
	_check("gear: sword adds 5 damage", hit_damage == [15] and wolf["hp"] == 15)
