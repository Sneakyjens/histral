extends Node
## Gemeinsame Vorhaben: Beitragen, Fertigstellen, Wirkung, Speichern, Darstellung.
## godot --headless --path . --quit-after 3600 res://tests/projects_test.tscn

const A := "c_aaaaaaaaaaaaaaaaaaaa"
const B := "c_bbbbbbbbbbbbbbbbbbbb"
const BARN := Vector3(9.0, 0, -2.2)
const FIRE := Vector3(2.5, 0, 7.6)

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


func _fill(s: WorldState, who: String, items: Dictionary) -> void:
	TradeRules.wallet(s, c, who)["items"] = items


func _build(s: WorldState, who: String, id: String) -> void:
	_fill(s, who, {"wood": 20, "grain": 20})
	while not Projects.is_done(s, id):
		if not Projects.give(s, c, who, id, BARN if id == "granary" else FIRE):
			return


func _ready() -> void:
	c = WorldContent.load_default()
	await get_tree().process_frame
	_giving()
	_granary_effect()
	_fire_effect()
	_words()
	await _in_the_village()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _giving() -> void:
	var s := _world()
	_check("nothing to give, nothing happens", not Projects.give(s, c, A, "granary", BARN) and s.projects.is_empty() and s.events.is_empty())
	_fill(s, A, {"wood": 2, "bread": 1})
	_check("too far away", not Projects.give(s, c, A, "granary", Vector3(0, 0, 0)) and not Projects.give(s, c, A, "granary", Vector3.INF))
	_check("unknown project", not Projects.give(s, c, A, "castle", BARN))
	_check("only what is needed", Projects.give(s, c, A, "granary", BARN) and Projects.give(s, c, A, "granary", BARN) and not Projects.give(s, c, A, "granary", BARN) and s.inventory[A]["items"] == {"bread": 1})
	var before := s.relation("bram", B, "regard")
	_fill(s, B, {"wood": 30, "grain": 30})
	var given := 0
	while not Projects.is_done(s, "granary") and given < 50:
		Projects.give(s, c, B, "granary", BARN)
		given += 1
	_check("two people finish it together", given == 12 and s.inventory[B]["items"] == {"wood": 22, "grain": 26} and s.projects["granary"]["by"] == {A: 2, B: 12})
	_check("the first sacks are its first store", s.projects["granary"]["store"] == 4)
	_check("Bram values it, the village thanks real help", s.relation("bram", B, "regard") - before == 6 + 4 and s.relation("elda", A, "regard") == _world().relation("elda", A, "regard"))
	_check("the village hears of it once", s.events.filter(func(e: Dictionary) -> bool: return e["type"] == "project").size() == 1)
	for i in 40:
		Projects.give(s, c, B, "granary", BARN)
	_check("a full barn takes no more", s.projects["granary"]["store"] == 8 and s.inventory[B]["items"]["grain"] == 22)
	_check("thanks have a limit", s.relation("bram", B, "regard") - before <= 12)
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check("projects survive saving", copy.projects == s.projects)
	var old := s.to_dict()
	old.erase("projects")
	_check("older valleys start with empty plots", WorldState.from_dict(old).projects.is_empty())


## Gleiche Nachfrage, mit und ohne Speicher: Takte, in denen Elda weder Brot noch Korn hat
func _granary_effect() -> void:
	var empty := [0, 0]
	for sd in [11, 12, 13]:
		for built in 2:
			var s := _world(sd)
			if built == 1:
				_build(s, A, "granary")
			for i in 12 * 36:
				RumorSpread.tick(s, c)
				if i % 9 == 0:
					Economy.take(s, c, "elda", "bread", 1)
				if Economy.stock(s, c, "elda", "bread") + Economy.stock(s, c, "elda", "grain") == 0:
					empty[built] += 1
			if built == 1:
				_check("store stays in bounds, seed %d" % sd, int(s.projects["granary"]["store"]) in range(9))
	print("      ticks with an empty inn: %d without, %d with granary" % empty)
	_check("the granary spares the inn most empty days", empty[0] > 100 and empty[1] * 2 < empty[0])


