extends Node
## Natur und Lagen: hungrige Wölfe ziehen zum Hof und treiben den Druck, Holz aus toten Stämmen, Natur-Fakten im Prompt.
## godot --headless --path . --quit-after 7200 res://tests/nature_coupling_test.tscn

var _failures := 0
var c: WorldContent
const DAY := 36


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _world(seed_value: int) -> WorldState:
	var s := WorldState.new()
	s.seed = seed_value
	s.set_initial_relations(c.rules.get("relations", {}))
	Ecology.ensure(s, DAY)
	return s


func _tick(s: WorldState, starve := false) -> void:
	if starve:  # kein Wild: Hasen und Rehe sofort weg
		s.deer = []
		for i in s.hares.size():
			s.hares[i] = 0
	RumorSpread.tick(s, c)


func _ready() -> void:
	c = WorldContent.load_default()
	c.rules["event_chance_percent"] = 0

	# 1. Ohne Wild ziehen Wölfe zum Hof; der Wolfsdruck steigt
	var reached := 0
	var well_fed_high := 0
	for sd in [51, 52, 53, 54, 55]:
		var s := _world(sd)
		var peak_threat := 0
		var peak_pressure := 0
		for i in 25 * DAY:
			_tick(s, true)
			if i % DAY == 5:
				peak_threat = maxi(peak_threat, Fauna.farm_threat(s))
				peak_pressure = maxi(peak_pressure, int(s.pressure.get("farm", 0)))
		print("      starving seed %d: peak threat %d, peak pressure %d, wolves left %d" % [sd, peak_threat, peak_pressure, s.wolves.size()])
		if peak_threat > 0 and peak_pressure > 60:
			reached += 1
		var f := _world(sd)
		var fed_peak := 0
		for i in 25 * DAY:
			_tick(f)
			if i % DAY == 5:
				fed_peak = maxi(fed_peak, int(f.pressure.get("farm", 0)))
		if fed_peak > 60:
			well_fed_high += 1
	_check("without prey, wolves reach the farm and pressure passes the trigger in most worlds (%d of 5)" % reached, reached >= 3)
	_check("with prey in the woods the farm is mostly left alone (%d of 5 worlds hit the trigger)" % well_fed_high, well_fed_high <= reached)

	# 2. Erschlagene Wölfe: Druck klingt ab
	var k := _world(60)
	k.wolves = []
	k.packs = []
	k.pressure["farm"] = 90
	for i in 80:
		_tick(k)
	_check("no wolves: pressure falls (%d)" % int(k.pressure["farm"]), int(k.pressure["farm"]) < 20)

	# 3. Holz aus toten Stämmen in Dorfnähe
	var w := _world(61)
	var before := Economy.stock(w, c, "bram", "wood")
	w.flora = []
	for i in 6:
		w.flora.append({"id": 900 + i, "sp": 1, "x": 300 + i * 20, "z": 200, "age": 3000, "dead": 0})
	w.flora.append({"id": 950, "sp": 1, "x": 900, "z": 900, "age": 3000, "dead": 0})  # weit weg: kein Holz
	w.tick = 20 * DAY
	for i in DAY:
		w.tick += 1
		Ecology.tick(w, DAY, c)
	var after := Economy.stock(w, c, "bram", "wood")
	_check("dead trunks near the village become Bram's firewood (%d -> %d)" % [before, after], after == mini(before + 6, Economy.stock_max(c, "bram", "wood")))
	_check("remote trunks give no wood and vanish", not w.flora.any(func(t: Dictionary) -> bool: return int(t["id"]) == 950))

	# 4. Natur-Fakten im Prompt
	var t := _world(62)
	t.wolves = [{"id": 1, "sex": 0, "age": 40, "hunger": 90, "temper": 50, "pack": 1, "x": 120, "z": -60, "bonds": {}}, {"id": 2, "sex": 1, "age": 40, "hunger": 10, "temper": 50, "pack": 1, "x": 130, "z": -60, "bonds": {}}]
	t.packs = [{"id": 1, "leader": 1, "x": 120, "z": -60, "dx": 120, "dz": -60, "lit": -100}]
	t.deer = [{"id": 99, "count": 2, "x": 0, "z": 0}]
	_check("Bram hears about wolves near the farm, the pack and scarce game", Fauna.facts_text(t, "bram").contains("Wolves have been seen near the farm") and Fauna.facts_text(t, "bram").contains("wolf pack led by") and Fauna.facts_text(t, "bram").contains("little game"))
	_check("Elda does not know the farm news", not Fauna.facts_text(t, "elda").contains("farm"))
	var digits := RegEx.create_from_string("[0-9]")
	_check("nature facts never contain numbers", digits.search(Fauna.facts_text(t, "bram")) == null)

	# 5. Langlauf: Druck bleibt in Grenzen, Welt bleibt stabil
	var stable := true
	for sd in [71, 72, 73]:
		var r := _world(sd)
		for i in 60 * DAY:
			_tick(r)
			var p := int(r.pressure.get("farm", 0))
			if p < 0 or p > 100:
				stable = false
		if r.wolves.size() > Fauna.MAX_WOLVES or r.deer.size() > Fauna.MAX_HERDS:
			stable = false
	_check("long run (3 seeds x 60 days with all rules): bounds hold", stable)

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(_failures)
