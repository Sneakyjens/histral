class_name Fauna
extends RefCounted
## Lebendige Natur, Etappe 3: Tiere als Bestand im Weltzustand (nur Host, einmal pro Spieltag).
## Detailstufen: Hasen = Zahl je Bodenkachel, Rehe = Herden, Wölfe = Einzeltiere mit Namen, Bedürfnissen und Rudeln.
## Alles ganze Zahlen (Positionen in Dezimetern, Alter in Tagen), Zufall nur über Dice. Noch keine Darstellung (Etappe 4).

const NAMES := ["Ash", "Briar", "Cinder", "Dusk", "Ember", "Fern", "Gale", "Hollow", "Iron", "Juniper", "Knoll", "Lark", "Moss", "Nettle", "Onyx", "Pike", "Quill", "Rook", "Sorrel", "Thorn"]
const MAX_WOLVES := 15
const MAX_PACKS := 3
const PACK_MAX := 6
const MAX_HERDS := 8
const HERD_MAX := 8
const HARE_MAX := 3
const ADULT_DAYS := 20
const OLD_WOLF_DAYS := 150
const MEET_DM := 250  # 25 m: so nah müssen sich Wölfe kommen, um sich zu beschnuppern
const BOND_PACK := 30  # ab dieser Zuneigung wird aus zwei Einzelgängern ein Rudel
const LITTER_DAYS := 7
const EDGE_DM := 900
const S_HARE := 200
const S_DEER := 210
const S_WOLF := 220
const S_PACK := 230
const S_BREED := 240
const S_MOVE := 250
const S_IMMI := 260
const FARM := Vector2i(72, -50)  # Bram's Hof in Dezimetern (wie seine Figur in main3d.tscn)
const FARM_RADIUS_DM := 450
const HUNGRY := 60
const QUIET := "wild:last_pack"  # letzter Tag mit einem Rudel aus drei Erwachsenen
const QUIET_DAYS := 4
const FIRST_PACK := 4  # so viele, dass einer allein kaum gewinnt (pack_test)
const BROKEN := "wild:broken"  # Nummer des letzten Ereignisses "Rudel vertrieben"
const BROKEN_DAYS := 3


static func wolf_name(id: int) -> String:
	return NAMES[id % NAMES.size()]


static func ensure(state: WorldState, day_ticks: int) -> void:
	if state.fauna_seq > 0:
		return
	Ecology.ensure_forage(state)
	state.hares = []
	for i in Ecology.TILES * Ecology.TILES:
		state.hares.append(Dice.below(4, state.seed, 0, S_HARE, i))
	for i in 5:
		var at := _ring_point(state, 0, S_DEER, i, 300, 850)
		_add_herd(state, 3 + Dice.below(4, state.seed, 0, S_DEER + 1, i), at)
	for i in FIRST_PACK + 1:
		var at := _ring_point(state, 0, S_WOLF, i, 400, 850)
		var wolf := _add_wolf(state, i % 2, 30 + Dice.below(50, state.seed, 0, S_WOLF + 1, i), at, Dice.below(100, state.seed, 0, S_WOLF + 2, i))
		wolf["hunger"] = 20
	# Alle bis auf einen sind schon ein Rudel
	_settle_pack(state, state.wolves.slice(0, FIRST_PACK))


## Ein Spieltag Tierleben
static func daily(state: WorldState, day_ticks: int) -> void:
	var day := state.tick / day_ticks
	for pack: Dictionary in state.packs:
		pack.erase("flee")  # spätestens am nächsten Tag haben sie sich gefangen
	_hares(state)
	_deer(state, day)
	_wolves(state, day)
	state.deer = state.deer.filter(func(h: Dictionary) -> bool: return int(h["count"]) > 0)
	_bond_and_pack(state)
	_breed(state, day)
	_immigration(state, day)
	while state.nature_log.size() > 40:
		state.nature_log.pop_front()


# ---------------- Hasen und Rehe ----------------

static func _hares(state: WorldState) -> void:
	for i in state.hares.size():
		var h := int(state.hares[i])
		var f := int(state.forage[i])
		if f >= 40 and h < HARE_MAX and Dice.chance(25, state.seed, state.tick, S_HARE, i):
			h += 1
		elif f < 20 and h > 0 and Dice.chance(40, state.seed, state.tick, S_HARE + 1, i):
			h -= 1
		state.hares[i] = h
		state.forage[i] = maxi(0, f - h)


