class_name WolfBridge
extends RefCounted
## Brücke zwischen Natur-Bestand (WorldState.wolves) und Kampfsystem (CombatSim), nur Host/Solo.
## Erwachsene Wölfe in Spielernähe (NEAR) werden zu echten Gegnern, mit Name, Leben und Aggression nach Hunger.
## Außer Reichweite (FAR) werden Ort und Leben zurückgeschrieben. Ein getöteter Wolf ist endgültig tot (kein Respawn).

const NEAR := 60.0
const FAR := 90.0
const CORPSE_SECONDS := 20.0

var sim: CombatSim
var state: WorldState
var _slots: Dictionary = {}  # Wolf-Kennung -> Gegner-Kennung im CombatSim


func _init(p_sim: CombatSim, p_state: WorldState) -> void:
	sim = p_sim
	state = p_state
	for wolf: Dictionary in state.wolves:
		wolf["live"] = 0  # nach dem Laden läuft noch keiner im Kampfsystem


## Zustand austauschen (neues Spiel, Schnappschuss): alle lebenden Gegner verschwinden
func rebind(p_state: WorldState) -> void:
	for slot: int in _slots.values():
		sim.enemies[slot]["gone"] = true
	_slots.clear()
	sim.packs.clear()
	state = p_state
	for wolf: Dictionary in state.wolves:
		wolf["live"] = 0


## Etwa einmal pro Sekunde aufrufen
func update() -> void:
	for pack: Dictionary in state.packs:
		if sim.packs.has(int(pack["id"])):
			_keep_flight(pack)
	var points: Array[Vector3] = []
	for id: String in sim.players:
		points.append(sim.players[id]["pos"])
	var present := {}
	for wolf: Dictionary in state.wolves:
		present[int(wolf["id"])] = true
	# Plätze ohne Wolf im Bestand (gestorben oder ersetzt): Leiche liegen lassen, dann weg
	for id: int in _slots.keys():
		var gone_enemy: Dictionary = sim.enemies[_slots[id]]
		if not present.has(id) and (float(gone_enemy["dead_for"]) < 0.0 or float(gone_enemy["dead_for"]) >= CORPSE_SECONDS):
			gone_enemy["gone"] = true
			_slots.erase(id)
	for wolf: Dictionary in state.wolves:
		var id := int(wolf["id"])
		if int(wolf["age"]) < Fauna.ADULT_DAYS:
			continue
		var pos := Vector3(int(wolf["x"]) / 10.0, 0.0, int(wolf["z"]) / 10.0)
		if _slots.has(id):
			var enemy: Dictionary = sim.enemies[_slots[id]]
			if _nearest(points, Vector3(enemy["pos"].x, 0.0, enemy["pos"].z)) > FAR and float(enemy["windup"]) <= 0.0:
				_write_back(wolf, enemy)
				enemy["gone"] = true
				wolf["live"] = 0
				_slots.erase(id)
			else:
				_write_back(wolf, enemy)
				if _flees(int(enemy["pack"])) <= 0.0:  # auch der Letzte eines zerfallenen Rudels läuft erst davon
					enemy["pack"] = int(wolf["pack"])  # Rudel ändern sich auch, während man zusieht
				_take_rank(wolf, enemy)
		elif _nearest(points, pos) <= NEAR:
			_materialize(wolf, pos)


## Das Kampfsystem meldet einen Tod: im Bestand entfernen
func on_enemy_died(enemy_id: int) -> void:
	for id: int in _slots:
		if _slots[id] == enemy_id:
			Fauna.killed(state, id)
			return


## Der Leitwolf ist gefallen: Die Flucht gehört ab jetzt zum Bestand
func on_pack_broken(pack_id: int) -> void:
	var pack := Fauna._pack_of(state, pack_id)
	if not pack.is_empty():
		_keep_flight(pack)


func _flees(pack_id: int) -> float:
	return float(sim.packs.get(pack_id, {}).get("flee", 0.0))


## Restzeit der Flucht merken, damit Laden oder Weggehen sie nicht beendet
func _keep_flight(pack: Dictionary) -> void:
	var left := ceili(_flees(int(pack["id"])))
	if left > 0:
		pack["flee"] = left
	else:
		pack.erase("flee")


func live_count() -> int:
	return _slots.size()


func _materialize(wolf: Dictionary, pos: Vector3) -> void:
	# Zwischen den Häusern von Stonefold taucht keiner auf
	var off := Vector2(pos.x, pos.z) - Hamlet.CENTER
	if off.length() < 24.0:
		off = (off.normalized() if off.length() > 0.1 else Vector2.LEFT) * 24.0 + Hamlet.CENTER
		pos = Vector3(off.x, 0.0, off.y)
	var home := Fauna._pack_of(state, int(wolf["pack"]))
	if int(home.get("flee", 0)) > 0 and _flees(int(wolf["pack"])) <= 0.0:
		sim._pack(int(wolf["pack"]))["flee"] = float(home["flee"])
	var kind_id := _rank_of(wolf) if _flees(int(wolf["pack"])) <= 0.0 else "wolf"
	var kind: Dictionary = sim.config["enemies"][kind_id]
	var hunger := int(wolf["hunger"])
	var aggro := float(kind["aggro"]) * (0.6 if hunger < 30 else (1.0 if hunger < 60 else 1.5))
	var enemy_id := sim.add_enemy(kind_id, pos, {"permanent": true, "pack": int(wolf["pack"]), "wolf_id": int(wolf["id"]), "name": Fauna.wolf_name(int(wolf["id"])), "aggro": aggro})
	if wolf.has("hp"):
		sim.enemies[enemy_id]["hp"] = _hp_as(wolf, kind_id)
	wolf["live"] = 1
	_slots[int(wolf["id"])] = enemy_id


func _write_back(wolf: Dictionary, enemy: Dictionary) -> void:
	if float(enemy["dead_for"]) >= 0.0:
		return
	wolf["x"] = int(roundf(enemy["pos"].x * 10.0))
	wolf["z"] = int(roundf(enemy["pos"].z * 10.0))
	wolf["hp"] = int(enemy["hp"])
	wolf["hp_max"] = int(sim.config["enemies"][enemy["kind"]]["max_hp"])


func _rank_of(wolf: Dictionary) -> String:
	var pack := Fauna._pack_of(state, int(wolf["pack"]))
	return "leader" if not pack.is_empty() and int(pack["leader"]) == int(wolf["id"]) else "wolf"


## Leben beim Wechsel des Rangs anteilig umrechnen (30 von 30 wird 100 von 100)
func _hp_as(wolf: Dictionary, kind_id: String) -> int:
	var most := int(sim.config["enemies"][kind_id]["max_hp"])
	return clampi(roundi(float(wolf["hp"]) / maxi(1, int(wolf.get("hp_max", 30))) * most), 1, most)


## Ein Nachfolger übernimmt erst, wenn die Flucht vorbei ist
func _take_rank(wolf: Dictionary, enemy: Dictionary) -> void:
	var kind_id := _rank_of(wolf)
	if enemy["kind"] == kind_id or float(enemy["dead_for"]) >= 0.0 or _flees(int(wolf["pack"])) > 0.0:
		return
	enemy["hp"] = _hp_as(wolf, kind_id)
	enemy["kind"] = kind_id
	_write_back(wolf, enemy)


static func _nearest(points: Array[Vector3], pos: Vector3) -> float:
	var best := INF
	for p in points:
		best = minf(best, Vector2(p.x - pos.x, p.z - pos.z).length())
	return best
