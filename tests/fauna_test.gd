extends Node
## Lebendige Natur, Etappe 3: Hasen, Rehe, Wölfe, Rudel, Fortpflanzung, Untergrenzen.
## godot --headless --path . --quit-after 7200 res://tests/fauna_test.tscn

var _failures := 0
const DAY := 36


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _world(seed_value: int) -> WorldState:
	var s := WorldState.new()
	s.seed = seed_value
	Ecology.ensure(s, DAY)
	return s


func _run(s: WorldState, days: int, stats := {}) -> void:
	for i in days * DAY:
		s.tick += 1
		Ecology.tick(s, DAY)
		if i % DAY == 2:
			stats["min_wolves"] = mini(int(stats.get("min_wolves", 99)), s.wolves.size())
			stats["max_wolves"] = maxi(int(stats.get("max_wolves", 0)), s.wolves.size())
			stats["max_packs"] = maxi(int(stats.get("max_packs", 0)), s.packs.size())
			var herds := 0
			for h: Dictionary in s.deer:
				herds += int(h["count"])
			stats["min_deer"] = mini(int(stats.get("min_deer", 999)), herds)
			stats["max_deer"] = maxi(int(stats.get("max_deer", 0)), herds)
			if s.packs.size() > 0:
				stats["pack_days"] = int(stats.get("pack_days", 0)) + 1


func _sig(s: WorldState) -> String:
	return JSON.stringify([s.wolves, s.packs, s.deer, s.hares, s.nature_log])


func _ready() -> void:
	var a := _world(1)
	_check("start: %d wolves, %d herds, %d hare tiles" % [a.wolves.size(), a.deer.size(), a.hares.size()], a.wolves.size() == Fauna.FIRST_PACK + 1 and a.deer.size() == 5 and a.hares.size() == 576)
	_check("same seed, same fauna", _sig(a) == _sig(_world(1)))
	_check("other seed, other fauna", _sig(a) != _sig(_world(2)))

	# Langlauf über mehrere Seeds: Bestände bleiben im Band, nichts stirbt aus, Rudel entstehen
	var seeds_with_pack := 0
	var runs := 0
	for sd in [31, 32, 33, 34, 35, 36]:
		var s := _world(sd)
		var stats := {}
		_run(s, 120, stats)
		var hare_total := 0
		for h in s.hares:
			hare_total += int(h)
		var pack_seen: bool = int(stats.get("pack_days", 0)) > 0
		if pack_seen:
			seeds_with_pack += 1
		runs += 1
		print("      seed %d: wolves %d..%d now %d, packs max %d (days with a pack %d), deer %d..%d, hares %d, log %d" % [sd, stats["min_wolves"], stats["max_wolves"], s.wolves.size(), stats["max_packs"], stats.get("pack_days", 0), stats["min_deer"], stats["max_deer"], hare_total, s.nature_log.size()])
		_check("seed %d: wolves stay within 1..%d" % [sd, Fauna.MAX_WOLVES], int(stats["min_wolves"]) >= 1 and int(stats["max_wolves"]) <= Fauna.MAX_WOLVES)
		_check("seed %d: packs <= %d, deer herds <= %d" % [sd, Fauna.MAX_PACKS, Fauna.MAX_HERDS], int(stats["max_packs"]) <= Fauna.MAX_PACKS and s.deer.size() <= Fauna.MAX_HERDS)
		_check("seed %d: deer never negative and not extinct at the end" % sd, int(stats["min_deer"]) >= 0 and not s.deer.is_empty())
		var ok := true
		for h in s.hares:
			if int(h) < 0 or int(h) > Fauna.HARE_MAX:
				ok = false
		for v in s.forage:
			if int(v) < 0 or int(v) > 100:
				ok = false
		_check("seed %d: hares and grass stay in range" % sd, ok)
	_check("packs form in most worlds (%d of %d)" % [seeds_with_pack, runs], seeds_with_pack >= runs - 1)

	# Speichern/Laden
	var w := _world(40)
	_run(w, 40)
	var loaded := WorldState.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_check("save: fauna survives JSON", _sig(w) == _sig(loaded) and loaded.fauna_seq == w.fauna_seq)
	_run(w, 5)
	_run(loaded, 5)
	_check("save: loaded world continues identically", _sig(w) == _sig(loaded))

	# Szenario: alle Wölfe getötet -> Zuwanderung bringt neue
	var k := _world(41)
	k.wolves = []
	k.packs = []
	_run(k, 25)
	_check("scenario: killed wolves are replaced by immigrants (%d)" % k.wolves.size(), k.wolves.size() >= 2)
	# Szenario: kein Wild -> Wölfe hungern
	var h := _world(42)
	h.deer = []
	for i in h.hares.size():
		h.hares[i] = 0
	_run(h, 3)
	var hungry := 0
	for wolf: Dictionary in h.wolves:
		if int(wolf["hunger"]) >= 50:
			hungry += 1
	_check("scenario: without prey wolves get hungry (%d of %d)" % [hungry, h.wolves.size()], hungry >= 1)

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(_failures)
