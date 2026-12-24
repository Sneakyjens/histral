extends Node
## Stonefold: Tess' Weg, Gerüchte über den Berg, Folgen einer Lüge, Ruf je Ort, Speichern.
## godot --headless --path . --quit-after 3600 res://tests/road_test.tscn

const A := "p1"
var _failures := 0
var c: WorldContent


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _world(seed_value := 1) -> WorldState:
	var s := WorldState.new()
	s.seed = seed_value
	s.set_initial_relations(c.rules.get("relations", {}))
	Ecology.ensure(s, 36)
	return s


func _hour(s: WorldState) -> float:
	return fmod(9.0 + s.tick * 24.0 / 36.0, 24.0)


## Takte wie im Spiel. Den Fußweg (gut zwei Takte) ersetzt hier eine feste Zeit.
func _run(s: WorldState, ticks: int, travels := true) -> void:
	for i in ticks:
		RumorSpread.tick(s, c)
		if not travels:
			continue
		if Road.may_leave(s, c, _hour(s)):
			Road.leave(s, c)
		elif Road.trip(s).get("phase", "") in [Road.OUT, Road.BACK] and s.tick - int(Road.trip(s)["since"]) >= 3:
			Road.arrive(s, c)


func _tell(s: WorldState, npc: String, subject: String, predicate: String, negated := false) -> void:
	WorldRules.tell(s, c, npc, A, WorldRules.claim_id(s, subject, predicate, negated, A), A)


func _knows(s: WorldState, npc: String, subject: String) -> bool:
	for id: String in s.knowledge.get(npc, {}):
		if s.claims[id]["subject"] == subject:
			return true
	return false


func _last(s: WorldState) -> Dictionary:
	return s.events[int(s.facts[Road.LAST])]


var _finished := 0  # ein Skriptfehler bricht einen Teil still ab; das soll auffallen


func _ready() -> void:
	c = WorldContent.load_default()
	_geography()
	_rumours()
	_trade()
	_words()
	_balance()
	await _walk()
	_check("every part ran to its end", _finished == 6)
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _geography() -> void:
	var s := _world()
	_check("no tree stands on the road or between the houses", s.flora.all(func(t: Dictionary) -> bool: return not Hamlet.settled(int(t["x"]) / 10.0, int(t["z"]) / 10.0)))
	_run(s, 36 * 20, false)
	_check("and none grows there later", s.flora.size() > 150 and s.flora.all(func(t: Dictionary) -> bool: return not Hamlet.settled(int(t["x"]) / 10.0, int(t["z"]) / 10.0)))
	var steepest := 0.0
	var line := Hamlet.road()
	for i in line.size() - 1:
		steepest = maxf(steepest, absf(Hamlet.at(line[i + 1]).y - Hamlet.at(line[i]).y) / line[i].distance_to(line[i + 1]))
	_check("the road is an easy climb (%.2f)" % steepest, steepest < 0.35)
	_check("Stonefold is level", absf(Hamlet.at(Hamlet.DAIRY).y - Hamlet.at(Hamlet.SHED).y) < 0.01 and absf(Hamlet.at(Hamlet.CENTER).y - Hamlet.LEVEL) < 0.01)
	_check("the village stays where it was", Terrain3D.base_height(0, 0) == 0.0 and Terrain3D.base_height(8, -5) == 0.0)
	var sim := CombatSim.new(JSON.parse_string(FileAccess.get_file_as_string("res://data/world/combat.json")))
	_check("wolves let you be in Stonefold", sim._is_safe(Hamlet.at(Hamlet.CENTER)) and not sim._is_safe(Vector3(-25, 0, 33)))
	_finished += 1


