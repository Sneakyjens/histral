extends Node
## Rudelkampf: Rufen, Abwechseln, Leitwolf, Flucht. Nachgespielte Kämpfe allein und als Gruppe.
## godot --headless --path . --quit-after 3600 res://tests/pack_test.tscn

const STEP := 1.0 / 30.0
const RUNS := 30
var _failures := 0
var _config: Dictionary
var _starts := {}  # Welt -> Wölfe ihres ersten Rudels


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


## Ein Rudel mit Leitwolf bei (40, 40); alle Wölfe satt genug, um normal aufzupassen
func _sim(wolves := 4) -> CombatSim:
	var config := _config.duplicate(true)
	config["spawns"] = []
	var sim := CombatSim.new(config)
	for i in wolves:
		sim.add_enemy("leader" if i == 0 else "wolf", Vector3(40.0 + (i % 2) * 2.5, 0, 40.0 + i * 1.8), {"permanent": true, "pack": 7})
	return sim


## Das Rudel, mit dem eine neue Welt wirklich beginnt: Fauna stellt es auf, WolfBridge holt es in den Kampf.
## Nur der Ort ist verschoben, damit alle auf derselben freien Fläche kämpfen.
func _start_pack(world: int) -> CombatSim:
	if not _starts.has(world):
		var s := WorldState.new()
		s.seed = world
		Ecology.ensure(s, 36)
		var from := _sim(0)
		var den := Vector3(int(s.packs[0]["dx"]) / 10.0, 0, int(s.packs[0]["dz"]) / 10.0)
		from.set_player("probe", den, 0.0)
		WolfBridge.new(from, s).update()
		var wolves := []
		for e in from.enemies:
			if int(e["pack"]) == int(s.packs[0]["id"]):
				wolves.append([e["kind"], e["pos"] - den + Vector3(41, 0, 43), {"permanent": true, "pack": 7, "aggro": e["aggro"]}])
		_starts[world] = wolves
	var sim := _sim(0)
	for wolf: Array in _starts[world]:
		sim.add_enemy(wolf[0], wolf[1], wolf[2])
	return sim