static func _deer(state: WorldState, day: int) -> void:
	var born: Array = []
	for herd: Dictionary in state.deer:
		var id := int(herd["id"])
		var tile := Ecology.tile_index(int(herd["x"]), int(herd["z"]))
		var f := int(state.forage[tile])
		state.forage[tile] = maxi(0, f - 3 * int(herd["count"]))
		if f >= 50 and int(herd["count"]) < HERD_MAX and Dice.chance(12, state.seed, state.tick, S_DEER + 2, id):
			herd["count"] = int(herd["count"]) + 1
		elif f < 10 and Dice.chance(30, state.seed, state.tick, S_DEER + 3, id):
			herd["count"] = int(herd["count"]) - 1
		if Dice.chance(3, state.seed, state.tick, S_DEER + 4, id):
			herd["count"] = int(herd["count"]) - 1  # natürlicher Tod
		if f < 25:
			_graze_elsewhere(state, herd)
		if int(herd["count"]) >= HERD_MAX and state.deer.size() + born.size() < MAX_HERDS and Dice.chance(30, state.seed, state.tick, S_DEER + 5, id):
			herd["count"] = HERD_MAX / 2
			born.append({"count": HERD_MAX / 2, "x": int(herd["x"]) + 200, "z": int(herd["z"]) - 200})
	for b: Dictionary in born:
		_add_herd(state, int(b["count"]), Vector2i(int(b["x"]), int(b["z"])))
	state.deer = state.deer.filter(func(h: Dictionary) -> bool: return int(h["count"]) > 0)
	if state.deer.size() < 2 and day % 5 == 0:
		_add_herd(state, 3, _ring_point(state, state.tick, S_IMMI, 1, 800, 900))
		_log(state, "A herd of deer wandered into the valley.")


static func _graze_elsewhere(state: WorldState, herd: Dictionary) -> void:
	var tx := (int(herd["x"]) + Ecology.TILES * Ecology.TILE_DM / 2) / Ecology.TILE_DM
	var tz := (int(herd["z"]) + Ecology.TILES * Ecology.TILE_DM / 2) / Ecology.TILE_DM
	var best_value := -1
	var best := Vector2i(int(herd["x"]), int(herd["z"]))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var nx := clampi(tx + dx, 0, Ecology.TILES - 1)
			var nz := clampi(tz + dz, 0, Ecology.TILES - 1)
			var value := int(state.forage[nz * Ecology.TILES + nx])
			if value > best_value:
				best_value = value
				best = _tile_center(nx, nz)
	herd["x"] = best.x
	herd["z"] = best.y


# ---------------- Wölfe ----------------

static func _wolves(state: WorldState, day: int) -> void:
	var dead: Dictionary = {}
	var hunted: Dictionary = {}  # Rudel-Kennung -> schon gejagt
	for wolf: Dictionary in state.wolves:
		var id := int(wolf["id"])
		wolf["age"] = int(wolf["age"]) + 1
		wolf["hunger"] = mini(100, int(wolf["hunger"]) + 12)
		var pack := _pack_of(state, int(wolf["pack"]))
		if pack.is_empty():
			wolf["pack"] = 0
			if not _is_live(wolf):
				_wander(state, wolf)
		else:
			if not hunted.has(int(pack["id"])):
				hunted[int(pack["id"])] = true
				if not _pack_has_live(state, int(pack["id"])):
					_move_pack(state, pack)
			if not _is_live(wolf):
				var wide := 60 if int(pack["x"]) == int(pack["dx"]) else 120
				wolf["x"] = int(pack["x"]) + (id * 37 % wide) - wide / 2
				wolf["z"] = int(pack["z"]) + (id * 53 % wide) - wide / 2
		var relief := _hunt(state, wolf, pack) if int(wolf["age"]) >= ADULT_DAYS else 0
		if relief > 0:
			wolf["hunger"] = maxi(0, int(wolf["hunger"]) - relief)
		elif int(wolf["age"]) < ADULT_DAYS and not pack.is_empty():
			wolf["hunger"] = maxi(0, int(wolf["hunger"]) - 6)  # Rudel füttert Welpen
		var dies := false
		if int(wolf["hunger"]) >= 100 and Dice.chance(35, state.seed, state.tick, S_WOLF + 3, id):
			dies = true
		if int(wolf["age"]) >= OLD_WOLF_DAYS and Dice.chance(5, state.seed, state.tick, S_WOLF + 4, id):
			dies = true
		if dies:
			dead[id] = true
	for id: int in dead:
		_remove_wolf(state, id)


