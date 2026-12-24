extends Node
## Winter: Bedarf, Uhr, Nächte, beide Ausgänge, Speichern, Abgleich, nachgespielte Winter mit Bots.
## godot --headless --path . --quit-after 2200 res://tests/winter_test.tscn
## Mehr Welten messen: ... -- runs=20 [people=4] [rest=2] [team=on] [crafty=on] [blanket=3]
## rest = Pause als Vielfaches der Arbeitszeit, team = gemeinsame Kasse, crafty = Decken auch verkaufen, blanket = Personen je Decke

const Bots := preload("res://tests/winter_bots.gd")
const A := "c_aaaaaaaaaaaaaaaaaaaa"
const B := "c_bbbbbbbbbbbbbbbbbbbb"
const DAY := 36
const PREPARE := 6 * DAY
const ALL := PREPARE + 3 * DAY

var _failures := 0
var c: WorldContent
var tree := Vector3.ZERO


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _ready() -> void:
	c = World.content
	await get_tree().process_frame
	World._clock.paused = true
	var at := Winter.place(c)
	tree = Vector3(at.x, Terrain3D.height(at.x, at.y), at.y)
	if not ServerArgs.value("runs", "").is_empty():
		_measure(int(ServerArgs.value("runs", "3")))
	else:
		_needs()
		_giving()
		_clock()
		_outcomes()
		_resupply()
		_absence()
		_saving()
		_views()
		_world()
		_replayed()
		await _in_the_village()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _valley(people: Array) -> WorldState:
	var s := WorldState.new()
	s.set_initial_relations(c.rules["relations"])
	Winter.start(s, c, people)
	return s


func _people(count: int) -> Array:
	return range(count).map(func(i: int) -> String: return "c_%020d" % i)


func _fill(s: WorldState, who: String, items: Dictionary) -> void:
	TradeRules.wallet(s, c, who)["items"] = items


## Legt alles hinein, was fehlt und was die Person hat
func _give_all(s: WorldState, who: String) -> int:
	var pieces := 0
	while Winter.give(s, c, who, tree, who.right(1)):
		pieces += 1
	return pieces


func _pass(s: WorldState, ticks: int, present: Array) -> void:
	for i in ticks:
		s.tick += 1
		Winter.tick(s, c, present)


func _news(s: WorldState) -> Array:
	return s.events.filter(func(e: Dictionary) -> bool: return e["type"] == "winter").map(func(e: Dictionary) -> String: return e["data"]["text"])


func _needs() -> void:
	var blankets := [1, 1, 1, 1, 2, 2, 2, 2]
	for n in range(1, 9):
		var s := _valley(_people(n))
		_check("need for %d" % n, Winter.missing(s, c) == {"wood": 3 * n, "bread": 3 * n, "blanket": blankets[n - 1]})
	_check("more than eight count as eight", Winter.missing(_valley(_people(16)), c) == {"wood": 24, "bread": 24, "blanket": 2})
	var s := _valley([])
	_check("nobody there, no winter", s.winter.is_empty() and s.events.is_empty() and Winter.phase(s, c) == Winter.NONE and Winter.missing(s, c).is_empty())
	Winter.tick(s, c, [A])
	_check("without a winter nothing happens", s.winter.is_empty() and s.events.is_empty())
	s = _valley([A])
	_check("only one winter", not Winter.start(s, c, [A, B]) and s.winter["people"] == 1 and _news(s).size() == 1)