## Einfacher Kämpfer: läuft zum Ziel, schlägt, weicht sechs von zehn Bissen aus und zögert
## zwischen den Schlägen bis zu 0,25 s. helps: "" = Gefallene wachen gleich im Dorf auf, "calm" = die anderen
## helfen auf, wenn kein Wolf nah ist, "always" = sofort, auch mitten im Kampf. Fester Zufall je Lauf, damit das Ergebnis wiederholbar ist.
func _fight(sim: CombatSim, roles: Array, gear := [0, 0], seconds := 90.0, run := 0, helps := "") -> Dictionary:
	var left := [0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + run
	var from := rng.randf() * TAU
	var fallen := {}
	var bots := []
	for i in roles.size():
		bots.append({"id": "b%d" % i, "role": roles[i], "pos": Vector3(41 + cos(from + i * 0.25) * 13.0, 0, 43 + sin(from + i * 0.25) * 13.0), "rng": rng})
		sim.set_player("b%d" % i, bots[i]["pos"], 0.0)
		sim.set_gear("b%d" % i, gear[0], gear[1])
	var broken := [false]
	sim.pack_broken.connect(func(_p: int, _l: int, _h: Array) -> void: broken[0] = true)
	sim.player_died.connect(func(who: String) -> void: fallen[who] = true)
	var raised := [0, 0]
	sim.player_revived.connect(func(_by: String, _who: String) -> void: raised[0] += 1)
	sim.help_broken.connect(func(_by: String, _who: String) -> void: raised[1] += 1)
	if helps.is_empty():
		sim.player_downed.connect(sim.give_up)
	var t := 0.0
	var lies := func(bot: Dictionary) -> bool: return sim.is_down(bot["id"])
	while t < seconds and (not broken[0] or bots.any(lies)) and fallen.size() < bots.size():
		t += STEP
		for bot: Dictionary in bots:
			if fallen.has(bot["id"]):
				sim.remove_player(bot["id"])
				continue
			if not helps.is_empty() and _rescue(sim, bot, helps):
				continue
			_move(sim, bot)
		sim.step(STEP)
	for bot: Dictionary in bots:
		left[0] += sim.hp_of(bot["id"]) if not fallen.has(bot["id"]) else 0
	return {"left": left[0], "won": broken[0], "fallen": fallen.size(), "time": t, "raised": raised[0], "broken": raised[1]}


## Zum Gefallenen gehen und aufhelfen. false = lieber weiterkämpfen
func _rescue(sim: CombatSim, bot: Dictionary, helps: String) -> bool:
	if sim.is_down(bot["id"]):
		return true
	var me: Vector3 = bot["pos"]
	var friends := sim.fallen_snapshot()
	if friends.is_empty():
		return false
	var near := sim.enemies.any(func(e: Dictionary) -> bool: return sim._alive(e) and CombatSim._ground_distance(e["pos"], me) < 4.5)
	if near and helps == "calm":
		return false
	var way: Vector3 = friends[0]["pos"] - me
	way.y = 0.0
	if way.length() > 1.5:
		bot["pos"] = me + way.normalized() * 3.7 * STEP
		sim.set_player(bot["id"], bot["pos"], atan2(-way.x, -way.z))
	elif not sim.players[bot["id"]].has("helps"):
		sim.start_help(bot["id"])
	return true


func _move(sim: CombatSim, bot: Dictionary) -> void:
	var me: Vector3 = bot["pos"]
	var target := {}
	var best := INF
	for enemy in sim.enemies:
		if enemy["gone"] or float(enemy["dead_for"]) >= 0.0:
			continue
		var d := CombatSim._ground_distance(me, enemy["pos"])
		if bot["role"] == "hunter" and enemy["kind"] == "leader":
			d -= 100.0
		if d < best:
			best = d
			target = enemy
		if enemy["target"] == bot["id"] and float(enemy["windup"]) > 0.0 and float(enemy["windup"]) < 0.18 and float(enemy["windup"]) + STEP >= 0.18:
			if (bot["rng"] as RandomNumberGenerator).randf() < 0.6:
				if sim.player_roll(bot["id"]):
					bot["busy"] = 0.45  # wer rollt, schlägt nicht
	if target.is_empty():
		return
	var way: Vector3 = target["pos"] - me
	way.y = 0.0
	if way.length() > 1.9:
		bot["pos"] = me + way.normalized() * 3.7 * STEP
	sim.set_player(bot["id"], bot["pos"], atan2(-way.x, -way.z))
	bot["busy"] = float(bot.get("busy", 0.0)) - STEP
	if way.length() < 2.3 and float(bot["busy"]) <= 0.0:
		if sim.player_attack(bot["id"]) >= 0:
			bot["busy"] = 0.6 + (bot["rng"] as RandomNumberGenerator).randf() * 0.25


func _ready() -> void:
	_config = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/combat.json"))
	for arg in OS.get_cmdline_user_args():  # Abstimmung: -- set=pack.howl_heal=14
		if arg.begins_with("set="):
			var part := arg.trim_prefix("set=").split("=")
			var spot := part[0].split(".")
			var group: Dictionary = _config["pack"] if spot[0] == "pack" else _config["enemies"][spot[0]]
			group[spot[1]] = float(part[1])
	for arg in OS.get_cmdline_user_args():  # Messen auf mehr Welten: -- runs=120
		if arg.begins_with("runs="):
			_measure(int(arg.trim_prefix("runs=")))
			get_tree().quit()
			return
	_behaviour()
	_encounters()
	_flight()
	_gaps()
	_world_side()
	_balance()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _behaviour() -> void:
	var sim := _sim()
	sim.set_player("a", Vector3(33.5, 0, 40), 0.0)
	sim.step(STEP)
	_check("one wolf sees you, all of them come", sim.enemies.all(func(e: Dictionary) -> bool: return e["prey"] == "a"))
	var most := 0
	var ringed := 0
	for i in 300:
		sim.players["a"]["hp"] = 50
		sim.players["a"]["pos"] = Vector3(33.5, 0, 40)
		sim.step(STEP)
		most = maxi(most, sim.enemies.filter(func(e: Dictionary) -> bool: return float(e["windup"]) > 0.0).size())
		var sides := {}
		for e in sim.enemies:
			sides[int(e["pos"].x > 33.5) * 2 + int(e["pos"].z > 40.0)] = true
		ringed = maxi(ringed, sides.size())
	_check("never more than three bite at once (%d)" % most, most >= 2 and most <= 3)
	_check("they surround you (%d sides)" % ringed, ringed >= 3)
	_check("the leader keeps his distance", CombatSim._ground_distance(sim.enemies[0]["pos"], Vector3(33.5, 0, 40)) > 5.0)
	# Heulen
	sim = _sim()
	var began := [0]
	var done := [0]
	sim.leader_howls.connect(func(_id: int) -> void: began[0] += 1)
	sim.leader_howled.connect(func(_id: int) -> void: done[0] += 1)
	sim.enemies[1]["hp"] = 10
	sim.set_player("a", Vector3(33.5, 0, 40), 0.0)
	for i in 180:
		sim.players["a"]["hp"] = 50
		sim.step(STEP)
	_check("an undisturbed howl heals the pack", began[0] == 1 and done[0] == 1 and int(sim.enemies[1]["hp"]) == 10 + int(_config["pack"]["howl_heal"]))
	sim = _sim()
	sim.leader_howls.connect(func(_id: int) -> void: began[0] += 1)
	sim.leader_howled.connect(func(_id: int) -> void: done[0] += 1)
	began[0] = 0
	done[0] = 0
	sim.set_player("a", Vector3(33.5, 0, 40), 0.0)
	for i in 180:
		sim.players["a"]["hp"] = 50
		if began[0] == 1 and float(sim.enemies[0]["howl"]) > 0.0:
			var at: Vector3 = sim.enemies[0]["pos"]
			sim.set_player("a", at + Vector3(0, 0, 1.5), 0.0)
			sim.player_attack("a")
		sim.step(STEP)
	_check("a blow cuts the howl short", began[0] == 1 and done[0] == 0)
	# Wer zuschlägt, zieht das Rudel auf sich
	sim = _sim()
	sim.set_player("a", Vector3(34, 0, 42), 0.0)
	sim.set_player("b", Vector3(36, 0, 44.5), 0.0)
	sim.step(STEP)
	var before := sim.enemies.filter(func(e: Dictionary) -> bool: return e["prey"] == "a").size()
	_strike(sim, "a", 3)
	sim.step(STEP)
	var after := sim.enemies.filter(func(e: Dictionary) -> bool: return e["prey"] == "a").size()
	_check("a fighter can draw the pack away from a friend (%d to %d)" % [before, after], after > before)
	# Leitwolf fällt
	sim = _sim()
	var helpers := []
	sim.pack_broken.connect(func(_p: int, _l: int, who: Array) -> void: helpers.append(who))
	sim.set_player("a", Vector3(38.5, 0, 40), -PI / 2.0)
	sim.set_player("b", Vector3(40.9, 0, 46), 0.0)
	sim.step(STEP)
	_strike(sim, "b", 3)
	sim.enemies[0]["hp"] = 5
	sim.enemies[0]["pos"] = Vector3(40, 0, 40)
	sim.player_attack("a")
	_check("both who fought broke the pack", helpers == [["a", "b"]])
	for i in 240:
		sim.step(STEP)
	_check("the others run and leave you alone", [1, 2, 3].all(func(i: int) -> bool: return CombatSim._ground_distance(sim.enemies[i]["pos"], Vector3(39, 0, 42)) > 20.0) and sim.hp_of("a") == 50)
	# Der einzelne Wolf bleibt, wie er war
	var config := _config.duplicate(true)
	config["spawns"] = []
	sim = CombatSim.new(config)
	sim.add_enemy("wolf", Vector3(40, 0, 40), {})
	sim.set_player("a", Vector3(28, 0, 40), 0.0)
	sim.step(STEP)
	_check("a lone wolf still minds his own business", sim.packs.is_empty() and str(sim.enemies[0].get("prey", "")).is_empty())


## Ein echter Schlag aus nächster Nähe, danach steht der Spieler wieder am alten Ort
func _strike(sim: CombatSim, who: String, enemy: int) -> void:
	var me: Dictionary = sim.players[who]
	var before := [me["pos"], me["facing"]]
	var wolf: Dictionary = sim.enemies[enemy]
	var stands: Vector3 = wolf["pos"]
	wolf["pos"] = Vector3(-60, 0, -60)  # abseits, damit kein anderer Wolf den Schlag abbekommt
	me["cooldown"] = 0.0
	sim.set_player(who, wolf["pos"] + Vector3(0, 0, 1.2), 0.0)
	if sim.player_attack(who) != enemy:
		_check("the blow lands", false)
	wolf["pos"] = stands
	sim.set_player(who, before[0], before[1])


## Wer mitgeholfen hat, gilt für diesen Kampf und nicht für immer
func _encounters() -> void:
	var thanked := []
	var note := func(_p: int, _l: int, who: Array) -> void: thanked.append(who)
	var fell := func(sim: CombatSim) -> void:
		var leader := sim.enemies.filter(func(e: Dictionary) -> bool: return e["kind"] == "leader" and sim._alive(e))
		leader[0]["hp"] = 1
		_strike(sim, "b", leader[0]["id"])
	# Eine Minute Ruhe dazwischen
	var sim := _sim()
	sim.pack_broken.connect(note)
	sim.set_player("a", Vector3(38, 0, 40), 0.0)
	sim.set_player("b", Vector3(0, 0, 0), 0.0)
	_strike(sim, "a", 1)
	sim.set_player("a", Vector3.ZERO, 0.0)
	for i in 1800:
		sim.step(STEP)
	fell.call(sim)
	_check("a blow from an old fight earns no thanks", thanked == [["b"]])
	_check("nor a share of a later kill", not sim.enemies[1].get("struck_by", {}).has("a"))
	# Der Nachfolger ist ein neuer Kampf
	for i in 330:
		sim.step(STEP)
	sim.enemies[2]["kind"] = "leader"
	thanked.clear()
	_strike(sim, "a", 2)
	sim.step(STEP)
	fell.call(sim)
	_check("the next leader counts anew", thanked == [["a", "b"]])
	# Beitrag bleibt, wenn der getroffene Wolf tot und weggeräumt ist
	sim = _sim()
	thanked.clear()
	sim.pack_broken.connect(note)
	sim.set_player("a", Vector3(38, 0, 40), 0.0)
	sim.set_player("b", Vector3(38, 0, 42), 0.0)
	sim.step(STEP)
	sim.enemies[1]["hp"] = 1
	_strike(sim, "a", 1)
	sim.step(STEP)
	sim.enemies[1]["gone"] = true
	fell.call(sim)
	_check("a fallen wolf's body may vanish, the help is remembered", thanked == [["a", "b"]])
	# Zwei Rudel: Der Schlag gilt nur dem getroffenen
	sim = _sim(0)
	sim.add_enemy("wolf", Vector3(40, 0, 39), {"permanent": true, "pack": 7})
	sim.add_enemy("wolf", Vector3(48, 0, 40), {"permanent": true, "pack": 8})
	sim.set_player("a", Vector3(40, 0, 40.5), 0.0)
	sim.set_player("b", Vector3(48, 0, 46), 0.0)
	sim.step(STEP)
	var first: String = sim.enemies[1]["prey"]
	sim.player_attack("a")
	sim.step(STEP)
	_check("a blow does not call another pack (%s, %s)" % [first, sim.enemies[1]["prey"]], first == "b" and sim.enemies[1]["prey"] == "b")
	# Obergrenze, auch direkt am Leitwolf und bei zwei Rudeln
	for packs: int in [1, 2]:
		sim = _sim(0)
		for i in 4 * packs:
			var at := Vector2.from_angle(TAU * i / (4.0 * packs))
			sim.add_enemy("leader" if i % 4 == 0 else "wolf", Vector3(40 + at.x, 0, 40 + at.y), {"permanent": true, "pack": 7 + i / 4})
		sim.set_player("a", Vector3(40, 0, 40), 0.0)
		var most := 0
		for i in 240:
			sim.players["a"]["hp"] = 50
			sim.step(STEP)
			most = maxi(most, sim.enemies.filter(func(e: Dictionary) -> bool: return float(e["windup"]) > 0.0).size())
		_check("three jaws at most, right beside the leader, %d pack(s) (%d)" % [packs, most], most <= 3 and most >= 2)


## Die Flucht nach dem Tod des Leitwolfs übersteht Laden und leere Umgebung
func _flight() -> void:
	for way: String in ["loading at once", "loading a second later", "everybody leaving"]:
		var s := WorldState.new()
		s.seed = 3
		Ecology.ensure(s, 36)
		var sim := _sim(0)
		var bridge := WolfBridge.new(sim, s)
		sim.enemy_died.connect(bridge.on_enemy_died.unbind(2))
		sim.pack_broken.connect(bridge.on_pack_broken.unbind(2))
		var pack := int(s.packs[0]["id"])
		sim.set_player("a", Vector3(int(s.packs[0]["dx"]) / 10.0, 0, int(s.packs[0]["dz"]) / 10.0), 0.0)
		bridge.update()
		var leader: Dictionary = sim.enemies.filter(func(e: Dictionary) -> bool: return e["kind"] == "leader")[0]
		leader["hp"] = 1
		_strike(sim, "a", leader["id"])
		if way == "everybody leaving":
			var here: Vector3 = sim.players["a"]["pos"]
			sim.remove_player("a")
			bridge.update()
			sim.step(STEP)
			sim.set_player("a", here, 0.0)
		else:
			if way == "loading a second later":
				for i in 30:
					sim.step(STEP)
				bridge.update()
			s = WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
			var here: Vector3 = sim.players["a"]["pos"]
			sim = _sim(0)
			sim.set_player("a", here, 0.0)
			bridge = WolfBridge.new(sim, s)
		bridge.update()
		var rest := func() -> Array: return sim.enemies.filter(func(e: Dictionary) -> bool: return sim._alive(e) and int(e["pack"]) == pack)
		sim.step(STEP)
		_check("after %s they still run, nobody leads yet" % way, rest.call().size() >= 2 and float(sim.packs.get(pack, {}).get("flee", 0.0)) > 5.0 and rest.call().all(func(e: Dictionary) -> bool: return e["kind"] == "wolf"))
		for i in 300:
			sim.step(STEP)
			if i % 30 == 0:
				bridge.update()
		bridge.update()
		_check("and then the heir takes over", rest.call().filter(func(e: Dictionary) -> bool: return e["kind"] == "leader" and e["hp"] == 100).size() == 1)
		bridge = null


## Befunde aus R-2: kurze Abwesenheit, der letzte Überlebende, der Tageswechsel, eine leere Umgebung
func _gaps() -> void:
	# Wer kurz die Verbindung verliert, hat trotzdem geholfen. Nach Alarm und halber Minute Ruhe nicht mehr.
	for away: float in [1.0, 40.0]:
		var v := _valley()
		var thanked := []
		v.sim.pack_broken.connect(func(_p: int, _l: int, who: Array) -> void: thanked.append(who))
		var mate: Dictionary = v.sim.enemies.filter(func(e: Dictionary) -> bool: return int(e["pack"]) == v.pack and e["kind"] == "wolf")[0]
		var wolf := int(mate["wolf_id"])
		_strike(v.sim, "a", mate["id"])
		v.sim.remove_player("a")
		_pass(v, away)
		_check("nobody is near, the pack left the stage (%d s)" % away, v.bridge.live_count() == 0)
		v.sim.set_player("a", v.here, 0.0)
		v.sim.set_player("b", v.here, 0.0)
		v.bridge.update()
		mate = v.sim.enemies.filter(func(e: Dictionary) -> bool: return not e["gone"] and int(e["wolf_id"]) == wolf)[0]
		_check("a share in the wounded wolf after %d s: %s" % [away, away < 30.0], mate.get("struck_by", {}).has("a") == (away < 30.0))
		_fell(v, "b")
		_check("thanks after %d s away: %s" % [away, thanked], thanked == ([["a", "b"]] if away < 30.0 else [["b"]]))
	# Vom Rudel bleibt einer übrig: Er läuft auch nach dem Laden erst davon, dann ist er ein Einzelgänger
	var v := _valley()
	for i in 2:
		var mate: Dictionary = v.sim.enemies.filter(func(e: Dictionary) -> bool: return int(e["pack"]) == v.pack and e["kind"] == "wolf" and v.sim._alive(e))[0]
		mate["hp"] = 1
		_strike(v.sim, "a", mate["id"])
	var last: int = v.sim.enemies.filter(func(e: Dictionary) -> bool: return int(e["pack"]) == v.pack and e["kind"] == "wolf" and v.sim._alive(e))[0]["wolf_id"]
	_fell(v, "a")
	_check("one is left and the pack is no more", v.s.packs.is_empty())
	v = _load(v)
	var one: Dictionary = v.sim.enemies.filter(func(e: Dictionary) -> bool: return int(e["wolf_id"]) == last)[0]
	var from: float = CombatSim._ground_distance(one["pos"], v.here)
	_pass(v, 4.0)
	_check("the last one still runs after loading", CombatSim._ground_distance(one["pos"], v.here) > from + 10.0)
	_pass(v, 8.0)
	_check("then he is a loner like any other", int(one["pack"]) == 0 and v.s.wolves.all(func(w: Dictionary) -> bool: return not w.has("flee")))
	# Der Tageswechsel beendet keine Flucht, die gerade erst begann
	v = _valley()
	_fell(v, "a")
	v.s.tick = 37
	Ecology.tick(v.s, 36)
	v = _load(v)
	_check("a new day does not end the flight", v.sim.enemies.all(func(e: Dictionary) -> bool: return e["kind"] == "wolf") and float(v.sim.packs.get(v.pack, {}).get("flee", 0.0)) > 5.0)
	# Die Frist läuft weiter, auch wenn niemand zusieht
	v = _valley()
	_fell(v, "a")
	v.sim.remove_player("a")
	_pass(v, 12.0)
	_check("nobody has to watch them run", not v.sim.enemies.any(func(e: Dictionary) -> bool: return v.sim._alive(e)) and not v.s.packs[0].has("flee"))
	v = _load(v)
	_check("half a minute later the heir leads", v.sim.enemies.any(func(e: Dictionary) -> bool: return e["kind"] == "leader"))


## Ein neues Tal mit "a" mitten im ersten Rudel
func _valley() -> Dictionary:
	var s := WorldState.new()
	s.seed = 3
	Ecology.ensure(s, 36)
	var v := {"s": s, "pack": int(s.packs[0]["id"]), "here": Vector3(int(s.packs[0]["dx"]) / 10.0, 0, int(s.packs[0]["dz"]) / 10.0)}
	return _stage(v)


func _stage(v: Dictionary) -> Dictionary:
	v.sim = _sim(0)
	v.bridge = WolfBridge.new(v.sim, v.s)
	v.sim.enemy_died.connect(v.bridge.on_enemy_died.unbind(2))
	v.sim.pack_broken.connect(v.bridge.on_pack_broken.unbind(2))
	v.sim.set_player("a", v.here, 0.0)
	v.bridge.update()
	return v


func _load(v: Dictionary) -> Dictionary:
	return _stage({"s": WorldState.from_dict(JSON.parse_string(JSON.stringify(v.s.to_dict()))), "pack": v.pack, "here": v.here})


func _fell(v: Dictionary, who: String) -> void:
	var leader: Dictionary = v.sim.enemies.filter(func(e: Dictionary) -> bool: return e["kind"] == "leader" and v.sim._alive(e))[0]
	leader["hp"] = 1
	_strike(v.sim, who, leader["id"])


## Zeit vergeht wie im Spiel: Die Brücke sieht jede Sekunde nach. "a" bleibt dabei unverletzt.
func _pass(v: Dictionary, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		if i % 30 == 0:
			v.bridge.update()
		if v.sim.players.has("a"):
			v.sim.players["a"]["hp"] = 50
		v.sim.step(STEP)
	v.bridge.update()


## Von der Natur in den Kampf und zurück ins Dorf
func _world_side() -> void:
	var c := WorldContent.load_default()
	var s := WorldState.new()
	s.seed = 3
	s.set_initial_relations(c.rules.get("relations", {}))
	Ecology.ensure(s, 36)
	_check("a new valley has a pack of four", s.packs.size() == 1 and Fauna._members(s, int(s.packs[0]["id"])).size() == 4 and s.wolves.size() == 5)
	var pack: Dictionary = s.packs[0]
	var leader := Fauna.wolf_name(int(pack["leader"]))
	var config := _config.duplicate(true)
	config["spawns"] = []
	var sim := CombatSim.new(config)
	var bridge := WolfBridge.new(sim, s)
	sim.enemy_died.connect(bridge.on_enemy_died.unbind(2))
	var enemies := sim.enemies  # nicht sim selbst: sonst hält es sich am Leben
	sim.pack_broken.connect(func(id: int, enemy: int, who: Array) -> void: Fauna.pack_broken(s, c, id, enemies[enemy]["name"], who))
	sim.set_player("p1", Vector3(int(pack["dx"]) / 10.0, 0, int(pack["dz"]) / 10.0 + 25.0), 0.0)
	bridge.update()
	var leaders := sim.enemies.filter(func(e: Dictionary) -> bool: return e["kind"] == "leader")
	_check("its leader is the one nature chose", leaders.size() == 1 and leaders[0]["name"] == leader and leaders[0]["hp"] == 100)
	s.pressure["farm"] = 70
	var den := Vector2i(int(pack["dx"]), int(pack["dz"]))
	var regard := s.relation("bram", "p1", "regard")
	sim.set_player("p1", leaders[0]["pos"] + Vector3(0, 0, 1.5), 0.0)
	leaders[0]["hp"] = 5
	sim.player_attack("p1")
	_check("the pack has a new leader and a den elsewhere", s.wolves.size() == 4 and s.packs.size() == 1 and Fauna.wolf_name(int(s.packs[0]["leader"])) != leader and Vector2i(int(s.packs[0]["dx"]), int(s.packs[0]["dz"])) != den)
	bridge.update()
	_check("nobody takes over while they run", sim.enemies.all(func(e: Dictionary) -> bool: return e["kind"] == "wolf" or float(e["dead_for"]) >= 0.0))
	for i in 330:
		sim.step(STEP)
	var next := int(s.packs[0]["leader"])
	bridge.update()
	var heirs := sim.enemies.filter(func(e: Dictionary) -> bool: return e["kind"] == "leader" and float(e["dead_for"]) < 0.0 and not e["gone"])
	_check("then the heir leads with full strength", heirs.size() == 1 and int(heirs[0]["wolf_id"]) == next and heirs[0]["hp"] == 100)
	var later := WolfBridge.new(CombatSim.new(config), WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))))
	later.sim.set_player("p1", heirs[0]["pos"], 0.0)
	later.update()
	_check("and after loading as well", later.sim.enemies.any(func(e: Dictionary) -> bool: return e["kind"] == "leader" and e["hp"] == 100))
	_check("the farm breathes again and Bram thanks you", int(s.pressure["farm"]) == 40 and s.relation("bram", "p1", "regard") == regard + 8)
	_check("the chronicle tells it", SituationRules.news_lines(s, c)[0].contains("broke the wolf pack led by " + leader))
	_check("Bram knows it was you, and not somebody else", Fauna.facts_text(s, "bram", "p1").contains("grateful") and not Fauna.facts_text(s, "bram", "p2").contains("grateful"))
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check("and still after loading", Fauna.facts_text(copy, "bram", "p1").contains("grateful"))
	copy.tick += 36 * 3
	_check("until it is old news", not Fauna.facts_text(copy, "bram", "p1").contains("grateful"))
	# Wer erst alle anderen erlegt, dem erzählt die Chronik nichts von Flüchtenden
	s.packs = []
	Fauna.pack_broken(s, c, 99, "Grim", ["p1"])
	_check("nobody is said to flee when nobody is left", not SituationRules.news_lines(s, c)[0].contains("fled") and SituationRules.news_lines(s, c)[0].contains("led by Grim"))
	# Ein Tal ohne Rudel bleibt nicht für immer leer
	s.packs = []
	s.wolves = []
	for i in 36 * 8:
		s.tick += 1
		Ecology.tick(s, 36)
	_check("a pack comes over the mountains", s.packs.any(func(p: Dictionary) -> bool: return Fauna._members(s, int(p["id"])).size() >= 3))