## Jagd: Erfolg je nach Beutedichte in der Nähe. Rudel jagen einmal pro Tag gemeinsam (Erfolg gilt dann für alle).
static func _hunt(state: WorldState, wolf: Dictionary, pack: Dictionary) -> int:
	var key := int(pack["id"]) if not pack.is_empty() else -int(wolf["id"])
	var x := int(wolf["x"])
	var z := int(wolf["z"])
	var prey := _prey_score(state, x, z)
	var chance := clampi(10 + prey * 7, 10, 80)
	if not Dice.chance(chance, state.seed, state.tick, S_WOLF + 5, key):
		return 0
	return _take_prey(state, x, z)


static func _prey_score(state: WorldState, x: int, z: int) -> int:
	var score := 0
	for herd: Dictionary in state.deer:
		if _near(x, z, int(herd["x"]), int(herd["z"]), 250):
			score += int(herd["count"])
	var centre := Ecology.tile_index(x, z)
	var hares := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var index := centre + dz * Ecology.TILES + dx
			if index >= 0 and index < state.hares.size():
				hares += int(state.hares[index])
	return score + hares / 4


static func _take_prey(state: WorldState, x: int, z: int) -> int:
	for herd: Dictionary in state.deer:
		if _near(x, z, int(herd["x"]), int(herd["z"]), 250):
			herd["count"] = int(herd["count"]) - 1
			return 60  # Reh: sättigt gut
	var centre := Ecology.tile_index(x, z)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var index := centre + dz * Ecology.TILES + dx
			if index >= 0 and index < state.hares.size() and int(state.hares[index]) > 0:
				state.hares[index] = int(state.hares[index]) - 1
				return 35  # Hase: kleine Mahlzeit
	return 0


static func _wander(state: WorldState, wolf: Dictionary) -> void:
	var id := int(wolf["id"])
	var hungry_drift := int(wolf["hunger"]) >= HUNGRY and _prey_score(state, int(wolf["x"]), int(wolf["z"])) < 3
	for attempt in 4:
		var angle: float = Dice.below(3600, state.seed, state.tick, S_MOVE + attempt, id) / 3600.0 * TAU
		var step := 200 + Dice.below(300, state.seed, state.tick, S_MOVE + 10 + attempt, id)
		if hungry_drift:  # Hunger und kein Wild: Richtung Hof ziehen (Schafe)
			angle = atan2(float(FARM.y - int(wolf["z"])), float(FARM.x - int(wolf["x"]))) + (Dice.below(100, state.seed, state.tick, S_MOVE + 30 + attempt, id) - 50) / 100.0
		var nx := clampi(int(wolf["x"]) + int(cos(angle) * step), -EDGE_DM, EDGE_DM)
		var nz := clampi(int(wolf["z"]) + int(sin(angle) * step), -EDGE_DM, EDGE_DM)
		if Terrain3D.ring_distance(nx / 10.0, nz / 10.0) >= Ecology.VILLAGE_FREE + 5.0 and not Hamlet.settled(nx / 10.0, nz / 10.0):
			wolf["x"] = nx
			wolf["z"] = nz
			return


static func _move_pack(state: WorldState, pack: Dictionary) -> void:
	var id := int(pack["id"])
	_drift_den(state, pack)
	if Dice.chance(60, state.seed, state.tick, S_MOVE + 22, id):  # an den meisten Tagen liegen sie am Bau
		pack["x"] = int(pack["dx"])
		pack["z"] = int(pack["dz"])
		return
	pack["x"] = int(pack["dx"]) + Dice.below(800, state.seed, state.tick, S_MOVE + 20, id) - 400
	pack["z"] = int(pack["dz"]) + Dice.below(800, state.seed, state.tick, S_MOVE + 21, id) - 400


# ---------------- Zuneigung und Rudel ----------------