func _giving() -> void:
	var s := WorldState.new()
	_fill(s, A, {"wood": 5})
	_check("no gifts before the winter", not Winter.give(s, c, A, tree, "Anna"))
	s = _valley([A])
	_fill(s, A, {"wood": 5, "fish": 1})
	_check("too far away", not Winter.give(s, c, A, tree + Vector3(3.5, 0, 0), "Anna") and not Winter.give(s, c, A, Vector3.INF, "Anna") and not Winter.give(s, c, A, tree + Vector3.UP * 9.0, "Anna"))
	_check("only what is needed", not Winter.give(s, c, A, tree, "Anna", "fish") and not Winter.give(s, c, A, tree, "Anna", "castle"))
	_check("only what I have", not Winter.give(s, c, A, tree, "Anna", "bread"))
	_check("nothing taken so far", s.inventory[A]["items"] == {"wood": 5, "fish": 1} and s.winter["names"].is_empty())
	_check("three bundles, not four", _give_all(s, A) == 3 and s.inventory[A]["items"] == {"wood": 2, "fish": 1} and Winter.missing(s, c) == {"bread": 3, "blanket": 1})
	_fill(s, B, {"wood": 1, "bread": 9, "blanket": 1})
	_check("I can choose the piece", Winter.give(s, c, B, tree, "Ben", "blanket") and s.inventory[B]["items"] == {"wood": 1, "bread": 9})
	_give_all(s, B)
	_check("names in order of the first gift", s.winter["names"] == ["a", "Ben"] and s.winter["gave"] == {A: 3, B: 4})
	_check("full means full", Winter.missing(s, c).is_empty() and not Winter.give(s, c, B, tree, "Ben"))


func _clock() -> void:
	var s := _valley([A])
	_pass(s, 5000, [])
	_check("the clock stands in an empty valley", s.winter["clock"] == 0 and s.tick == 5000 and s.winter["counted"] == {A: 0})
	_pass(s, PREPARE - 1, [A])
	_check("six days to prepare", Winter.phase(s, c) == Winter.PREPARE)
	_pass(s, 1, [A])
	_check("then winter comes", Winter.phase(s, c) == Winter.NIGHTS and _news(s).size() == 2 and s.winter["nights"].is_empty())
	_pass(s, DAY - 1, [A])
	_pass(s, 999, [])
	_check("a night waits as well", s.winter["nights"].is_empty())
	_pass(s, 1, [A])
	_check("the first night ends after a day", s.winter["nights"].size() == 1)
	_pass(s, 2 * DAY, [A])
	_check("three nights, then it is over", Winter.phase(s, c) == Winter.OVER and s.winter["ended"] == s.tick)
	var before := s.to_dict()
	_pass(s, 500, [A])
	before["tick"] = s.tick
	_check("afterwards nothing changes", s.to_dict() == before)


func _outcomes() -> void:
	# Alles da
	var s := _valley([A, B])
	_fill(s, A, {"wood": 6, "bread": 4})
	_fill(s, B, {"bread": 2, "blanket": 1})
	_fill(s, "c_two", {"bread": 2})
	_give_all(s, A)
	Winter.give(s, c, B, tree, "Ben")
	Winter.give(s, c, B, tree, "Ben")
	var before := [s.relation("elda", A, "regard"), s.relation("elda", B, "regard"), s.relation("hazel", A, "regard")]
	_fill(s, "c_two", {"blanket": 1})
	_give_all(s, "c_two")
	_pass(s, PREPARE + DAY, [A, B])
	_check("a night uses one of each per person", s.winter["have"] == {"wood": 4, "bread": 4, "blanket": 1} and s.winter["nights"] == [{"held": true, "lacked": []}])
	_check("enough stays enough", Winter.missing(s, c).is_empty())
	_pass(s, 2 * DAY, [A, B])
	_check("the tree still stands", s.winter["outcome"] == Winter.KEPT and _news(s)[-1].contains("carries your names"))
	_check("the three thank everybody with three pieces", s.relation("elda", A, "regard") == before[0] + 4 and s.relation("mira", A, "regard") == 4 and s.relation("bram", A, "regard") == 4)
	_check("two pieces are no reason, Hazel lives elsewhere", s.relation("elda", B, "regard") == before[1] and s.relation("hazel", A, "regard") == before[2])
	_check("nobody becomes richer", s.inventory[A] == {"coins": 10, "items": {}})
	# Nichts da
	s = _valley([A])
	_fill(s, A, {"wood": 1})
	_give_all(s, A)
	Economy.stock(s, c, "elda", "bread")
	var purse := Economy.purse(s, c, "elda")
	var wallet := JSON.stringify(s.inventory)
	var relations := JSON.stringify(s.relations)
	_pass(s, ALL, [A])
	_check("the tree was burned", s.winter["outcome"] == Winter.BURNED and _news(s)[-1].contains("sapling"))
	_check("Elda's shelf is empty, her purse lighter", Economy.stock(s, c, "elda", "bread") == 0 and Economy.purse(s, c, "elda") == purse - 12)
	_check("players lose nothing", JSON.stringify(s.inventory) == wallet and JSON.stringify(s.relations) == relations)
	_check("the news say what was missing", _news(s)[2] == "The first night was cold. There was not enough bread and blankets." and _news(s)[3].contains("not enough firewood, bread and blankets"))
	# Genau zwei von drei
	for held in 4:
		s = _valley([A])
		_fill(s, A, {"wood": 3, "bread": held, "blanket": 1})
		_give_all(s, A)
		_pass(s, ALL, [A])
		_check("%d of three nights" % held, s.winter["nights"].filter(func(n: Dictionary) -> bool: return n["held"]).size() == held and s.winter["outcome"] == (Winter.KEPT if held >= 2 else Winter.BURNED))
	s = _valley([A])
	_fill(s, A, {"wood": 3, "bread": 3})
	_give_all(s, A)
	_pass(s, ALL, [A])
	_check("without blankets every night is cold", s.winter["outcome"] == Winter.BURNED and _news(s)[2] == "The first night was cold. There were not enough blankets.")


