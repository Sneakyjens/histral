extends Node
## Am Boden und Aufhelfen: Regeln im Kampf, Kräuter und Übung in der Welt, Trennen, Haltung der Figur.
## godot --headless --path . --quit-after 2200 res://tests/revive_test.tscn

const STEP := 0.1
var _failures := 0
var _config: Dictionary


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


## a liegt gleich, b steht daneben, weit weg vom Dorf
func _sim(apart := 1.5, wolf := false) -> CombatSim:
	var config := _config.duplicate(true)
	config["spawns"] = []
	var sim := CombatSim.new(config)
	if wolf:
		sim.add_enemy("wolf", Vector3(40, 0, 41.2), {"permanent": true})
	sim.set_player("a", Vector3(40, 0, 40), 0.0)
	sim.set_player("b", Vector3(40 + apart, 0, 40), 0.0)
	return sim


func _pass(sim: CombatSim, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		sim.step(STEP)


func _ready() -> void:
	_config = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/combat.json"))
	_falling()
	_wolves()
	_helping()
	_leaving()
	_world_side()
	await _scene()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _falling() -> void:
	var sim := _sim()
	sim.remove_player("b")
	sim._hurt_player("a", 99)
	_check("alone you wake up in the village at once, as before", not sim.is_down("a") and sim.hp_of("a") == 50 and sim.players["a"]["pos"] == Vector3(0, 0, 3) and sim.players["a"]["respawned"])
	sim = _sim(39.0)
	sim._hurt_player("a", 99)
	_check("a friend within reach of a shout: you fall", sim.is_down("a") and sim.hp_of("a") == 0)
	sim = _sim(41.0)
	sim._hurt_player("a", 99)
	_check("a friend too far away does not count", not sim.is_down("a"))
	sim = _sim()
	sim._hurt_player("a", 99)
	sim._hurt_player("b", 99)
	_check("a friend on the ground does not count either", sim.is_down("a") and not sim.is_down("b"))
	# Nichts geht mehr
	sim = _sim()
	sim._hurt_player("a", 99)
	sim.set_player("a", Vector3(5, 0, 5), 2.0)
	_check("lying down you cannot move", sim.players["a"]["pos"] == Vector3(40, 0, 40))
	var swung := [0]
	sim.player_swung.connect(func(_who: String, _hit: int) -> void: swung[0] += 1)
	_check("nor strike, roll, eat or be bitten", sim.player_attack("a") == -1 and swung[0] == 0 and not sim.player_roll("a") and not sim.heal("a", 20) and sim.hp_of("a") == 0)
	sim.set_gear("a", 0, 15)
	sim._hurt_player("a", 5)
	_check("a new vest does not lift you up", sim.is_down("a") and sim.hp_of("a") == 0)
	_check("herbs from afar do not either", sim.patient_for("b", 4.0) == "")
	_pass(sim, 29.0)
	_check("you wait half a minute", sim.is_down("a"))
	_pass(sim, 1.5)
	_check("then you wake up in the village", not sim.is_down("a") and sim.hp_of("a") == 65 and sim.players["a"]["respawned"])
	sim = _sim()
	_check("giving up means nothing while you stand", not sim.give_up("a") and not sim.players["a"].get("respawned", false))
	sim._hurt_player("a", 99)
	_check("on the ground it takes you home at once", sim.give_up("a") and sim.hp_of("a") == 50 and sim.players["a"]["pos"] == Vector3(0, 0, 3))


func _wolves() -> void:
	var sim := _sim(12.0, true)
	sim.step(STEP)
	sim.enemies[0]["windup"] = 0.2
	sim.enemies[0]["target"] = "a"
	sim._hurt_player("a", 99)
	var hits := [0]
	sim.player_hit.connect(func(_who: String, _amount: int) -> void: hits[0] += 1)
	_pass(sim, 3.0)
	_check("a wolf leaves the fallen alone, even in mid-leap", hits[0] == 0 and sim.is_down("a") and float(sim.enemies[0]["windup"]) <= 0.0)
	# Rudel
	var config := _config.duplicate(true)
	config["spawns"] = []
	sim = CombatSim.new(config)
	for i in 4:
		sim.add_enemy("leader" if i == 0 else "wolf", Vector3(44 + i, 0, 40 + i), {"permanent": true, "pack": 7})
	sim.set_player("a", Vector3(40, 0, 40), 0.0)
	sim.set_player("b", Vector3(40, 0, 45), 0.0)
	sim.step(STEP)
	sim._hurt_player("a", 99)
	sim.players["b"]["invulnerable"] = 99.0
	sim.step(STEP)
	_check("the pack turns to the one still standing", sim.enemies.all(func(e: Dictionary) -> bool: return e["prey"] == "b"))


func _helping() -> void:
	var sim := _sim()
	var raised := []
	var broken := []
	sim.player_revived.connect(func(by: String, who: String) -> void: raised.append([by, who]))
	sim.help_broken.connect(func(by: String, _who: String) -> void: broken.append(by))
	_check("nobody to help while all stand", sim.start_help("b") == "")
	sim._hurt_player("a", 99)
	_check("the fallen cannot help themselves", sim.start_help("a") == "")
	_check("a friend close by can", sim.start_help("b") == "a")
	_pass(sim, 2.5)
	var view: Dictionary = sim.fallen_snapshot()[0]
	_check("others see who helps and how far it is", view["by"] == "b" and view["done"] > 0.7 and view["done"] < 0.95)
	_check("meanwhile the clock stands still", view["left"] == 30.0)
	_pass(sim, 0.7)
	_check("three seconds and you stand again, weak", raised == [["b", "a"]] and not sim.is_down("a") and sim.hp_of("a") == 15 and not sim.players["a"].get("respawned", false) and sim.players["a"]["pos"] == Vector3(40, 0, 40))
	sim._hurt_player("a", 99)
	_check("a moment of grace afterwards", sim.hp_of("a") == 15)
	# Unterbrechen
	for way: String in ["bite", "walk", "strike", "roll", "release"]:
		sim = _sim()
		broken.clear()
		sim.help_broken.connect(func(by: String, _who: String) -> void: broken.append(by))
		sim._hurt_player("a", 99)
		sim.start_help("b")
		_pass(sim, 2.0)
		match way:
			"bite": sim._hurt_player("b", 3)
			"walk": sim.set_player("b", Vector3(43, 0, 40), 0.0)
			"strike": sim.player_attack("b")
			"roll": sim.player_roll("b")
			"release": sim.stop_help("b")
		_pass(sim, 1.5)
		_check("%s breaks it off" % way, sim.is_down("a") and str(sim.fallen_snapshot()[0]["by"]).is_empty() and (broken == ["b"]) == (way in ["bite", "walk"]))
		sim.set_player("b", Vector3(41.5, 0, 40), 0.0)
		sim.start_help("b")
		_pass(sim, 2.0)
		_check("%s: and it starts from the beginning" % way, sim.is_down("a"))
	sim = _sim(2.6)
	sim._hurt_player("a", 99)
	_check("too far away to help", sim.start_help("b") == "")
	# Können
	sim = _sim()
	sim.players["b"]["help_percent"] = 60
	sim.players["b"]["help_health"] = 30
	sim._hurt_player("a", 99)
	sim.start_help("b")
	_pass(sim, 2.0)
	_check("a healer is faster and does it better", not sim.is_down("a") and sim.hp_of("a") == 30)
	# Zu zweit helfen
	sim = _sim()
	sim.set_player("c", Vector3(39, 0, 40), 0.0)
	sim._hurt_player("a", 99)
	raised.clear()
	sim.player_revived.connect(func(by: String, who: String) -> void: raised.append([by, who]))
	sim.start_help("b")
	sim.step(STEP)
	sim.start_help("c")
	_pass(sim, 4.0)
	_check("two helpers raise you once, both are free afterwards", raised == [["b", "a"]] and not sim.players["b"].has("helps") and not sim.players["c"].has("helps"))


func _leaving() -> void:
	var sim := _sim()
	sim._hurt_player("a", 99)
	sim.start_help("b")
	sim.step(STEP)
	sim.remove_player("b")
	_pass(sim, 31.0)
	_check("the helper leaves: you still wake up in time", not sim.is_down("a") and sim.hp_of("a") == 50)
	sim = _sim()
	sim._hurt_player("a", 99)
	sim.start_help("b")
	sim.remove_player("a")
	_pass(sim, 1.0)
	_check("the fallen leaves: the helper is free", not sim.players["b"].has("helps") and sim.fallen_snapshot().is_empty())
	sim._hurt_player("b", 10)
	_check("and still fights on", sim.hp_of("b") == 40)


func _world_side() -> void:
	World.reset()
	var s := World.state
	var c := World.content
	var bag: Dictionary = TradeRules.wallet(s, c, "p1")["items"]
	_check("without herbs there is nothing extra", World.note_revive("p1", "c_b", 15) == 0)
	bag["herbs"] = 1
	_check("a bundle of herbs helps", World.note_revive("p1", "c_b", 15) == 20 and not bag.has("herbs"))
	var last: Dictionary = s.events[-1]
	_check("the valley remembers", last["type"] == "revive" and last["actor"] == "p1" and last["target"] == "c_b" and last["data"]["heal"] == 35)
	_check("helping up teaches healing", Skills.xp(s, c, "p1", "healing") == 30)
	var effect: Dictionary = c.skills["skills"]["healing"]["effect"]
	_check("every level counts", range(1, 6).all(func(i: int) -> bool: return effect["revive"][i] > effect["revive"][i - 1] and effect["revive_percent"][i] < effect["revive_percent"][i - 1]) and int(effect["revive"][0]) == int(_config["revive"]["health"]))
	var parts := StateSync.split(s.to_dict(), ["p1", "c_b", "c_x"], true)
	_check("strangers do not see it in their data", not parts["own"]["c_x"].has("events") and parts["own"]["c_b"].has("events"))


## In der echten Szene: Haltung, Sperren, Speichern
func _scene() -> void:
	World.reset()
	World._clock.paused = true
	World.state.wolves = []
	World.state.packs = []
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(0.4).timeout
	var combat := scene.get_node("Combat") as CombatController
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var at := Vector3(30, Terrain3D.height(30, 0) + 0.05, 0)
	player.global_position = at
	await get_tree().create_timer(0.2).timeout
	combat.sim._hurt_player("p1", 99)
	await get_tree().create_timer(0.2).timeout
	_check("solo is as it was", not player.down and player.global_position.distance_to(Vector3(0, 0, 3)) < 1.0 and combat._my_hp == 50)
	player.global_position = at
	await get_tree().create_timer(0.2).timeout
	combat.sim.players["p1"]["invulnerable"] = 0.0
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	box.open("Elda", ["Hello."] as Array[String])
	var book := get_tree().get_first_node_in_group("journal_book")
	book._switch(KEY_M)
	_check("the map is open", book.is_showing())
	combat.sim.players["p1"]["down"] = 30.0  # als wäre jemand in der Nähe gewesen
	combat.sim.players["p1"]["hp"] = 0
	await get_tree().create_timer(0.3).timeout
	var figure: Figure3D = player.figure()
	_check("the figure lies down", player.down and figure._posture == "down" and figure._animations.assigned_animation == "Death01")
	_check("falling ends a conversation", not box.is_open)
	_check("and folds the map, so E works", not book.is_showing() and not combat._hands_full())
	_check("the prompt says how to go on", combat._prompt.title().begins_with("You are down"))
	figure.play_hit()
	figure.set_airborne(true)
	_check("nothing makes the figure jump up", figure._animations.assigned_animation == "Death01")
	TradeRules.wallet(World.state, World.content, "p1")["items"]["bread"] = 1
	Net.send_command({"cmd": "use", "item": "bread"})
	_check("no eating on the ground", TradeRules.count(World.state, World.content, "p1", "bread") == 1)
	combat._record("p1")
	var saved: Dictionary = World.state.players["p1"]
	_check("a save made now continues in the village", saved["hp"] == 50 and Vector2(saved["pos"][0], saved["pos"][2]).distance_to(Vector2(0, 3)) < 0.1)
	# E gehalten: selbst aufgeben
	Input.action_press("interact")
	await get_tree().create_timer(0.5).timeout
	_check("a short press does not send you home", player.down)
	await get_tree().create_timer(1.2).timeout
	Input.action_release("interact")
	_check("holding E does", not player.down and player.global_position.distance_to(Vector3(0, 0, 3)) < 1.0 and combat._my_hp == 50)
	_check("and the prompt is gone", combat._prompt.title().is_empty())
	await get_tree().create_timer(1.6).timeout
	_check("the figure is on its feet", figure._posture == "" and figure._animations.current_animation == "Idle")
	# Neues Spiel, während man liegt
	combat.sim.players["p1"]["down"] = 30.0
	await get_tree().create_timer(0.1).timeout
	World.new_game()
	await get_tree().create_timer(0.2).timeout
	_check("a new game does not begin on the ground", not player.down and combat._my_hp == 50)
	scene.queue_free()
	await get_tree().create_timer(0.6).timeout  # die Tonspuren der Szene enden erst nach dem nächsten Mischen