static func _bond_and_pack(state: WorldState) -> void:
	var wolves: Array = state.wolves
	for i in wolves.size():
		var a: Dictionary = wolves[i]
		_decay(a)
		if int(a["age"]) < ADULT_DAYS:
			continue
		for j in range(i + 1, wolves.size()):
			var b: Dictionary = wolves[j]
			if int(b["age"]) < ADULT_DAYS or int(a["pack"]) == int(b["pack"]) and int(a["pack"]) != 0:
				continue
			if not (int(a["pack"]) == 0 or int(b["pack"]) == 0):
				continue  # zwei verschiedene Rudel: Kämpfe kommen später
			if not _near(int(a["x"]), int(a["z"]), int(b["x"]), int(b["z"]), MEET_DM):
				continue
			var like := 8 + (100 - absi(int(a["temper"]) - int(b["temper"]))) / 10 + Dice.below(8, state.seed, state.tick, S_PACK, int(a["id"]) * 100 + int(b["id"]))
			_bond(a, int(b["id"]), like)
			_bond(b, int(a["id"]), like)
			if int(_bonds(a).get(str(int(b["id"])), 0)) >= BOND_PACK:
				_join_or_form(state, a, b)


static func _bonds(wolf: Dictionary) -> Dictionary:
	return wolf["bonds"]


static func _bond(wolf: Dictionary, other: int, amount: int) -> void:
	var bonds := _bonds(wolf)
	bonds[str(other)] = mini(100, int(bonds.get(str(other), 0)) + amount)
	while bonds.size() > 3:  # höchstens drei Bindungen, die schwächste fällt weg
		var weakest := ""
		for key in bonds:
			if weakest == "" or int(bonds[key]) < int(bonds[weakest]):
				weakest = key
		bonds.erase(weakest)


static func _decay(wolf: Dictionary) -> void:
	var bonds := _bonds(wolf)
	for key in bonds.keys():
		bonds[key] = int(bonds[key]) - 3
		if int(bonds[key]) <= 0:
			bonds.erase(key)


static func _join_or_form(state: WorldState, a: Dictionary, b: Dictionary) -> void:
	var a_pack := int(a["pack"])
	var b_pack := int(b["pack"])
	if a_pack == 0 and b_pack == 0:
		if state.packs.size() >= MAX_PACKS:
			return
		var leader: Dictionary = a if int(a["age"]) >= int(b["age"]) else b
		state.fauna_seq += 1
		var pack := {"id": state.fauna_seq, "leader": int(leader["id"]), "x": int(leader["x"]), "z": int(leader["z"]), "dx": int(leader["x"]), "dz": int(leader["z"]), "lit": -100}
		state.packs.append(pack)
		a["pack"] = int(pack["id"])
		b["pack"] = int(pack["id"])
		_log(state, "%s and %s found each other. A wolf pack formed %s, led by %s." % [wolf_name(int(a["id"])), wolf_name(int(b["id"])), _where(pack), wolf_name(int(leader["id"]))])
		return
	var pack_id := maxi(a_pack, b_pack)
	var joiner: Dictionary = a if a_pack == 0 else b
	if _members(state, pack_id).size() < PACK_MAX:
		joiner["pack"] = pack_id
		_log(state, "%s joined the pack of %s." % [wolf_name(int(joiner["id"])), wolf_name(int(_pack_of(state, pack_id)["leader"]))])


# ---------------- Fortpflanzung ----------------

static func _breed(state: WorldState, day: int) -> void:
	for pack: Dictionary in state.packs:
		var members := _members(state, int(pack["id"]))
		if members.size() > PACK_MAX:
			_disperse(state, pack, members)
			continue
		if state.wolves.size() >= MAX_WOLVES or day - int(pack["lit"]) < LITTER_DAYS:
			continue
		var male := false
		var female := false
		var hunger := 0
		for m: Dictionary in members:
			if int(m["age"]) >= ADULT_DAYS:
				male = male or int(m["sex"]) == 0
				female = female or int(m["sex"]) == 1
			hunger += int(m["hunger"])
		if not (male and female) or hunger / maxi(members.size(), 1) > 50:
			continue
		if not Dice.chance(20, state.seed, state.tick, S_BREED, int(pack["id"])):
			continue
		pack["lit"] = day
		var pups := 1 + Dice.below(3, state.seed, state.tick, S_BREED + 1, int(pack["id"]))
		for k in pups:
			if state.wolves.size() >= MAX_WOLVES:
				break
			var pup := _add_wolf(state, Dice.below(2, state.seed, state.tick, S_BREED + 2, k + int(pack["id"]) * 10), 0, Vector2i(int(pack["x"]), int(pack["z"])), Dice.below(100, state.seed, state.tick, S_BREED + 3, k + int(pack["id"]) * 10))
			pup["pack"] = int(pack["id"])
		_log(state, "The pack of %s has pups." % wolf_name(int(pack["leader"])))