func _resupply() -> void:
	var s := _valley([A])
	_pass(s, PREPARE + DAY, [A])
	_check("after a cold night two nights remain", not s.winter["nights"][0]["held"] and Winter.missing(s, c) == {"wood": 2, "bread": 2, "blanket": 1})
	_pass(s, DAY - 1, [A])
	_fill(s, A, {"wood": 9, "bread": 9, "blanket": 9})
	_check("help is welcome until the last moment", _give_all(s, A) == 5)
	_pass(s, DAY + 1, [A])
	_check("and saves the winter", s.winter["outcome"] == Winter.KEPT)
	_check("too late is too late", not Winter.give(s, c, A, tree, "Anna"))


func _absence() -> void:
	var s := _valley([A, B, "c_third"])
	_pass(s, 5, [A, B, "c_third", "c_late", "c_later"])
	_check("newcomers do not raise the need", s.winter["people"] == 3 and Winter.missing(s, c)["wood"] == 9)
	_fill(s, "c_late", {"wood": 1})
	_check("but they can help", Winter.give(s, c, "c_late", tree, "Lea") and s.winter["names"] == ["Lea"])
	_pass(s, DAY, [A, "c_third"])
	_check("one day away is fine", s.winter["people"] == 3)
	_pass(s, 1, [A, "c_third"])
	_check("longer lowers the need", s.winter["people"] == 2 and Winter.missing(s, c) == {"wood": 5, "bread": 6, "blanket": 1})
	_pass(s, 5, [A, B, "c_third"])
	_check("coming back does not raise it", s.winter["people"] == 2)
	_pass(s, 2, [A])
	_pass(s, 400, [])
	_check("an empty valley sends nobody away", s.winter["people"] == 2)
	_pass(s, 2 * DAY, ["c_late"])
	_check("whoever is there still needs a fire", s.winter["people"] == 1 and s.winter["counted"].is_empty() and Winter.missing(s, c) == {"wood": 2, "bread": 3, "blanket": 1})
	# Mehr als acht: Erst wenn weniger als acht bleiben, sinkt der Bedarf
	s = _valley(_people(10))
	_pass(s, DAY + 1, _people(8))
	_check("two of ten leave, eight still count", s.winter["people"] == 8)
	_pass(s, DAY + 1, _people(7))
	_check("the next one lowers it", s.winter["people"] == 7)
	# Rechtzeitig wieder da: die Abwesenheit zählt von vorn
	s = _valley([A, B])
	for i in 4:
		_pass(s, DAY, [A])
		_pass(s, 1, [A, B])
	_check("short breaks do not add up", s.winter["people"] == 2)


