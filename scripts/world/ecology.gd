class_name Ecology
extends RefCounted
## Lebendige Natur, Etappe 1: Bäume sind Einträge im Weltzustand (state.flora) und wachsen über die Zeit.
## Jeder Baum {id, sp, x, z (Dezimeter), age (Takte)}; die Stufe ergibt sich aus dem Alter. Reife Bäume streuen Samen.
## Nur der Host rechnet. Zufall nur über Dice (Seed der Partie), nur ganze Zahlen im Zustand.

const SPECIES := ["common", "pine", "twisted"]
const START_TREES := 260
const MAX_TREES := 520
const FOREST_RADIUS := 95.0  # Meter, Quadrat-Rundung wie Terrain3D.ring_distance
const VILLAGE_FREE := 25.0
const MIN_SPACING_DM := 25  # 2,5 m zwischen Stämmen
const SEED_CHANCE := 5  # Prozent pro Tag und reifem Baum
const DAYS_PER_STAGE := [0, 2, 5, 10, 40]  # Alter in Tagen, ab dem Stufe 0..4 gilt (Keimling, Spross, jung, reif, alt)
const STREAM_START := 101
const STREAM_SEED := 102
const STREAM_DEATH := 103
const STREAM_WIND := 105
const MIN_ALIVE := 120  # darunter weht der Wind jeden Tag einen Samen vom Talrand herein (Untergrenze)
const OLD_DAYS := 60  # ab hier kann ein Baum an Altersschwäche sterben
const VERY_OLD_DAYS := 100
const DEAD_STAND_DAYS := 10  # so lange steht ein toter Stamm
const CROWD_RADIUS_DM := 35
const TILE_DM := 80  # Kachel der Bodendecke: 8 m
const TILES := 24  # 24 x 24 Kacheln = 192 m
const FORAGE_STREAM := 104


static func stage_of(age: int, day_ticks: int) -> int:
	var stage := 0
	for i in DAYS_PER_STAGE.size():
		if age >= int(DAYS_PER_STAGE[i]) * day_ticks:
			stage = i
	return stage


## Fortschritt 0..1 innerhalb der Stufe (für sanftes Wachsen der Darstellung)
static func stage_fraction(age: int, day_ticks: int) -> float:
	var stage := stage_of(age, day_ticks)
	if stage >= DAYS_PER_STAGE.size() - 1:
		return 0.0
	var from := float(int(DAYS_PER_STAGE[stage]) * day_ticks)
	var to := float(int(DAYS_PER_STAGE[stage + 1]) * day_ticks)
	return clampf((float(age) - from) / (to - from), 0.0, 1.0)


## Wald beim ersten Start erzeugen (aus dem Seed der Partie). Ändert nichts, wenn schon Bäume da sind.
static func ensure(state: WorldState, day_ticks: int) -> void:
	ensure_forage(state)
	Fauna.ensure(state, day_ticks)
	if not state.flora.is_empty():
		_clear_hamlet(state)
		return
	var tries := 0
	while state.flora.size() < START_TREES and tries < 8000:
		tries += 1
		var x_dm := Dice.below(int(FOREST_RADIUS * 20.0), state.seed, 0, STREAM_START, tries * 2) - int(FOREST_RADIUS * 10.0)
		var z_dm := Dice.below(int(FOREST_RADIUS * 20.0), state.seed, 0, STREAM_START, tries * 2 + 1) - int(FOREST_RADIUS * 10.0)
		if not _can_grow(state, x_dm, z_dm):
			continue
		var d := Terrain3D.ring_distance(x_dm / 10.0, z_dm / 10.0)
		var density := 0.35 + 0.65 * smoothstep(25.0, 45.0, d)
		if Dice.below(100, state.seed, 0, STREAM_START + 1, tries) >= int(density * 100.0):
			continue
		var species := _pick_species(Dice.below(100, state.seed, 0, STREAM_START + 2, tries))
		var age := Dice.below(day_ticks * 45, state.seed, 0, STREAM_START + 3, tries)
		_add(state, species, x_dm, z_dm, age)
	_clear_hamlet(state)