## Rudel zu groß: die jüngsten Erwachsenen ziehen als Einzelgänger weg
static func _disperse(state: WorldState, pack: Dictionary, members: Array) -> void:
	var adults: Array = members.filter(func(m: Dictionary) -> bool: return int(m["age"]) >= ADULT_DAYS and int(m["id"]) != int(pack["leader"]))
	adults.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return int(p["age"]) < int(q["age"]))
	for k in mini(2, adults.size()):
		var w: Dictionary = adults[k]
		w["pack"] = 0
		w["x"] = clampi(int(w["x"]) + 600, -EDGE_DM, EDGE_DM)
		w["bonds"] = {}
		_log(state, "%s left the pack of %s to roam alone." % [wolf_name(int(w["id"])), wolf_name(int(pack["leader"]))])


static func _immigration(state: WorldState, day: int) -> void:
	if state.wolves.size() < 3 and day % 10 == 0:
		for k in 2:
			var wolf := _add_wolf(state, k, 40, _ring_point(state, state.tick, S_IMMI + 5, k, 800, 900), Dice.below(100, state.seed, state.tick, S_IMMI + 6, k))
			wolf["hunger"] = 40
		_log(state, "Two lone wolves crossed into the valley.")
	# Bleibt das Tal länger ohne richtiges Rudel, kommt eines über die Berge
	if state.packs.any(func(p: Dictionary) -> bool: return _members(state, int(p["id"])).filter(func(w: Dictionary) -> bool: return int(w["age"]) >= ADULT_DAYS).size() >= 3):
		state.facts[QUIET] = day
	elif day - int(state.facts.get_or_add(QUIET, day)) >= QUIET_DAYS and state.packs.size() < MAX_PACKS and state.wolves.size() <= MAX_WOLVES - 4:
		state.facts[QUIET] = day
		var from := _ring_point(state, state.tick, S_IMMI + 7, 0, 700, 850)
		var comers := []
		for k in 4:
			comers.append(_add_wolf(state, k % 2, 30 + Dice.below(40, state.seed, state.tick, S_IMMI + 8, k), from, Dice.below(100, state.seed, state.tick, S_IMMI + 9, k)))
		var pack := _settle_pack(state, comers)
		_log(state, "A wolf pack led by %s came over the mountains and settled %s." % [wolf_name(int(pack["leader"])), _where(pack)])


## Nach dem Tod des Leitwolfs: neuer Bau weit weg von Hof und Weiler, weniger Druck, Dank im Dorf
static func pack_broken(state: WorldState, content: WorldContent, pack_id: int, leader: String, helpers: Array) -> void:
	var pack := _pack_of(state, pack_id)
	if not pack.is_empty():
		for attempt in 12:
			var at := _ring_point(state, state.tick, S_MOVE + 60 + attempt, pack_id, 600, 850)
			if not _near(at.x, at.y, FARM.x, FARM.y, 700) and Vector2(at.x / 10.0, at.y / 10.0).distance_to(Hamlet.CENTER) > 40.0:
				pack["dx"] = at.x
				pack["dz"] = at.y
				break
	state.pressure["farm"] = maxi(0, int(state.pressure.get("farm", 0)) - 30)
	var names := PackedStringArray()
	for who: String in helpers:
		names.append(SituationRules._player_label(state, who))
		for thanks: Array in [["bram", 8], ["mira", 4], ["hazel", 6]]:
			state.set_relation(thanks[0], who, "regard", state.relation(thanks[0], who, "regard") + int(thanks[1]))
	var text := "%s broke the wolf pack led by %s. %s" % [" and ".join(names), leader, "The rest fled into the hills." if not pack.is_empty() else "That pack is no more."]
	state.facts[BROKEN] = state.add_event("pack_broken", helpers[0], "", "", -1, {"text": text, "leader": leader, "helpers": helpers})