func _saving() -> void:
	var s := _valley([A, B])
	_fill(s, A, {"wood": 5, "bread": 6, "blanket": 1})
	_give_all(s, A)
	_pass(s, PREPARE + DAY + 17, [A])
	var path := "user://winter_test.json"
	_check("saved in the middle of the night", SaveGame.save(s, path))
	var copy := SaveGame.load_state(path)
	_check("the winter is all there", copy != null and copy.winter == s.winter and copy.winter["clock"] is int)
	for world: WorldState in [s, copy]:
		_pass(world, 2 * DAY - 17, [A])
	_check("it goes on as if nothing had happened", copy.winter == s.winter and not s.winter["outcome"].is_empty() and _news(copy) == _news(s))
	var old := s.to_dict()
	old.erase("winter")
	var valley := WorldState.from_dict(JSON.parse_string(JSON.stringify(old)))
	_check("older valleys load without a winter", valley.winter.is_empty() and valley.tick == s.tick)
	_check("and can still have one", Winter.start(valley, c, [A]))
	var broken := [null, [], "x", {"clock": 3}, {"started": 1, "ended": -1, "clock": "x"}]
	_check("a damaged winter is no winter", broken.all(func(data: Variant) -> bool: return Winter.restore(data).is_empty()))


## Auf dem Server sieht niemand, wie viel andere gaben
func _views() -> void:
	var s := _valley([A, B])
	_fill(s, A, {"wood": 4})
	_fill(s, B, {"bread": 1})
	Winter.give(s, c, A, tree, "Anna")
	Winter.give(s, c, A, tree, "Anna")
	Winter.give(s, c, B, tree, "Ben")
	var sync := StateSync.new()
	sync.private_views = true
	sync.step(s, [A, B])
	Winter.give(s, c, A, tree, "Anna")
	_pass(s, 3, [A, B])
	var full := s.winter.duplicate(true)
	sync.step(s, [A, B])
	_check("splitting leaves the winter alone", s.winter == full)
	var view: Dictionary = JSON.parse_string(JSON.stringify(sync.full(B)))
	var seen := {"common": {}, "own": {}}
	StateSync.patch(seen["common"], view["common"])
	StateSync.patch(seen["own"], view["own"])
	var raw := StateSync.join(seen["common"], seen["own"])
	var theirs := WorldState.from_dict(raw)
	_check("everybody sees the common store", theirs.winter["have"] == {"wood": 3, "bread": 1} and theirs.winter["names"] == ["Anna", "Ben"] and theirs.winter["clock"] == 3)
	_check("the same is missing for everybody", Winter.missing(theirs, c) == Winter.missing(s, c))
	_check("only my own share is shown", theirs.winter["gave"] == {B: 1} and not JSON.stringify(raw["winter"]).contains(A) and not JSON.stringify(raw["events"]).contains(A))