## Weg und Weiler bleiben frei, auch in Tälern von früher
static func _clear_hamlet(state: WorldState) -> void:
	var before := state.flora.size()
	state.flora = state.flora.filter(func(tree: Dictionary) -> bool: return not Hamlet.settled(int(tree["x"]) / 10.0, int(tree["z"]) / 10.0))
	if state.flora.size() < before:
		state.flora_rev += 1


## Ein Takt: pro Tag wird jeder Baum einmal ausgewertet (verteilt nach Kennung): wachsen, sterben, Samen streuen.
## Tote Stämme stehen noch DEAD_STAND_DAYS Tage, dann verschwinden sie. Danach wächst die Bodendecke nach.
static func tick(state: WorldState, day_ticks: int, content: WorldContent = null) -> void:
	var slot := state.tick % day_ticks
	var seeds: Array = []
	var gone: Dictionary = {}
	for tree: Dictionary in state.flora:
		var id := int(tree["id"])
		if id % day_ticks != slot:
			continue
		if tree.has("dead"):
			if state.tick - int(tree["dead"]) >= DEAD_STAND_DAYS * day_ticks:
				gone[id] = true
			continue
		tree["age"] = int(tree["age"]) + day_ticks
		var stage := stage_of(int(tree["age"]), day_ticks)
		if _dies(state, tree, stage, day_ticks):
			tree["dead"] = state.tick
			continue
		if stage >= 3 and Dice.chance(SEED_CHANCE, state.seed, state.tick, STREAM_SEED, id):
			seeds.append(tree)
	if not gone.is_empty():
		if content != null:
			_wood_from(state, content, gone)
		state.flora = state.flora.filter(func(t: Dictionary) -> bool: return not gone.has(int(t["id"])))
	for parent: Dictionary in seeds:
		if state.flora.size() >= MAX_TREES:
			break
		var id := int(parent["id"])
		var distance := 30 + Dice.below(90, state.seed, state.tick, STREAM_SEED + 1, id)  # 3..12 m
		var angle := Dice.below(3600, state.seed, state.tick, STREAM_SEED + 2, id) / 3600.0 * TAU
		var x_dm := int(parent["x"]) + int(cos(angle) * distance)
		var z_dm := int(parent["z"]) + int(sin(angle) * distance)
		if not Hamlet.settled(x_dm / 10.0, z_dm / 10.0) and _can_grow(state, x_dm, z_dm):
			_add(state, int(parent["sp"]), x_dm, z_dm, 0)
	if slot == 0 and alive(state) < MIN_ALIVE:
		_wind_seed(state)
	if slot == 0:
		grow_forage(state)
	if slot == 1:
		Fauna.daily(state, day_ticks)
	state.flora_rev += 1


## Tod durch Alter oder Gedränge (junge Bäume unter mindestens drei größeren Nachbarn)
static func _dies(state: WorldState, tree: Dictionary, stage: int, day_ticks: int) -> bool:
	var days := int(tree["age"]) / day_ticks
	var percent := 0
	if days >= VERY_OLD_DAYS:
		percent = 6
	elif days >= OLD_DAYS:
		percent = 2
	if stage <= 2 and _bigger_neighbours(state, tree) >= 3:
		percent += 4
	return percent > 0 and Dice.chance(percent, state.seed, state.tick, STREAM_DEATH, int(tree["id"]))


static func _bigger_neighbours(state: WorldState, tree: Dictionary) -> int:
	var count := 0
	var limit := CROWD_RADIUS_DM * CROWD_RADIUS_DM
	for other: Dictionary in state.flora:
		if other.has("dead") or int(other["age"]) <= int(tree["age"]):
			continue
		var dx := int(other["x"]) - int(tree["x"])
		var dz := int(other["z"]) - int(tree["z"])
		if dx * dx + dz * dz < limit:
			count += 1
	return count


## Spieler (oder Ereignis) fällt einen Baum. Gibt Stufe+1 zurück (0 = es gab ihn nicht); später: Holz für den Vorrat.
static func fell(state: WorldState, id: int, day_ticks: int) -> int:
	for i in state.flora.size():
		if int(state.flora[i]["id"]) == id:
			var stage := stage_of(int(state.flora[i]["age"]), day_ticks)
			state.flora.remove_at(i)
			state.flora_rev += 1
			return stage + 1
	return 0