## Diese Wölfe gehören ab jetzt zusammen. Der älteste führt, der Bau liegt abseits der Häuser.
static func _settle_pack(state: WorldState, wolves: Array) -> Dictionary:
	var leader: Dictionary = wolves[0]
	for wolf: Dictionary in wolves:
		if int(wolf["age"]) > int(leader["age"]):
			leader = wolf
	var at := Vector2i(int(leader["x"]), int(leader["z"]))
	if Vector2(at.x / 10.0, at.y / 10.0).distance_to(Hamlet.CENTER) < 40.0:
		at.x = -at.x  # nicht vor Hazels Tür
	state.fauna_seq += 1
	var pack := {"id": state.fauna_seq, "leader": int(leader["id"]), "x": at.x, "z": at.y, "dx": at.x, "dz": at.y, "lit": -100}
	state.packs.append(pack)
	for i in wolves.size():
		wolves[i]["pack"] = int(pack["id"])
		wolves[i]["x"] = at.x + (i % 2) * 40 - 20
		wolves[i]["z"] = at.y + i * 25 - 30
	return pack


# ---------------- Hilfen ----------------

static func _add_wolf(state: WorldState, sex: int, age: int, at: Vector2i, temper: int) -> Dictionary:
	state.fauna_seq += 1
	var wolf := {"id": state.fauna_seq, "sex": sex, "age": age, "hunger": 30, "temper": temper, "pack": 0, "x": at.x, "z": at.y, "bonds": {}}
	state.wolves.append(wolf)
	return wolf


static func _add_herd(state: WorldState, count: int, at: Vector2i) -> void:
	state.fauna_seq += 1
	state.deer.append({"id": state.fauna_seq, "count": count, "x": at.x, "z": at.y})


static func _remove_wolf(state: WorldState, id: int) -> void:
	var gone := {}
	for wolf: Dictionary in state.wolves:
		if int(wolf["id"]) == id:
			gone = wolf
	if gone.is_empty():
		return
	state.wolves.erase(gone)
	var pack_id := int(gone["pack"])
	if pack_id == 0:
		return
	var pack := _pack_of(state, pack_id)
	var members := _members(state, pack_id)
	if members.size() < 2:
		for m: Dictionary in members:
			m["pack"] = 0
		state.packs.erase(pack)
		_log(state, "The pack of %s fell apart." % wolf_name(int(pack["leader"])))
	elif int(pack["leader"]) == id:
		var heir: Dictionary = members[0]
		for m: Dictionary in members:
			if int(m["age"]) > int(heir["age"]):
				heir = m
		pack["leader"] = int(heir["id"])
		_log(state, "The leader of the pack, %s, died. %s leads now." % [wolf_name(id), wolf_name(int(heir["id"]))])


static func _members(state: WorldState, pack_id: int) -> Array:
	return state.wolves.filter(func(w: Dictionary) -> bool: return int(w["pack"]) == pack_id)


static func _pack_of(state: WorldState, pack_id: int) -> Dictionary:
	if pack_id == 0:
		return {}
	for pack: Dictionary in state.packs:
		if int(pack["id"]) == pack_id:
			return pack
	return {}


static func _near(x1: int, z1: int, x2: int, z2: int, radius: int) -> bool:
	var dx := x1 - x2
	var dz := z1 - z2
	return dx * dx + dz * dz <= radius * radius


static func _tile_center(tx: int, tz: int) -> Vector2i:
	var half := Ecology.TILES * Ecology.TILE_DM / 2
	return Vector2i(tx * Ecology.TILE_DM - half + Ecology.TILE_DM / 2, tz * Ecology.TILE_DM - half + Ecology.TILE_DM / 2)


## Zufallspunkt zwischen min_dm und max_dm vom Dorfzentrum (Chebyshev-artig)
static func _ring_point(state: WorldState, tick: int, stream: int, id: int, min_dm: int, max_dm: int) -> Vector2i:
	for attempt in 8:
		var x := Dice.below(max_dm * 2, state.seed, tick, stream + 50, id * 10 + attempt) - max_dm
		var z := Dice.below(max_dm * 2, state.seed, tick, stream + 60, id * 10 + attempt) - max_dm
		if maxi(absi(x), absi(z)) >= min_dm:
			return Vector2i(x, z)
	return Vector2i(max_dm, max_dm)


static func _where(pack: Dictionary) -> String:
	var x := int(pack["x"])
	var z := int(pack["z"])
	if absi(z) >= absi(x):
		return "in the north of the valley" if z < 0 else "in the south of the valley"
	return "in the west of the valley" if x < 0 else "in the east of the valley"


static func _log(state: WorldState, text: String) -> void:
	state.nature_log.append({"tick": state.tick, "text": text})


## "live" = der Wolf läuft gerade im Kampfsystem (Spielernähe); dann bestimmt dieses seinen Ort, nicht der Tageslauf
static func _is_live(wolf: Dictionary) -> bool:
	return int(wolf.get("live", 0)) == 1


