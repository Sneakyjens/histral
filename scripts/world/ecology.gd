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
const SEED_CHANCE := 1  # Prozent pro Tag und reifem Baum (Sterben kommt in Etappe 2, bis dahin deckelt MAX_TREES)
const DAYS_PER_STAGE := [0, 2, 5, 10, 40]  # Alter in Tagen, ab dem Stufe 0..4 gilt (Keimling, Spross, jung, reif, alt)
const STREAM_START := 101
const STREAM_SEED := 102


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
	if not state.flora.is_empty():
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


## Ein Takt: pro Tag wird jeder Baum einmal ausgewertet (verteilt nach Kennung), wächst und streut ggf. Samen.
static func tick(state: WorldState, day_ticks: int) -> void:
	var slot := state.tick % day_ticks
	var seeds: Array = []
	for tree: Dictionary in state.flora:
		if int(tree["id"]) % day_ticks != slot:
			continue
		tree["age"] = int(tree["age"]) + day_ticks
		if stage_of(int(tree["age"]), day_ticks) >= 3 and Dice.chance(SEED_CHANCE, state.seed, state.tick, STREAM_SEED, int(tree["id"])):
			seeds.append(tree)
	for parent: Dictionary in seeds:
		if state.flora.size() >= MAX_TREES:
			break
		var id := int(parent["id"])
		var distance := 30 + Dice.below(90, state.seed, state.tick, STREAM_SEED + 1, id)  # 3..12 m
		var angle := Dice.below(3600, state.seed, state.tick, STREAM_SEED + 2, id) / 3600.0 * TAU
		var x_dm := int(parent["x"]) + int(cos(angle) * distance)
		var z_dm := int(parent["z"]) + int(sin(angle) * distance)
		if _can_grow(state, x_dm, z_dm):
			_add(state, int(parent["sp"]), x_dm, z_dm, 0)
	state.flora_rev += 1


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
	if d < VILLAGE_FREE or d > FOREST_RADIUS or Terrain3D.slope(x, z) > 0.9:
		return false
	var limit := MIN_SPACING_DM * MIN_SPACING_DM
	for tree: Dictionary in state.flora:
		var dx := int(tree["x"]) - x_dm
		var dz := int(tree["z"]) - z_dm
		if dx * dx + dz * dz < limit:
			return false
	return true