func _fire_effect() -> void:
	var s := _world()
	_build(s, A, "watchfire")
	_check("the fire is lit at once", Projects.is_lit(s) and Projects.scare(s, 5) == 2)
	for i in 200:
		s.tick += 1
		Projects.tick(s, c)
	var news := s.events.filter(func(e: Dictionary) -> bool: return e["type"] == "project")
	_check("without firewood it burns out and is reported once", not Projects.is_lit(s) and Projects.scare(s, 5) == 5 and news.size() == 2)
	_check("one bundle lights it again", Projects.give(s, c, A, "watchfire", FIRE) and Projects.is_lit(s))
	# Drei Wölfe am Hof, mit und ohne Feuer
	var peak := [0, 0]
	for tended in 2:
		var w := _world(3)
		w.deer = []
		w.wolves = []
		w.packs = []
		for i in 3:
			w.wolves.append({"id": 900 + i, "sex": "m", "age": 30, "hunger": 10, "temper": 50, "pack": 0, "x": 100, "z": -100, "bonds": {}})
		if tended == 1:
			_build(w, A, "watchfire")
		for i in 24:
			w.tick += 1
			if tended == 1:
				w.projects["watchfire"]["store"] = 5
			SituationRules.tick(w, c)
			peak[tended] = maxi(peak[tended], int(w.pressure["farm"]))
	print("      farm pressure after 24 ticks with three wolves: %d without, %d with fire" % peak)
	_check("wolves press the farm less", peak[1] < peak[0] - 20)
	# Holz nachlegen zählt als Hilfe gegen das Rudel
	var h := _world(3)
	_build(h, A, "watchfire")
	h.pressure["farm"] = 90
	SituationRules.tick(h, c)
	_fill(h, B, {"wood": 1})
	Projects.give(h, c, B, "watchfire", FIRE)
	SituationRules.tick(h, c)
	_check("feeding the fire helps during a wolf threat", int(h.situations["wolves_at_pasture"]["points"].get(B, 0)) == 1)


func _words() -> void:
	var s := _world()
	_check("the keeper asks for what is missing", Projects.prompt_text(s, c, "bram", A, "Hello.").contains("still needs firewood and grain") and Projects.prompt_text(s, c, "elda", A, "Hello.").is_empty())
	_check("others know when asked", Projects.prompt_text(s, c, "elda", A, "Can I help the village?").contains("granary"))
	_build(s, A, "granary")
	_check("everyone remembers who helped", Projects.prompt_text(s, c, "mira", A, "Hello.").contains("talking to helped build the granary") and not Projects.prompt_text(s, c, "mira", B, "Hello.").contains("helped"))
	_check("a helper who asks is thanked", Projects.thanks_text(s, c, A, "How is the granary?").contains("thank") and Projects.thanks_text(s, c, B, "How is the granary?").is_empty() and Projects.thanks_text(s, c, A, "Hello.").is_empty())
	_check("strangers stay strangers", Projects.helpers_text(s, "granary") == "A traveller")
	s.projects["granary"]["by"][B] = 3
	s.player_names["elda"] = {A: "Tom"}
	_check("known names are told", Projects.helpers_text(s, "granary") == "Tom and another traveller")
	_check("journal shows both", Projects.journal_lines(s, c, B).size() == 2 and Projects.journal_lines(s, c, B)[0].contains("You gave 3"))


func _in_the_village() -> void:
	World.reset()
	var scene := (load("res://scenes/main3d.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().create_timer(0.5).timeout
	World._clock.paused = true
	var sites := get_tree().get_first_node_in_group("village_projects")
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var me := Net.local_player_id()
	var blocks := func(id: String) -> int:
		var sum := 0
		for mesh: MultiMeshInstance3D in sites.sites[id]["built"].find_children("*", "MultiMeshInstance3D", true, false):
			if not mesh.is_queued_for_deletion():
				sum += mesh.multimesh.instance_count
		return sum
	for id: String in ["granary", "watchfire"]:
		var plot := Projects.place(World.content, id)
		var clear := true
		for route: Array in [[Vector3(8.18, 0, -3.65), Vector3(4, 0, -2.36)], [Vector3(-3.06, 0, 3.55), Vector3(1.63, 0, 1.2)]]:
			for i in 21:
				var p: Vector3 = route[0].lerp(route[1], i / 20.0)
				clear = clear and Vector2(p.x, p.z).distance_to(plot) > 1.8
		_check("%s blocks no neighbour's way" % id, clear)
		player.global_position = Vector3(BARN if id == "granary" else FIRE) + Vector3.UP * 0.1
		TradeRules.wallet(World.state, World.content, me)["items"] = {"wood": 10, "grain": 4}
		await get_tree().create_timer(0.3).timeout
		_check("%s shows what it needs" % id, sites._prompt.visible and sites._prompt.text.contains("Needs") and sites.action_text(player).contains("Add firewood"))
		var grew := true
		var last: int = blocks.call(id)
		for i in (10 if id == "granary" else 8):
			var event := InputEventAction.new()
			event.action = "interact"
			event.pressed = true
			sites._unhandled_input(event)
			await get_tree().process_frame
			var now: int = blocks.call(id)
			grew = grew and now != last
			last = now
		_check("%s grows with every bundle" % id, grew)
	_check("the fire burns", sites.sites["watchfire"]["fire"].visible and Projects.is_lit(World.state))
	_check("journal page", "\n".join(Chronicle.render(World.state, World.content, me)).contains("Shared work"))
	World.new_game()
	await get_tree().process_frame
	_check("a new valley has empty plots", not sites.sites["watchfire"]["fire"].visible and World.state.projects.is_empty())
	scene.queue_free()
	await get_tree().create_timer(0.6).timeout  # die Tonspuren der Szene enden erst nach dem nächsten Mischen