## Anzahl lebender Bäume
static func alive(state: WorldState) -> int:
	var n := 0
	for tree: Dictionary in state.flora:
		if not tree.has("dead"):
			n += 1
	return n


## Bodendecke: 24x24 Kacheln, je 0..100. Sie wächst täglich logistisch bis zu einer Obergrenze nach, die Bäume (Schatten) senken.
static func ensure_forage(state: WorldState) -> void:
	if state.forage.size() == TILES * TILES:
		return
	state.forage = []
	for i in TILES * TILES:
		state.forage.append(40 + Dice.below(40, state.seed, 0, FORAGE_STREAM, i))


static func tile_index(x_dm: int, z_dm: int) -> int:
	var tx := clampi((x_dm + TILES * TILE_DM / 2) / TILE_DM, 0, TILES - 1)
	var tz := clampi((z_dm + TILES * TILE_DM / 2) / TILE_DM, 0, TILES - 1)
	return tz * TILES + tx


static func grow_forage(state: WorldState) -> void:
	ensure_forage(state)
	var shade := PackedInt32Array()
	shade.resize(TILES * TILES)
	for tree: Dictionary in state.flora:
		if not tree.has("dead"):
			shade[tile_index(int(tree["x"]), int(tree["z"]))] += 1
	for i in TILES * TILES:
		var cap := clampi(100 - shade[i] * 12, 25, 100)
		var current := int(state.forage[i])
		var delta := (cap - current) / 4  # logistisch: schnell bei wenig, langsam nahe der Grenze
		if cap > current:
			delta = maxi(delta, 1)
		state.forage[i] = clampi(current + delta, 0, 100)

static func _pick_species(percent: int) -> int:
	return 1 if percent < 45 else (0 if percent < 85 else 2)


static func _add(state: WorldState, species: int, x_dm: int, z_dm: int, age: int) -> void:
	state.flora_seq += 1
	state.flora.append({"id": state.flora_seq, "sp": species, "x": x_dm, "z": z_dm, "age": age})
	state.flora_rev += 1


## Platz frei? Nicht im Dorf, nicht zu steil, nicht zu nah an einem anderen Baum, innerhalb des Waldrings.
static func _can_grow(state: WorldState, x_dm: int, z_dm: int) -> bool:
	var x := x_dm / 10.0
	var z := z_dm / 10.0
	var d := Terrain3D.ring_distance(x, z)
	if d < VILLAGE_FREE or d > FOREST_RADIUS or Terrain3D.slope(x, z, state) > 0.9:
		return false
	var limit := MIN_SPACING_DM * MIN_SPACING_DM
	for tree: Dictionary in state.flora:
		var dx := int(tree["x"]) - x_dm
		var dz := int(tree["z"]) - z_dm
		if dx * dx + dz * dz < limit:
			return false
	return true


## Untergrenze: Samen vom Talrand, ein Versuch mit mehreren Würfen
static func _wind_seed(state: WorldState) -> void:
	for attempt in 12:
		var x_dm := Dice.below(int(FOREST_RADIUS * 20.0), state.seed, state.tick, STREAM_WIND, attempt * 3) - int(FOREST_RADIUS * 10.0)
		var z_dm := Dice.below(int(FOREST_RADIUS * 20.0), state.seed, state.tick, STREAM_WIND, attempt * 3 + 1) - int(FOREST_RADIUS * 10.0)
		if not Hamlet.settled(x_dm / 10.0, z_dm / 10.0) and _can_grow(state, x_dm, z_dm):
			_add(state, _pick_species(Dice.below(100, state.seed, state.tick, STREAM_WIND, attempt * 3 + 2)), x_dm, z_dm, 0)
			return


## Tote Stämme in Dorfnähe (45 m) werden zu Brennholz für Bram (Vorrat, bis zur Obergrenze)
static func _wood_from(state: WorldState, content: WorldContent, gone: Dictionary) -> void:
	for tree: Dictionary in state.flora:
		if gone.has(int(tree["id"])) and Terrain3D.ring_distance(int(tree["x"]) / 10.0, int(tree["z"]) / 10.0) <= 45.0:
			Economy.put(state, content, "bram", "wood", 1)