static func _pack_has_live(state: WorldState, pack_id: int) -> bool:
	for w: Dictionary in state.wolves:
		if int(w["pack"]) == pack_id and _is_live(w):
			return true
	return false


## Ein Spieler hat einen Wolf getötet: er verschwindet endgültig aus dem Bestand
static func killed(state: WorldState, id: int) -> void:
	for wolf: Dictionary in state.wolves:
		if int(wolf["id"]) == id:
			_log(state, "%s was killed by a traveller." % wolf_name(id))
			_remove_wolf(state, id)
			return


## Nur für Tests: Wolf ohne Rudel an einen Ort setzen
static func spawn_wolf_for_test(state: WorldState, sex: int, age: int, at: Vector2i) -> Dictionary:
	return _add_wolf(state, sex, age, at, 50)


static func fauna_seq_bump(state: WorldState) -> void:
	state.fauna_seq = maxi(state.fauna_seq, 1)


## Rudel mit Hunger und ohne Beute verlegen den Bau Richtung Hof; satte Rudel ziehen sich wieder zurück
static func _drift_den(state: WorldState, pack: Dictionary) -> void:
	var members := _members(state, int(pack["id"]))
	if members.is_empty():
		return
	var hunger := 0
	for m: Dictionary in members:
		hunger += int(m["hunger"])
	hunger /= members.size()
	var direction := 0
	if hunger >= HUNGRY and _prey_score(state, int(pack["dx"]), int(pack["dz"])) < 3:
		direction = 1
	elif hunger < 30:
		direction = -1
	if direction == 0:
		return
	var vx := float(FARM.x - int(pack["dx"]))
	var vz := float(FARM.y - int(pack["dz"]))
	var length := maxf(sqrt(vx * vx + vz * vz), 1.0)
	var nx := int(pack["dx"]) + int(vx / length * 300.0 * direction)
	var nz := int(pack["dz"]) + int(vz / length * 300.0 * direction)
	if absi(nx) <= EDGE_DM and absi(nz) <= EDGE_DM and Terrain3D.ring_distance(nx / 10.0, nz / 10.0) >= Ecology.VILLAGE_FREE + 5.0:
		pack["dx"] = nx
		pack["dz"] = nz


## Bedrohung für den Hof: Wölfe im Umkreis, hungrige zählen doppelt (Jungtiere nicht)
static func farm_threat(state: WorldState) -> int:
	var threat := 0
	for wolf: Dictionary in state.wolves:
		if int(wolf["age"]) >= ADULT_DAYS and _near(int(wolf["x"]), int(wolf["z"]), FARM.x, FARM.y, FARM_RADIUS_DM):
			threat += 2 if int(wolf["hunger"]) >= HUNGRY else 1
	return threat


## Natur-Fakten als Sätze für das Sprachmodell (nur Text, keine Zahlen). Jeder NPC hört nur, was er mitbekäme.
static func facts_text(state: WorldState, npc: String, who := "") -> String:
	var parts := PackedStringArray()
	var fresh := false
	if state.facts.has(BROKEN) and state.tick - int(state.events[int(state.facts[BROKEN])]["tick"]) < BROKEN_DAYS * 36:
		var deed: Dictionary = state.events[int(state.facts[BROKEN])]["data"]
		fresh = true
		if who in deed["helpers"]:
			parts.append("The player you are talking to fought the wolf pack and brought down its leader %s, who is dead. The farm is safer for it. You are grateful. When the player mentions the wolves, begin with the words thank you." % deed["leader"])
		else:
			parts.append(str(deed["text"]))
	if npc in ["bram", "mira"] and farm_threat(state) > 0:
		parts.append("Wolves have been seen near the farm lately.")
	if not state.packs.is_empty() and npc != "elda":
		var pack: Dictionary = state.packs[0]
		parts.append("Hunters say a wolf pack led by %s ranges %s." % [wolf_name(int(pack["leader"])), _where(pack)])
		if npc in ["bram", "hazel"] and not fresh:
			parts.append("If asked about it: nobody should face a pack alone. One keeps the wolves busy, the other goes for the leader and stops the howling.")
	var deer := 0
	for herd: Dictionary in state.deer:
		deer += int(herd["count"])
	if deer < 6 and npc == "bram":
		parts.append("There is little game in the woods this season.")
	return " ".join(parts)
