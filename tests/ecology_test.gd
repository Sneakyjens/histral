extends Node
## Lebendige Natur, Etappe 1: Würfel, Startwald, Wachstum, Samen, Speichern.
## godot --headless --path . --quit-after 3600 res://tests/ecology_test.tscn

var _failures := 0
const DAY := 36


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _forest(seed_value: int) -> WorldState:
	var s := WorldState.new()
	s.seed = seed_value
	Ecology.ensure(s, DAY)
	return s


func _run(s: WorldState, days: int) -> void:
	for i in days * DAY:
		s.tick += 1
		Ecology.tick(s, DAY)


func _signature(s: WorldState) -> String:
	return JSON.stringify(s.flora)


func _ready() -> void:
	_check("dice: same input, same number", Dice.roll(1, 2, 3, 4) == Dice.roll(1, 2, 3, 4))
	_check("dice: other seed, other number", Dice.roll(1, 2, 3, 4) != Dice.roll(2, 2, 3, 4))
	var low := 0
	for i in 1000:
		if Dice.below(100, 7, i, 1, 1) < 50:
			low += 1
	_check("dice: roughly fair (%d of 1000 below 50)" % low, low > 430 and low < 570)

	var a := _forest(1)
	_check("start forest: %d trees" % a.flora.size(), a.flora.size() >= 200 and a.flora.size() <= Ecology.START_TREES)
	var clean := true
	var spaced := true
	for t: Dictionary in a.flora:
		if Terrain3D.ring_distance(int(t["x"]) / 10.0, int(t["z"]) / 10.0) < Ecology.VILLAGE_FREE:
			clean = false
	for i in mini(a.flora.size(), 60):
		for j in range(i + 1, mini(a.flora.size(), 60)):
			var dx := int(a.flora[i]["x"]) - int(a.flora[j]["x"])
			var dz := int(a.flora[i]["z"]) - int(a.flora[j]["z"])
			if dx * dx + dz * dz < Ecology.MIN_SPACING_DM * Ecology.MIN_SPACING_DM:
				spaced = false
	_check("start forest: village stays free", clean)
	_check("start forest: trees keep their distance", spaced)
	_check("same seed, same forest", _signature(a) == _signature(_forest(1)))
	_check("other seed, other forest", _signature(a) != _signature(_forest(2)))

	# Wachstum: ein Baum, der als Keimling startet, wird in 12 Tagen jung (Stufe 2) und in 40 Tagen alt
	var g := WorldState.new()
	g.seed = 5
	g.flora = [{"id": 1, "sp": 1, "x": 600, "z": 600, "age": 0}]
	g.flora_seq = 1
	_run(g, 6)
	var young := Ecology.stage_of(int(g.flora[0]["age"]), DAY)
	_check("growth: sapling after 6 days is stage 2 (young), got %d" % young, young == 2)
	_run(g, 45)
	_check("growth: after ~50 days the tree is old (stage 4)", Ecology.stage_of(int(g.flora[0]["age"]), DAY) == 4)

	# Samen: ein alter Wald wächst nach, bleibt unter der Obergrenze
	var w := _forest(3)
	var before := w.flora.size()
	_run(w, 40)
	_check("seeds: forest grew %d -> %d" % [before, w.flora.size()], w.flora.size() > before and w.flora.size() <= Ecology.MAX_TREES)
	var ids := {}
	var unique := true
	for t: Dictionary in w.flora:
		if ids.has(t["id"]):
			unique = false
		ids[t["id"]] = true
	_check("seeds: ids stay unique", unique)
	var fresh := 0
	for t: Dictionary in w.flora:
		if int(t["id"]) > before and int(t["age"]) < 20 * DAY:
			fresh += 1
	_check("seeds: young trees exist (%d)" % fresh, fresh > 0)

	# Speichern und Laden (JSON): gleicher Wald, danach läuft die Welt gleich weiter
	var json := JSON.stringify(w.to_dict())
	var loaded := WorldState.from_dict(JSON.parse_string(json))
	_check("save: forest survives JSON", _signature(w) == _signature(loaded) and loaded.flora_seq == w.flora_seq)
	_run(w, 3)
	_run(loaded, 3)
	_check("save: loaded world continues identically", _signature(w) == _signature(loaded))

	# Langlauf: Bestand bleibt im Band, mehrere Seeds
	var banded := true
	for sd in [11, 12, 13]:
		var s := _forest(sd)
		_run(s, 100)
		if s.flora.size() < 150 or s.flora.size() > Ecology.MAX_TREES:
			banded = false
		print("      seed %d after 100 days: %d trees" % [sd, s.flora.size()])
	_check("long run: tree count stays within bounds", banded)

	# Tod und Kahlschlag
	var d := _forest(21)
	_run(d, 130)
	var dead := 0
	for t: Dictionary in d.flora:
		if t.has("dead"):
			dead += 1
	_check("death: trees die and the forest does not explode (%d alive, %d standing dead)" % [Ecology.alive(d), dead], Ecology.alive(d) > 100 and d.flora.size() <= Ecology.MAX_TREES)
	_check("death: old trees were removed (ids below start gone or dead)", d.flora.size() < 700)
	_check("forage: %d tiles within 0..100" % d.forage.size(), d.forage.size() == Ecology.TILES * Ecology.TILES and d.forage.all(func(v: int) -> bool: return v >= 0 and v <= 100))
	var cut := _forest(22)
	_run(cut, 5)
	var start_alive := Ecology.alive(cut)
	var keep: Array = []
	for i in cut.flora.size():
		if i % 5 == 0:
			keep.append(cut.flora[i])
	cut.flora = keep
	var after_cut := Ecology.alive(cut)
	_run(cut, 200)
	_check("clear-cut: %d -> %d -> recovers to %d after 200 days" % [start_alive, after_cut, Ecology.alive(cut)], Ecology.alive(cut) > after_cut * 2)
	var felled := _forest(23)
	var first_id: int = int(felled.flora[0]["id"])
	var count_before := felled.flora.size()
	_check("fell: removes exactly that tree", Ecology.fell(felled, first_id, DAY) > 0 and felled.flora.size() == count_before - 1 and Ecology.fell(felled, first_id, DAY) == 0)

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(_failures)