## Befehl, Reichweite, Uhr und Start über die Eingänge des Spiels
func _world() -> void:
	World.reset()
	var player := Node3D.new()
	player.add_to_group("player")
	add_child(player)
	var me := World.LOCAL_PLAYER_ID
	_fill(World.state, me, {"wood": 2})
	player.global_position = tree
	_check("players cannot call the winter", not "start_winter" in Net.CLIENT_COMMANDS and "winter_gift" in Net.CLIENT_COMMANDS and Net.PROTOCOL == 8)
	_check("no winter, no gift", not World.apply(me, {"cmd": "winter_gift"})["ok"])
	_check("the developer can", World.start_winter() and World.state.winter["people"] == 1 and not World.start_winter())
	player.global_position = Vector3(5, 0, 0)
	_check("too far from the tree", not World.apply(me, {"cmd": "winter_gift"})["ok"])
	player.global_position = tree
	Net.local_name = "Tom"
	_check("a gift by command", World.apply(me, {"cmd": "winter_gift"})["ok"] and World.apply(me, {"cmd": "winter_gift", "item": "wood"})["ok"] and World.state.winter["names"] == ["Tom"])
	_check("nonsense is refused", not World.apply(me, {"cmd": "winter_gift", "item": 7})["ok"] and not World.apply(me, {"cmd": "winter_gift", "item": {"a": 1}})["ok"])
	World.advance()
	_check("the clock runs with the world", World.state.winter["clock"] == 1)
	_check("the journal tells of it", "\n".join(Chronicle.render(World.state, c, me)).contains("Winter is six days off"))
	World.set_in_menu(true)
	_check("nothing happens in the menu", not World.apply(me, {"cmd": "winter_gift"})["ok"])
	World.set_in_menu(false)
	World._clock.paused = true
	# Eigener Server: Uhr steht ohne Gäste, Start über die Datei
	World.reset()
	var old_path := World.save_path
	World.save_path = "user://winter_test_world.json"
	var note := "user://winter_test_world.winter"
	ServerArgs.forced = true
	Net.role = Net.Role.HOST
	Net.dedicated = true
	Net.players = {}
	FileAccess.open(note, FileAccess.WRITE).close()
	World._watch_for_winter()
	_check("an empty server starts no winter and drops the note", World.state.winter.is_empty() and not FileAccess.file_exists(note))
	Net.players = {7: {"id": A, "name": "Anna"}, 8: {"id": B, "name": "Ben"}}
	World._watch_for_winter()
	_check("no note, no winter", World.state.winter.is_empty())
	FileAccess.open(note, FileAccess.WRITE).close()
	World._watch_for_winter()
	_check("the note announces it for everybody there", World.state.winter.get("people", 0) == 2 and not FileAccess.file_exists(note))
	Net.players = {}
	var tick: int = World.state.tick
	World.advance()
	_check("the world goes on, the winter waits", World.state.tick == tick + 1 and World.state.winter["clock"] == 0)
	Net.players = {7: {"id": A, "name": "Anna"}}
	World.advance()
	_check("one visitor is enough", World.state.winter["clock"] == 1 and World.state.winter["counted"] == {A: 0, B: 1})
	Net.players = {}
	Net.role = Net.Role.OFFLINE
	Net.dedicated = false
	ServerArgs.forced = false
	World.save_path = old_path
	World.reset()
	_check("a new valley has no winter", World.state.winter.is_empty())
	player.free()


## Fleißige Bots mit Startmünzen
func _replayed() -> void:
	for people: int in [1, 2, 4, 8]:
		for seed_value in [11, 12, 13]:
			var end := Bots.new().play(seed_value, people, 0.0, false, people == 1)  # allein reicht Holz verkaufen nicht immer
			_check("%d diligent bots, seed %d: %d nights, full after %.0f min" % [people, seed_value, end["held"], end["ready"]], end["outcome"] == Winter.KEPT)
	World.reset()


## Messlauf: keine Prüfung, nur Zahlen
func _measure(runs: int) -> void:
	var only := ServerArgs.value("people", "")
	c.winter["people_per_blanket"] = int(ServerArgs.value("blanket", str(c.winter["people_per_blanket"])))
	for people: int in ([1, 2, 4, 8] if only.is_empty() else [int(only)]):
		var kept := 0
		var ready := []
		var sold := []
		var nights := [0, 0, 0, 0]
		for i in runs:
			var end := Bots.new().play(101 + i, people, float(ServerArgs.value("rest", "0")), ServerArgs.value("team", "") == "on", ServerArgs.value("crafty", "") == "on")
			kept += int(end["outcome"] == Winter.KEPT)
			nights[end["held"]] += 1
			ready.append(end["ready"] if end["ready"] >= 0.0 else 999.0)
			sold.append(end["sold"])
		ready.sort()
		sold.sort()
		print("MEASURED people=%d kept=%d/%d nights(0..3)=%s full_min: median %.1f, longest %.1f (999 = never); coins earned: median %d, most %d" % [people, kept, runs, nights, ready[runs / 2], ready[-1], sold[runs / 2], sold[-1]])


## Der Platz am Baum ist frei und zu Fuß erreichbar
func _in_the_village() -> void:
	var scene := (load("res://scenes/main3d.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().create_timer(0.3).timeout
	World._clock.paused = true
	var clear := CombatObstacles.list.all(func(o: Vector3) -> bool: return Vector2(o.x, o.y).distance_to(Winter.place(c)) > o.z + 0.9)
	_check("nothing stands where the tree goes", clear and tree.y < 3.0)
	_check("the watch fire is out of reach there", Winter.place(c).distance_to(Projects.place(c, "watchfire")) > 6.1)
	scene.queue_free()
	await get_tree().create_timer(0.6).timeout  # die Tonspuren der Szene enden erst nach dem nächsten Mischen