func _rumours() -> void:
	var s := _world()
	_tell(s, "mira", "hazel", "steals")
	_run(s, 90, false)
	_check("talk does not cross the hill on its own", not _knows(s, "tess", "hazel") and not _knows(s, "hazel", "hazel"))
	for seed_value in [1, 2, 3]:
		s = _world(seed_value)
		WorldRules.learn_name(s, "mira", A, "Tom")
		_tell(s, "mira", "hazel", "steals")
		_run(s, 36 * 3)
		_check("a lie from the village angers Hazel before you meet (seed %d)" % seed_value, _knows(s, "hazel", "hazel") and s.relation("hazel", A, "regard") < 0 and s.player_name("hazel", A) == "Tom" and not s.encounters.has("hazel"))
	_check("it came with Tess", s.knowledge["hazel"].values().any(func(k: Dictionary) -> bool: return k["heard_from"] == "tess" and k["origin"] == A))
	_check("your name suffers in Stonefold", Skills.standing(s, c, A, "", "stonefold") < 0 and Skills.standing(s, c, A) > 0)
	s = _world()
	s.set_relation("tess", A, "trust", 60)
	_tell(s, "tess", "bram", "steals")
	_run(s, 36 * 3)
	_check("talk travels down as well", _knows(s, "bram", "bram") or _knows(s, "mira", "bram"))
	_finished += 1


func _trade() -> void:
	var honest := _world()
	_run(honest, 36 * 2)
	_check("Tess brings grain home", int(_last(honest)["data"]["grain"]) > 0)
	var s := _world()
	_tell(s, "mira", "bram", "cheats_customers")
	_run(s, 36 * 4)
	var last := _last(s)
	_check("a lie about Bram ends the grain trade", last["data"].get("refused", "") == "bram" and int(last["data"]["grain"]) == 0 and str(last["data"]["text"]).contains("Bram cheats customers"))
	_check("the chronicle can trace it", int(last["cause"]) >= 0 and s.events[int(last["cause"])]["type"] == "claim_spread")
	_check("Hazel runs out of grain", Economy.stock(s, c, "hazel", "grain") == 0 and Road.prompt_text(s, c, "hazel", "Hello.").contains("Your grain is gone"))
	_check("the village hears why", Chronicle.render(s, c).any(func(l: String) -> bool: return l.contains("would not deal with Bram")))
	for npc in ["mira", "tess"]:
		s.set_relation(npc, A, "trust", 100)
		_tell(s, npc, "bram", "cheats_customers", true)
	_run(s, 36 * 2)
	_check("taking it back mends the trade", not _last(s)["data"].has("refused") and int(_last(s)["data"]["grain"]) > 0)
	s = _world()
	s.facts["bram:is_ill"] = true
	s.facts["bram:since"] = 5  # noch krank, wenn Tess in Takt 12 handelt
	_run(s, 15)
	_check("a sick miller sells nothing", str(_last(s)["data"]["text"]).contains("Bram ill in bed"))
	var before := Economy.stock(s, c, "hazel", "cheese")
	TradeRules.wallet(s, c, A)["coins"] = 50
	_check("you can buy cheese from Hazel", TradeRules.buy(s, c, A, "hazel", "cheese", 1)["ok"] and Economy.stock(s, c, "hazel", "cheese") == before - 1)
	_check("cheese feeds you", TradeRules.use(s, c, A, "cheese")["heal"] == 20)
	_finished += 1


func _words() -> void:
	var s := _world()
	_check("Mira tells of Stonefold when asked", Road.prompt_text(s, c, "mira", "Who lives in Stonefold?").contains("Hazel keeps sheep") and Road.prompt_text(s, c, "mira", "Hello.").is_empty())
	_check("Tess knows where she is", Road.prompt_text(s, c, "tess", "Hello.").contains("at home"))
	_run(s, 7)
	_check("also in the village", Road.trip(s)["phase"] == Road.THERE and Road.prompt_text(s, c, "tess", "Hello.").contains("village square"))
	_check("Hazel has nobody to talk to meanwhile", Road.neighbours(s, c, "hazel").is_empty() and "tess" in Road.neighbours(s, c, "mira"))
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check("the trip survives saving", Road.trip(copy)["phase"] == Road.THERE and int(Road.trip(copy)["since"]) == int(Road.trip(s)["since"]))
	var old := s.to_dict()
	for key in ["stocks", "purses"]:
		for npc in ["hazel", "tess"]:
			old[key].erase(npc)
	copy = WorldState.from_dict(JSON.parse_string(JSON.stringify(old)))
	copy.facts.erase(Road.TRIP)
	_run(copy, 72)
	_check("a valley from before Stonefold carries on", int(_last(copy)["data"]["grain"]) > 0)
	_finished += 1