## Nur messen, nicht prüfen: wie oft gewinnt wer, über viele Welten
func _measure(runs: int) -> void:
	for row: Array in _table():
		var won := 0
		for run in runs:
			won += int(_fight(_start_pack(run + 1), row[1], row[2], 90.0, run)["won"])
		print("MEASURED %-28s %3d of %d (%.1f of 30)" % [row[0], won, runs, won * 30.0 / runs])


func _table() -> Array:
	return [
		["one, fresh, at the leader", ["hunter"], [0, 0]], ["one, fresh, at the pack", ["guard"], [0, 0]],
		["one, best gear and skill", ["hunter"], [8, 23]],
		["two, fresh", ["hunter", "guard"], [0, 0]], ["two, some gear", ["hunter", "guard"], [6, 3]], ["three, fresh", ["hunter", "guard", "guard"], [0, 0]]]


func _balance() -> void:
	var wins := []
	for row: Array in _table():
		var won := 0
		var fallen := 0
		var left := 0
		var seconds := 0.0
		for run in RUNS:
			var result := _fight(_start_pack(run + 1), row[1], row[2], 90.0, run)
			won += 1 if result["won"] else 0
			fallen += int(result["fallen"])
			left += int(result["left"])
			seconds += float(result["time"])
		wins.append(won)
		print("MEASURED %-28s wins %d of 30, fallen %d, health left %d, %.0f s" % [row[0], won, fallen, left / RUNS, seconds / RUNS])
	# Lohnt sich Aufhelfen, und wird das Rudel dadurch zu leicht?
	var rescue := {}
	for row: Array in [["two, fresh, pack of 4", ["hunter", "guard"], 4], ["two, fresh, pack of 6", ["hunter", "guard"], 6]]:
		for helps: String in ["", "calm", "always"]:
			var sum := {"won": 0, "fallen": 0, "raised": 0, "broken": 0, "left": 0}
			var whole := 0
			for run in RUNS:
				var result := _fight(_start_pack(run + 1) if row[2] == 4 else _sim(row[2]), row[1], [0, 0], 90.0, run, helps)
				for key: String in sum:
					sum[key] += int(result[key])
				whole += int(result["won"] and result["fallen"] == 0)
			rescue["%s/%s" % [row[0], helps]] = [sum["won"], whole]
			print("MEASURED %-24s help %-7s wins %d of 30, all still there %d, sent home %d, raised %d, broken off %d, health left %d" % [row[0], helps if helps != "" else "none", sum["won"], whole, sum["fallen"], sum["raised"], sum["broken"], sum["left"] / RUNS])
	for name_: String in ["two, fresh, pack of 4", "two, fresh, pack of 6"]:
		var none: Array = rescue[name_ + "/"]
		var calm: Array = rescue[name_ + "/calm"]
		_check("%s: helping brings more of them through (%d to %d)" % [name_, none[1], calm[1]], calm[1] >= none[1] + 4)
		_check("%s: but does not win the fight for them (%d to %d)" % [name_, none[0], calm[0]], calm[0] <= none[0] + 3)
		_check("%s: kneeling among the wolves is a bad idea" % name_, rescue[name_ + "/always"][1] < calm[1])
	_check("alone and fresh, hardly anybody breaks a pack", wins[0] <= 3 and wins[1] <= 3)
	_check("two who prepared can do it", wins[4] >= 21)
	_check("three fresh ones as well", wins[5] >= 21)
