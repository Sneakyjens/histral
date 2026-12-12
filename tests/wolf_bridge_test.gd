extends Node
## Natur-Wölfe werden in Spielernähe zu Gegnern und zurückgeschrieben; Tod ist endgültig.
## godot --headless --path . --quit-after 3600 res://tests/wolf_bridge_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/combat.json"))
	config["spawns"] = []
	var sim := CombatSim.new(config)
	var state := WorldState.new()
	state.seed = 3
	Ecology.ensure(state, 36)
	state.wolves = []
	state.packs = []
	Fauna.fauna_seq_bump(state)
	var near_wolf: Dictionary = Fauna.spawn_wolf_for_test(state, 0, 40, Vector2i(300, 100))
	var far_wolf: Dictionary = Fauna.spawn_wolf_for_test(state, 1, 40, Vector2i(-850, 800))
	var pup: Dictionary = Fauna.spawn_wolf_for_test(state, 0, 3, Vector2i(310, 110))
	near_wolf["hunger"] = 80
	var bridge := WolfBridge.new(sim, state)
	sim.set_player("p1", Vector3(0, 0, 0), 0.0)
	bridge.update()
	_check("wolf within 60 m becomes an enemy", bridge.live_count() == 1 and sim.enemies.size() == 1)
	_check("far wolf and pup stay numbers", int(far_wolf["live"]) == 0 and int(pup["live"]) == 0)
	_check("enemy carries the wolf's name and hunger-based aggro", sim.enemies[0]["name"] == Fauna.wolf_name(int(near_wolf["id"])) and float(sim.enemies[0]["aggro"]) > 8.0)
	_check("live wolf is flagged", int(near_wolf["live"]) == 1)

	# Tageslauf bewegt einen lebenden Wolf nicht
	var before_x := int(near_wolf["x"])
	state.tick = 36 * 3 + 1
	Fauna.daily(state, 36)
	_check("daily life does not teleport a live wolf", int(near_wolf["x"]) == before_x)

	# Spieler läuft weit weg: Zurückschreiben, Gegner verschwindet
	sim.enemies[0]["pos"] = Vector3(31.0, 0.0, 12.0)
	sim.set_player("p1", Vector3(-70, 0, -70), 0.0)
	bridge.update()
	_check("far from the player the enemy is written back and gone", sim.enemies[0]["gone"] and bridge.live_count() == 0 and int(near_wolf["x"]) == 310 and int(near_wolf["z"]) == 120 and int(near_wolf["live"]) == 0)
	_check("a gone enemy is not in the way (not hit)", sim.enemy_snapshot()[0]["gone"] == true)

	# Zurückkehren: Slot wird wiederverwendet, Leben bleibt
	near_wolf["hp"] = 12
	sim.set_player("p1", Vector3(30, 0, 10), 0.0)
	bridge.update()
	_check("returning materializes again in the same slot with saved hp", bridge.live_count() == 1 and sim.enemies.size() == 1 and sim.enemies[0]["hp"] == 12)

	# Töten: Bestand verliert den Wolf, kein Respawn
	sim.enemy_died.connect(func(id: int, _k: String, _l: int) -> void: bridge.on_enemy_died(id))
	var wolves_before := state.wolves.size()
	sim.enemies[0]["pos"] = Vector3(30.0, 0.0, 9.0)
	sim.set_player("p1", Vector3(30, 0, 10), 0.0)
	sim.players["p1"]["facing"] = 0.0  # blickt nach -z, Wolf liegt bei -z
	for i in 5:
		sim.step(1.0)
		sim.enemies[0]["pos"] = Vector3(30.0, 0.0, 9.0)
		sim.player_attack("p1")
	_check("wolf died in the sim", float(sim.enemies[0]["dead_for"]) >= 0.0)
	_check("killed wolf is removed from the world state for good", state.wolves.size() == wolves_before - 1 and not state.wolves.any(func(w: Dictionary) -> bool: return int(w["id"]) == int(near_wolf["id"])))
	_check("nature log tells about it", state.nature_log.any(func(e: Dictionary) -> bool: return str(e["text"]).contains("killed by a traveller")))
	for i in 40:
		sim.step(1.0)
	_check("no respawn after a long time", float(sim.enemies[0]["dead_for"]) >= 30.0 and sim.enemies[0]["hp"] == 0)
	bridge.update()
	_check("corpse disappears after a while", sim.enemies[0]["gone"] and bridge.live_count() == 0)

	# Neu geladener Spielstand: live-Flags werden zurückgesetzt
	far_wolf["live"] = 1
	var again := WolfBridge.new(sim, state)
	_check("after load, live flags start at zero", int(far_wolf["live"]) == 0 and again.live_count() == 0)

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(_failures)