## Kostet der Kornhandel das Dorf sein Brot?
func _balance() -> void:
	var empty := {true: 0, false: 0}
	var cheese := 0
	for travels: bool in [true, false]:
		for seed_value in [1, 2, 3]:
			var s := _world(seed_value)
			for i in 36 * 12:
				_run(s, 1, travels)
				if Economy.stock(s, c, "elda", "bread") == 0:
					empty[travels] += 1
				if travels and Economy.stock(s, c, "hazel", "cheese") > 0:
					cheese += 1
	print("MEASURED no bread: %d ticks with Tess, %d without. Hazel had cheese %d of %d ticks" % [empty[true], empty[false], cheese, 36 * 36])
	_check("the village does not pay for it with its bread", empty[true] <= empty[false] + 36)
	_check("Hazel usually has cheese to sell", cheese > 36 * 36 / 2)
	_finished += 1


func _walk() -> void:
	World.reset()
	var main := preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var director = main.get_node("Residents")
	director.set_physics_process(false)
	(main.get_node("Player") as Node3D).global_position = Vector3(12, 0, 12)
	var s := World.state
	var tess: Node3D = director.people["tess"]
	var home := tess.global_position
	_check("Tess stands on the ground", absf(home.y - Terrain3D.height(home.x, home.z)) < 0.05 and home.y > 8.0)
	s.tick = 2
	var off := 0.0
	var seconds := 0.0
	var saved := {}
	while seconds < 90.0 and Road.trip(s).get("phase", "") != Road.THERE:
		director._physics_process(1.0 / 60)
		seconds += 1.0 / 60
		off = maxf(off, absf(tess.global_position.y - Terrain3D.height(tess.global_position.x, tess.global_position.z)))
		if saved.is_empty() and seconds > 25.0:
			saved = {"state": JSON.stringify(s.to_dict()), "at": tess.global_position}
	print("MEASURED walk %.0f s, at most %.2f m off the ground" % [seconds, off])
	_check("she reaches the square", Hamlet.MARKET.distance_to(Vector2(tess.global_position.x, tess.global_position.z)) < 0.1)
	_check("without floating", off < 0.2)
	_check("the map can follow her", director.journeys().any(func(j: Dictionary) -> bool: return j["npc"] == tess and j["title"] == "At the market"))
	for i in 8:
		Road.tick(s, World.content)
		s.tick += 1
	seconds = 0.0
	director._physics_process(1.0 / 60)
	_check("she carries grain home", tess.errand == "Carrying grain" or director.journeys().any(func(j: Dictionary) -> bool: return j["title"] == "Carrying grain"))
	while seconds < 90.0 and not Road.trip(s).is_empty():
		director._physics_process(1.0 / 60)
		seconds += 1.0 / 60
	_check("and is home again, once a day", tess.global_position.is_equal_approx(home) and Economy.stock(s, World.content, "hazel", "grain") > 2 and not Road.may_leave(s, World.content, 11.0))
	World.state = WorldState.from_dict(JSON.parse_string(saved["state"]))
	director._physics_process(1.0 / 60)
	_check("after loading she goes on from the road", tess.global_position.distance_to(saved["at"]) < 3.0 and Road.trip(World.state)["phase"] == Road.OUT)
	_finished += 1
	main.queue_free()
	await get_tree().create_timer(0.3).timeout
