class_name WolfBridge
extends RefCounted
## Brücke zwischen Natur-Bestand (WorldState.wolves) und Kampfsystem (CombatSim), nur Host/Solo.
## Erwachsene Wölfe in Spielernähe (NEAR) werden zu echten Gegnern, mit Name, Leben und Aggression nach Hunger.
## Außer Reichweite (FAR) werden Ort und Leben zurückgeschrieben. Ein getöteter Wolf ist endgültig tot (kein Respawn).

const NEAR := 60.0
const FAR := 90.0
const CORPSE_SECONDS := 20.0
const ALONE := 1000000  # Rudelnummer für die Flucht eines Einzelnen: ALONE + Wolf-Kennung

var sim: CombatSim
var state: WorldState
var _slots: Dictionary = {}  # Wolf-Kennung -> Gegner-Kennung im CombatSim
var _blows: Dictionary = {}  # Wolf-Kennung -> wer ihn getroffen hat, solange er nicht im Kampfsystem ist


func _init(p_sim: CombatSim, p_state: WorldState) -> void:
	sim = p_sim
	state = p_state
	_begin()


## Zustand austauschen (neues Spiel, Schnappschuss): alle lebenden Gegner verschwinden
func rebind(p_state: WorldState) -> void:
	for slot: int in _slots.values():
		sim.enemies[slot]["gone"] = true
	_slots.clear()
	_blows.clear()
	sim.packs.clear()
	state = p_state
	_begin()


## Nach dem Laden läuft noch keiner im Kampfsystem. Eine begonnene Flucht geht weiter, ob jemand zusieht oder nicht.
func _begin() -> void:
	for wolf: Dictionary in state.wolves:
		wolf["live"] = 0
		if int(wolf.get("flee", 0)) > 0:
			sim._pack(_group(wolf))["flee"] = float(wolf["flee"])
	for pack: Dictionary in state.packs:
		if int(pack.get("flee", 0)) > 0:
			sim._pack(int(pack["id"]))["flee"] = float(pack["flee"])


## Etwa einmal pro Sekunde aufrufen
func update() -> void:
	_keep_flights()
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
				if enemy.has("struck_by"):
					_blows[id] = {"struck_by": enemy["struck_by"], "since": sim.clock - float(enemy.get("quiet", 0.0))}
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
			_keep_flights()  # vielleicht ist das Rudel damit zerfallen
			return


## Der Leitwolf ist gefallen: Die Flucht gehört ab jetzt zum Bestand
func on_pack_broken(_pack_id: int) -> void:
	_keep_flights()


func _flees(pack_id: int) -> float:
	return float(sim.packs.get(pack_id, {}).get("flee", 0.0))


## Unter dieser Nummer führt das Kampfsystem die Flucht des Wolfs
static func _group(wolf: Dictionary) -> int:
	return int(wolf["pack"]) if int(wolf["pack"]) > 0 else ALONE + int(wolf["id"])


## Restzeit der Flucht im Bestand merken, damit Laden sie nicht beendet. Die Uhr läuft im Kampfsystem.
func _keep_flights() -> void:
	for pack: Dictionary in state.packs:
		_keep(pack, _flees(int(pack["id"])))
	for wolf: Dictionary in state.wolves:
		if int(wolf["pack"]) > 0:
			wolf.erase("flee")
			continue
		if _slots.has(int(wolf["id"])):
			# Sein Rudel ist zerfallen, während es floh: Er läuft auf eigene Rechnung weiter
			var enemy: Dictionary = sim.enemies[_slots[int(wolf["id"])]]
			var left := _flees(int(enemy["pack"]))
			if left > 0.0 and int(enemy["pack"]) != _group(wolf):
				sim._pack(_group(wolf))["flee"] = left
				enemy["pack"] = _group(wolf)
		_keep(wolf, _flees(_group(wolf)))


static func _keep(entry: Dictionary, left: float) -> void:
	if left > 0.0:
		entry["flee"] = ceili(left)
	else:
		entry.erase("flee")


func live_count() -> int:
	return _slots.size()


func _materialize(wolf: Dictionary, pos: Vector3) -> void:
	# Zwischen den Häusern von Stonefold taucht keiner auf
	var off := Vector2(pos.x, pos.z) - Hamlet.CENTER
	if off.length() < 24.0:
		off = (off.normalized() if off.length() > 0.1 else Vector2.LEFT) * 24.0 + Hamlet.CENTER
		pos = Vector3(off.x, 0.0, off.y)
	var runs := _flees(_group(wolf)) > 0.0
	var kind_id := "wolf" if runs else _rank_of(wolf)
	var kind: Dictionary = sim.config["enemies"][kind_id]
	var hunger := int(wolf["hunger"])
	var aggro := float(kind["aggro"]) * (0.6 if hunger < 30 else (1.0 if hunger < 60 else 1.5))
	var enemy_id := sim.add_enemy(kind_id, pos, {"permanent": true, "pack": _group(wolf) if runs else int(wolf["pack"]), "wolf_id": int(wolf["id"]), "name": Fauna.wolf_name(int(wolf["id"])), "aggro": aggro})
	if wolf.has("hp"):
		sim.enemies[enemy_id]["hp"] = _hp_as(wolf, kind_id)
	if _blows.has(int(wolf["id"])):
		var quiet := sim.clock - float(_blows[int(wolf["id"])]["since"])
		if quiet < float(sim._pack_rules()["forget_seconds"]):
			sim.enemies[enemy_id]["struck_by"] = _blows[int(wolf["id"])]["struck_by"]
			sim.enemies[enemy_id]["quiet"] = quiet
		_blows.erase(int(wolf["id"]))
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
