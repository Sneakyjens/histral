class_name CombatSim
extends RefCounted
## Kampf-Simulation (nur Host/Solo): Gegner, Leben, Schaden, Beute. Reine Daten und Regeln,
## ohne Szene und ohne Zufall, damit sie headless testbar und serverfähig ist.
## Clients melden nur "ich greife an"; Treffer, Schaden und Tod entscheidet allein diese Klasse.

signal enemy_died(enemy_id: int, killer: String, loot_coins: int)
signal player_died(player_id: String)
signal player_hit(player_id: String, damage: int)
signal player_swung(player_id: String, hit_enemy: int)  # hit_enemy = -1 bei Fehlschlag
signal enemy_hit(enemy_id: int, damage: int, by: String)
signal enemy_windup(enemy_id: int)
signal player_rolled(player_id: String)
signal leader_howls(enemy_id: int)  # Beginn, noch zu unterbrechen
signal leader_howled(enemy_id: int)
signal pack_broken(pack: int, leader_id: int, helpers: Array)
signal player_downed(player_id: String)  # am Boden, ein Mitspieler kann aufhelfen
signal help_broken(helper: String, patient: String)  # Treffer oder zu weit weg
signal player_revived(helper: String, patient: String)

var config: Dictionary
var enemies: Array[Dictionary] = []  # {id, kind, pos, home, hp, cooldown, dead_for}
var packs: Dictionary = {}  # Rudel -> {alarm, flee, rage, howl_wait, leader, helpers, quiet}
var clock := 0.0  # Sekunden seit Beginn
var players: Dictionary = {}  # player_id -> {pos, facing, hp, cooldown, invulnerable}


func _init(p_config: Dictionary) -> void:
	config = p_config
	for spawn: Dictionary in config["spawns"]:
		var pos := _v(spawn["pos"])
		var kind: Dictionary = config["enemies"][spawn["kind"]]
		enemies.append({"id": enemies.size(), "kind": spawn["kind"], "pos": pos, "home": pos, "hp": int(kind["max_hp"]), "cooldown": 0.0, "dead_for": -1.0, "windup": -1.0, "stagger": 0.0, "target": "", "gone": false})


## Gegner zur Laufzeit einfügen (aus dem Weltzustand). Gibt die Gegner-Kennung (Index) zurück; "gone"-Plätze werden wiederverwendet.
func add_enemy(kind: String, pos: Vector3, extra: Dictionary) -> int:
	var max_hp := int(config["enemies"][kind]["max_hp"])
	var entry := {"kind": kind, "pos": pos, "home": pos, "hp": max_hp, "cooldown": 0.0, "dead_for": -1.0, "windup": -1.0, "stagger": 0.0, "target": "", "gone": false}
	entry.merge(extra, true)
	for slot in enemies:
		if slot["gone"]:
			entry["id"] = slot["id"]
			enemies[slot["id"]] = entry
			return entry["id"]
	entry["id"] = enemies.size()
	enemies.append(entry)
	return entry["id"]


func set_player(player_id: String, pos: Vector3, facing_yaw: float) -> void:
	if is_down(player_id):
		return  # wer liegt, bleibt liegen, egal was gemeldet wird
	if not players.has(player_id):
		players[player_id] = {"pos": pos, "facing": facing_yaw, "hp": int(config["player"]["max_hp"]), "max_hp": int(config["player"]["max_hp"]), "damage_bonus": 0, "cooldown": 0.0, "invulnerable": 0.0, "roll_cooldown": 0.0}
	players[player_id]["pos"] = pos
	players[player_id]["facing"] = facing_yaw


func remove_player(player_id: String) -> void:
	players.erase(player_id)


func hp_of(player_id: String) -> int:
	return int(players.get(player_id, {}).get("hp", 0))


## Spieler schlägt zu. Gibt die getroffene Gegner-ID zurück oder -1.
func player_attack(player_id: String) -> int:
	var me: Dictionary = players.get(player_id, {})
	if me.is_empty() or is_down(player_id) or float(me["cooldown"]) > 0.0:
		return -1
	me.erase("helps")  # beide Hände am Schwert
	var rules: Dictionary = config["player"]
	me["cooldown"] = float(rules["cooldown"])
	var forward := Vector3(-sin(me["facing"]), 0.0, -cos(me["facing"]))  # wie die Figur: Blick entlang -z bei Drehung 0
	var best := -1
	var best_distance := INF
	for enemy in enemies:
		if enemy["gone"] or float(enemy["dead_for"]) >= 0.0:
			continue
		var offset: Vector3 = (enemy["pos"] as Vector3) - (me["pos"] as Vector3)
		offset.y = 0.0
		var distance: float = offset.length()
		if distance > float(rules["range"]) or distance < 0.001:
			continue
		if forward.dot(offset / distance) < float(rules["arc_cos"]):
			continue
		if distance < best_distance:
			best = enemy["id"]
			best_distance = distance
	player_swung.emit(player_id, best)
	if best < 0:
		return -1
	var target := enemies[best]
	var damage := int(rules["damage"]) + int(me["damage_bonus"])
	target["hp"] = int(target["hp"]) - damage
	target.get_or_add("struck_by", {})[player_id] = true
	target["quiet"] = 0.0
	me["struck"] = float(_pack_rules().get("hold_seconds", 0.0))  # wer zuschlägt, zieht das getroffene Rudel auf sich
	me["struck_pack"] = int(target.get("pack", 0))
	if int(target.get("pack", 0)) > 0:
		var pack := _pack(int(target["pack"]))
		pack["alarm"] = float(_pack_rules()["alarm_seconds"])
		pack["helpers"][player_id] = true
	enemy_hit.emit(best, damage, player_id)
	# Rückstoß und kurze Benommenheit; ein Angriff in Vorbereitung wird unterbrochen
	var push: Vector3 = (target["pos"] as Vector3) - (me["pos"] as Vector3)
	push.y = 0.0
	if push.length() > 0.001:
		target["pos"] += push.normalized() * float(rules["knockback"])
	target["stagger"] = float(rules["stagger"]) * float(config["enemies"][target["kind"]].get("stagger_factor", 1.0))
	if packs.has(int(target.get("pack", 0))):
		target["stagger"] *= float(_pack_rules()["grit"])  # im Rudel sind sie mutiger
	target["windup"] = -1.0
	target["howl"] = -1.0
	if int(target["hp"]) <= 0:
		target["hp"] = 0
		target["dead_for"] = 0.0
		var loot := int(config["enemies"][target["kind"]]["loot_coins"])
		enemy_died.emit(best, player_id, loot)
		if target["kind"] == "leader":
			_break_pack(target)
	return best


func step(delta: float) -> void:
	clock += delta
	for id: String in players:
		var me: Dictionary = players[id]
		me["cooldown"] = maxf(0.0, float(me["cooldown"]) - delta)
		me["invulnerable"] = maxf(0.0, float(me["invulnerable"]) - delta)
		me["roll_cooldown"] = maxf(0.0, float(me["roll_cooldown"]) - delta)
		me["struck"] = maxf(0.0, float(me.get("struck", 0.0)) - delta)
		_regenerate(me, delta)
	_step_fallen(delta)
	_step_packs(delta)
	for enemy in enemies:
		_step_enemy(enemy, delta)


func _step_enemy(enemy: Dictionary, delta: float) -> void:
	var kind: Dictionary = config["enemies"][enemy["kind"]]
	if enemy["gone"]:
		return
	_forget_blows(enemy, delta)
	if float(enemy["dead_for"]) >= 0.0:
		enemy["dead_for"] = float(enemy["dead_for"]) + delta
		if not enemy.get("permanent", false) and float(enemy["dead_for"]) >= float(kind["respawn_seconds"]):
			enemy["hp"] = int(kind["max_hp"])
			enemy.erase("struck_by")
			enemy["pos"] = enemy["home"]
			enemy["dead_for"] = -1.0
		return
	enemy["cooldown"] = maxf(0.0, float(enemy["cooldown"]) - delta)
	if float(enemy["stagger"]) > 0.0:
		enemy["stagger"] = float(enemy["stagger"]) - delta
		return
	if float(enemy["windup"]) > 0.0:
		enemy["windup"] = float(enemy["windup"]) - delta
		if float(enemy["windup"]) <= 0.0:
			_resolve_bite(enemy, kind)
		return
	if packs.has(int(enemy.get("pack", 0))) and _step_in_pack(enemy, kind, packs[int(enemy["pack"])], delta):
		return
	var target_id := _nearest_target(enemy, float(enemy.get("aggro", kind["aggro"])))
	var goal: Vector3 = enemy["home"]
	if not target_id.is_empty():
		goal = players[target_id]["pos"]
	var to_goal: Vector3 = goal - enemy["pos"]
	to_goal.y = 0.0
	var distance: float = to_goal.length()
	if target_id.is_empty():
		if distance > 0.3:
			enemy["pos"] = push_out(enemy["pos"] + to_goal / distance * minf(float(kind["speed"]) * delta, distance), 0.45)
		return
	if distance > float(kind["range"]) * 0.9:
		enemy["pos"] = push_out(enemy["pos"] + to_goal / distance * minf(float(kind["speed"]) * delta, distance), 0.45)
	elif float(enemy["cooldown"]) <= 0.0 and _may_bite(target_id):
		enemy["windup"] = float(kind["windup"])
		enemy["target"] = target_id
		enemy_windup.emit(enemy["id"])


## Nach einer Weile Ruhe ist der Kampf vorbei. Alte Treffer zählen dann nicht mehr als Hilfe.
func _forget_blows(enemy: Dictionary, delta: float) -> void:
	if not enemy.has("struck_by") or float(enemy["dead_for"]) >= 0.0:
		return
	var fighting := float(packs.get(int(enemy.get("pack", 0)), {}).get("alarm", 0.0)) > 0.0
	enemy["quiet"] = 0.0 if fighting else float(enemy.get("quiet", 0.0)) + delta
	if float(enemy["quiet"]) >= float(_pack_rules().get("forget_seconds", 30.0)):
		enemy.erase("struck_by")


# --- Rudel: gemeinsam angreifen, kreisen, dem Leitwolf folgen ---

func _pack_rules() -> Dictionary:
	return config.get("pack", {})


func _alive(enemy: Dictionary) -> bool:
	return not enemy["gone"] and float(enemy["dead_for"]) < 0.0


## Höchstens drei holen gleichzeitig gegen denselben Spieler aus, egal aus welchem Rudel
func _may_bite(player_id: String) -> bool:
	var jaws := 0
	for enemy in enemies:
		if _alive(enemy) and float(enemy["windup"]) > 0.0 and enemy["target"] == player_id:
			jaws += 1
	return jaws < int(_pack_rules().get("biters", 3))


## Einmal je Schritt: Wer gehört zusammen, ist jemand entdeckt, wer darf beißen?
func _step_packs(delta: float) -> void:
	var members := {}
	for enemy in enemies:
		var id := int(enemy.get("pack", 0))
		if id > 0 and _alive(enemy):
			members.get_or_add(id, []).append(enemy)
	var rules := _pack_rules()
	for id: int in members:
		_pack(id)
	for id: int in packs.keys():
		var pack: Dictionary = packs[id]
		for key in ["alarm", "flee", "rage"]:
			pack[key] = maxf(0.0, float(pack[key]) - delta)
		pack["quiet"] = 0.0 if float(pack["alarm"]) > 0.0 else float(pack["quiet"]) + delta
		if float(pack["quiet"]) >= float(rules["forget_seconds"]):
			pack["helpers"].clear()
			if not members.has(id) and float(pack["flee"]) <= 0.0:
				packs.erase(id)
		pack["leader"] = -1
		if not members.has(id):
			continue  # gerade ist niemand in der Nähe, die Fristen laufen trotzdem ab
		var hunters := {}  # Spieler -> [[Rang, Wolf], ...]
		for enemy: Dictionary in members[id]:
			if enemy["kind"] == "leader":
				pack["leader"] = enemy["id"]
			if not _nearest_target(enemy, float(enemy.get("aggro", config["enemies"][enemy["kind"]]["aggro"]))).is_empty():
				pack["alarm"] = float(rules["alarm_seconds"])
			enemy["prey"] = _nearest_target(enemy, float(rules["call"]), float(rules["leash"])) if float(pack["alarm"]) > 0.0 else ""
			enemy["bites"] = false
			if not str(enemy["prey"]).is_empty() and enemy["kind"] != "leader":
				# Wer gerade gebissen hat, tritt zurück und lässt den nächsten vor
				var hurt := int(enemy["hp"]) < float(rules["wounded_below"]) * int(config["enemies"][enemy["kind"]]["max_hp"])
				enemy["hurt"] = hurt
				var rank := (6.0 if hurt else 0.0) + _ground_distance(players[enemy["prey"]]["pos"], enemy["pos"]) + (3.0 if float(enemy["cooldown"]) > 0.0 else 0.0)
				hunters.get_or_add(enemy["prey"], []).append([rank, enemy["id"]])
		if float(pack["alarm"]) > 0.0:
			pack["howl_wait"] = maxf(0.0, float(pack["howl_wait"]) - delta)
		for who: String in hunters:
			var line: Array = hunters[who]
			line.sort()
			# Wer dem Leitwolf zu nahe kommt, hat alle um sich. Zugleich zubeißen dürfen trotzdem höchstens drei (_may_bite).
			var bold: bool = int(pack["leader"]) >= 0 and _ground_distance(players[who]["pos"], enemies[pack["leader"]]["pos"]) < float(rules["leader_fights"])
			for i in (line.size() if bold else mini(int(rules["biters"]), line.size())):
				var biter := enemies[line[i][1]]
				biter["bites"] = true
				# Der erste kommt, wie er steht, die anderen von hinten und von der Seite
				var lead: Vector3 = enemies[line[0][1]]["pos"] - players[who]["pos"]
				biter["side"] = Vector2(lead.x, lead.z).angle() + TAU * i / maxi(2, mini(line.size(), int(rules["biters"])))


## Verhalten im Rudel. false = nichts los, dann gilt das Verhalten eines einzelnen Wolfs (heimgehen).
func _step_in_pack(enemy: Dictionary, kind: Dictionary, pack: Dictionary, delta: float) -> bool:
	var rules := _pack_rules()
	if float(pack["flee"]) > 0.0:
		_flee(enemy, delta)
		return true
	var prey := str(enemy.get("prey", ""))
	if prey.is_empty() or not players.has(prey) or is_down(prey):
		enemy["howl"] = -1.0
		return false
	var at: Vector3 = players[prey]["pos"]
	var away := Vector2(enemy["pos"].x - at.x, enemy["pos"].z - at.z)
	var distance := away.length()
	var leads: bool = enemy["kind"] == "leader"
	if leads:
		if float(enemy.get("howl", -1.0)) > 0.0:
			enemy["howl"] = float(enemy["howl"]) - delta
			if float(enemy["howl"]) <= 0.0:
				_howl(enemy, pack)
			return true
		var alone := not enemies.any(func(e: Dictionary) -> bool: return e["id"] != enemy["id"] and int(e.get("pack", 0)) == int(enemy["pack"]) and _alive(e))
		if not alone and float(pack["howl_wait"]) <= 0.0:
			pack["howl_wait"] = float(rules["howl_every"])
			enemy["howl"] = float(rules["howl_seconds"])
			leader_howls.emit(enemy["id"])
			return true
		enemy["bites"] = alone or distance < float(rules["leader_fights"])
	var speed := float(kind["speed"]) * (float(rules["rage_speed"]) if float(pack["rage"]) > 0.0 else 1.0)
	if enemy["bites"]:
		if distance > float(kind["range"]) * 0.9:
			_walk(enemy, _flank(at, away, enemy, float(kind["range"]) * 0.8), speed, delta)
		elif float(enemy["cooldown"]) > 0.0 or not _may_bite(prey):
			_walk(enemy, _flank(at, away, enemy, float(kind["range"]) * 0.8), speed * 0.6, delta)
		else:
			enemy["windup"] = float(kind["windup"])
			enemy["target"] = prey
			enemy_windup.emit(enemy["id"])
		return true
	# Umkreisen: gerade Kennungen links herum, ungerade rechts herum
	var ring := float(rules["leader_keeps"]) if leads else float(rules["ring"])
	var side := 1.0 if int(enemy["id"]) % 2 == 0 else -1.0
	var angle := away.angle() + side * float(rules["spin"]) * (0.35 if leads else 1.0)
	if enemy.get("hurt", false):
		ring *= 1.7  # Verwundete halten Abstand und warten auf das Heulen
		speed = float(rules["flee_speed"])
	var spot := Vector2(at.x, at.z) + Vector2.from_angle(angle) * ring
	_walk(enemy, Vector3(spot.x, 0.0, spot.y), speed * 0.85, delta)
	return true


## Nächster Schritt im Bogen um den Spieler zur eigenen Seite, nicht durch ihn hindurch
func _flank(at: Vector3, away: Vector2, enemy: Dictionary, radius: float) -> Vector3:
	var turn := angle_difference(away.angle(), float(enemy.get("side", away.angle())))
	var spot := Vector2.from_angle(away.angle() + clampf(turn, -0.8, 0.8)) * maxf(radius, away.length() * 0.7)
	return Vector3(at.x + spot.x, 0.0, at.z + spot.y)


func _walk(enemy: Dictionary, goal: Vector3, speed: float, delta: float) -> void:
	var way: Vector3 = goal - enemy["pos"]
	way.y = 0.0
	var step_ := way.normalized() * minf(speed * delta, way.length()) if way.length() > 0.05 else Vector3.ZERO
	for other in enemies:  # nicht übereinander stehen
		if other["id"] != enemy["id"] and int(other.get("pack", 0)) == int(enemy["pack"]) and _alive(other):
			var gap := Vector3(enemy["pos"].x - other["pos"].x, 0.0, enemy["pos"].z - other["pos"].z)
			if gap.length() < 1.2:
				step_ += (gap.normalized() if gap.length() > 0.01 else Vector3(1, 0, 0)) * (1.2 - gap.length()) * minf(1.0, 4.0 * delta)
	enemy["pos"] = push_out(enemy["pos"] + step_, 0.45)


## Das Heulen ist durch: Das Rudel fasst Mut und erholt sich etwas
func _howl(leader: Dictionary, pack: Dictionary) -> void:
	leader["howl"] = -1.0
	pack["rage"] = float(_pack_rules()["rage_seconds"])
	pack["alarm"] = float(_pack_rules()["alarm_seconds"])
	for enemy in enemies:
		if int(enemy.get("pack", 0)) == int(leader["pack"]) and _alive(enemy):
			enemy["hp"] = mini(int(config["enemies"][enemy["kind"]]["max_hp"]), int(enemy["hp"]) + int(_pack_rules()["howl_heal"]))
	leader_howled.emit(leader["id"])


func _pack(id: int) -> Dictionary:
	return packs.get_or_add(id, {"alarm": 0.0, "flee": 0.0, "rage": 0.0, "howl_wait": 3.0, "leader": -1, "helpers": {}, "quiet": 0.0})


## Ohne Leitwolf läuft das Rudel davon. Geholfen hat, wer in diesem Kampf einen von ihnen getroffen hat.
func _break_pack(leader: Dictionary) -> void:
	var id := int(leader.get("pack", 0))
	if id == 0:
		return
	var pack := _pack(id)
	for enemy in enemies:
		if int(enemy.get("pack", 0)) == id and not enemy["gone"]:
			enemy["windup"] = -1.0
			if _alive(enemy):
				enemy.erase("struck_by")
	pack["flee"] = float(_pack_rules()["flee_seconds"])
	var names: Array = pack["helpers"].keys().filter(func(who: String) -> bool: return players.has(who))
	names.sort()
	pack["helpers"] = {}  # beim Nachfolger zählt alles neu
	pack_broken.emit(id, leader["id"], names)


func _flee(enemy: Dictionary, delta: float) -> void:
	var threat := Vector3.ZERO
	var best := INF
	for id: String in players:
		var distance := _ground_distance(players[id]["pos"], enemy["pos"])
		if distance < best:
			best = distance
			threat = players[id]["pos"]
	var out := Vector2(enemy["pos"].x - threat.x, enemy["pos"].z - threat.z)
	out = out.normalized() if best < INF and out.length() > 0.01 else Vector2(enemy["pos"].x, enemy["pos"].z).normalized()
	# Nie durchs Dorf und nie aus dem Tal: dann seitlich weiter
	for turn in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4]:
		var ahead := Vector2(enemy["pos"].x, enemy["pos"].z) + out.rotated(turn) * 3.0
		if maxf(absf(ahead.x), absf(ahead.y)) < 90.0 and ahead.length() > 20.0 and not Hamlet.settled(ahead.x, ahead.y):
			_walk(enemy, Vector3(ahead.x, 0.0, ahead.y), float(_pack_rules()["flee_speed"]), delta)
			break
	enemy["home"] = enemy["pos"]


## Dorfplatz und Stonefold
func _is_safe(pos: Vector3) -> bool:
	return Vector2(pos.x, pos.z).length() < float(config["safe_radius"]) or Hamlet.is_safe(pos.x, pos.z)


## Nächster Spieler im Aggro-Radius, aber nie in der sicheren Zone und nie zu weit vom Heimatplatz.
func _nearest_target(enemy: Dictionary, aggro: float, leash := 0.0) -> String:
	var kind: Dictionary = config["enemies"][enemy["kind"]]
	var best := ""
	var best_distance := aggro
	for id: String in players:
		var pos: Vector3 = players[id]["pos"]
		if _is_safe(pos) or is_down(id):
			continue
		if _ground_distance(pos, enemy["home"]) > maxf(leash, float(kind["leash"])):
			continue
		var distance := _ground_distance(pos, enemy["pos"]) / float(players[id].get("notice", 1.0))
		if leash > 0.0 and float(players[id].get("struck", 0.0)) > 0.0 and int(players[id].get("struck_pack", 0)) == int(enemy.get("pack", 0)):
			distance *= float(_pack_rules()["hold_factor"])
		if distance < best_distance:
			best = id
			best_distance = distance
	return best


## Die Simulation setzt die Wölfe auf y=0. Erst die Ansicht fügt die
## Geländehöhe hinzu. Alle Reichweiten gelten daher in der Bodenebene.
static func _ground_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _hurt_player(player_id: String, damage: int) -> void:
	var me: Dictionary = players[player_id]
	if float(me["invulnerable"]) > 0.0 or is_down(player_id):
		return
	me["hp"] = maxi(0, int(me["hp"]) - damage)
	player_hit.emit(player_id, damage)
	if me.has("helps"):
		_break_help(player_id)
	if int(me["hp"]) > 0:
		return
	if _friend_near(player_id):
		me["down"] = float(config["revive"]["seconds"])
		player_downed.emit(player_id)
	else:
		_wake(player_id)


# --- Am Boden: ein Mitspieler hilft auf, sonst wacht man nach der Frist im Dorf auf ---

func is_down(player_id: String) -> bool:
	return float(players.get(player_id, {}).get("down", 0.0)) > 0.0


## Steht noch jemand in der Nähe, der helfen könnte?
func _friend_near(player_id: String) -> bool:
	for id: String in players:
		if id != player_id and not is_down(id) and _ground_distance(players[id]["pos"], players[player_id]["pos"]) <= float(config["revive"]["near"]):
			return true
	return false


## Mit vollem Leben im Dorf aufwachen
func _wake(player_id: String) -> void:
	var me: Dictionary = players[player_id]
	me.erase("down")
	me["hp"] = max_hp_of(player_id)
	me["invulnerable"] = float(config["player"]["invulnerable_seconds"])
	me["pos"] = _v(config["player"]["respawn"])
	me["respawned"] = true
	player_died.emit(player_id)


## Nicht länger warten. Gilt nur am Boden.
func give_up(player_id: String) -> bool:
	if not is_down(player_id):
		return false
	_wake(player_id)
	return true


## Der nächste Gefallene in Reichweite, "" = niemand
func fallen_near(player_id: String) -> String:
	var best := ""
	var best_distance := float(config["revive"]["reach"])
	for id: String in players:
		if id != player_id and is_down(id):
			var distance := _ground_distance(players[id]["pos"], players[player_id]["pos"])
			if distance <= best_distance:
				best = id
				best_distance = distance
	return best


## Beginnt aufzuhelfen. Gibt zurück, wem, oder "".
func start_help(player_id: String) -> String:
	if not players.has(player_id) or is_down(player_id):
		return ""
	var patient := fallen_near(player_id)
	if not patient.is_empty() and players[player_id].get("helps", "") != patient:
		players[player_id]["helps"] = patient
		players[player_id]["help_done"] = 0.0
	return patient


## Losgelassen
func stop_help(player_id: String) -> void:
	if players.has(player_id):
		players[player_id].erase("helps")


func _break_help(helper: String) -> void:
	var patient: String = players[helper]["helps"]
	players[helper].erase("helps")
	help_broken.emit(helper, patient)


func _step_fallen(delta: float) -> void:
	var rules: Dictionary = config["revive"]
	var helped := {}
	for helper: String in players:
		var me: Dictionary = players[helper]
		if not me.has("helps"):
			continue
		var patient: String = me["helps"]
		if not is_down(patient):  # steht schon, aufgewacht oder gegangen
			me.erase("helps")
		elif is_down(helper) or _ground_distance(players[patient]["pos"], me["pos"]) > float(rules["reach"]) + 0.4:
			_break_help(helper)
		else:
			helped[patient] = true
			me["help_done"] = float(me["help_done"]) + delta * 100.0 / (float(rules["hold"]) * float(me.get("help_percent", 100)))
			if float(me["help_done"]) >= 1.0:
				_raise(helper, patient)
	for id: String in players:
		# Solange jemand hilft, steht die Frist still
		if is_down(id) and not helped.has(id):
			players[id]["down"] = float(players[id]["down"]) - delta
			if float(players[id]["down"]) <= 0.0:
				_wake(id)


func _raise(helper: String, patient: String) -> void:
	players[helper].erase("helps")
	var up: Dictionary = players[patient]
	up.erase("down")
	up["hp"] = mini(max_hp_of(patient), int(players[helper].get("help_health", config["revive"]["health"])))
	up["invulnerable"] = float(config["revive"]["invulnerable_seconds"])
	player_revived.emit(helper, patient)


## Für die Anzeige: [{id, pos, left, by, done}], "by" hilft gerade und ist zu "done" (0..1) fertig
func fallen_snapshot() -> Array:
	var list := []
	for id: String in players:
		if not is_down(id):
			continue
		var entry := {"id": id, "pos": players[id]["pos"], "left": players[id]["down"], "by": "", "done": 0.0}
		for helper: String in players:
			if players[helper].get("helps", "") == id and float(players[helper]["help_done"]) >= float(entry["done"]):
				entry["by"] = helper
				entry["done"] = players[helper]["help_done"]
		list.append(entry)
	return list


## Zustand für die Anzeige beim Client: [{id, kind, pos, hp, dead}] 
func enemy_snapshot() -> Array:
	var list := []
	for enemy in enemies:
		list.append({"id": enemy["id"], "kind": enemy["kind"], "pos": enemy["pos"], "hp": enemy["hp"], "dead": float(enemy["dead_for"]) >= 0.0, "gone": enemy["gone"], "name": enemy.get("name", "")})
	return list


static func _v(values: Array) -> Vector3:
	return Vector3(float(values[0]), float(values[1]), float(values[2]))


## Ausweichrolle: kurze Unverwundbarkeit, dann Wartezeit. Gibt true zurück, wenn sie gilt.
func player_roll(player_id: String) -> bool:
	var me: Dictionary = players.get(player_id, {})
	if me.is_empty() or is_down(player_id) or float(me["roll_cooldown"]) > 0.0:
		return false
	me.erase("helps")
	me["roll_cooldown"] = float(config["player"]["roll_cooldown"])
	me["invulnerable"] = maxf(float(me["invulnerable"]), float(config["player"]["roll_invulnerable"]))
	player_rolled.emit(player_id)
	return true


## Ende des Ausholens: trifft nur, wenn das Ziel noch nahe ist und nicht ausgewichen ist.
func _resolve_bite(enemy: Dictionary, kind: Dictionary) -> void:
	enemy["windup"] = -1.0
	enemy["cooldown"] = float(kind["cooldown"])
	var target_id: String = enemy["target"]
	if not players.has(target_id) or is_down(target_id):
		return
	var distance := _ground_distance(players[target_id]["pos"], enemy["pos"])
	if distance <= float(kind["range"]) * float(kind["reach_factor"]):
		var bite := float(kind["damage"]) * (float(_pack_rules()["bite"]) if packs.has(int(enemy.get("pack", 0))) else 1.0)
		_hurt_player(target_id, roundi(bite))


## In der sicheren Zone erholt sich das Leben langsam (Bruchteile werden gesammelt).
func _regenerate(me: Dictionary, delta: float) -> void:
	var max_hp := int(me["max_hp"])
	var pos: Vector3 = me["pos"]
	if int(me["hp"]) >= max_hp or float(me.get("down", 0.0)) > 0.0 or not _is_safe(pos):
		me["regen"] = 0.0
		return
	me["regen"] = float(me.get("regen", 0.0)) + float(config["player"].get("regen_safe_per_second", 0.0)) * delta
	var whole := int(me["regen"])
	if whole > 0:
		me["regen"] = float(me["regen"]) - whole
		me["hp"] = mini(max_hp, int(me["hp"]) + whole)


## Heilung durch Essen. Gibt false zurück, wenn das Leben schon voll ist.
func heal(player_id: String, amount: int) -> bool:
	var me: Dictionary = players.get(player_id, {})
	if me.is_empty() or is_down(player_id):
		return false
	var max_hp := int(me["max_hp"])
	if int(me["hp"]) >= max_hp:
		return false
	me["hp"] = mini(max_hp, int(me["hp"]) + amount)
	return true


## Nächste verletzte Person in Reichweite, sonst man selbst, sonst niemand ("")
func patient_for(healer: String, reach: float) -> String:
	if not players.has(healer) or is_down(healer):
		return ""
	var best := ""
	var best_distance := reach
	for id: String in players:
		if id == healer or is_down(id) or hp_of(id) >= max_hp_of(id):
			continue
		var distance := _ground_distance(players[id]["pos"], players[healer]["pos"])
		if distance < best_distance:
			best = id
			best_distance = distance
	if best.is_empty() and hp_of(healer) < max_hp_of(healer):
		return healer
	return best


## Gegner laufen nicht durch Häuser, Bäume und Zäune: aus Hindernis-Kreisen herausschieben.
## Hindernisse (x, z, Radius) trägt die Szene in CombatObstacles ein.
static func push_out(pos: Vector3, body_radius: float) -> Vector3:
	for obstacle: Vector3 in CombatObstacles.list:
		var offset := Vector2(pos.x - obstacle.x, pos.z - obstacle.y)
		var min_distance := obstacle.z + body_radius
		var distance := offset.length()
		if distance < min_distance:
			var direction := offset / distance if distance > 0.001 else Vector2.RIGHT
			pos.x = obstacle.x + direction.x * min_distance
			pos.z = obstacle.y + direction.y * min_distance
	return pos


func max_hp_of(player_id: String) -> int:
	return int(players.get(player_id, {}).get("max_hp", config["player"]["max_hp"]))


## Ausrüstung des Spielers (aus dem Inventar): mehr Schaden, mehr Maximal-Leben (zusätzliches Leben wird geschenkt).
func set_gear(player_id: String, damage_bonus: int, hp_bonus: int) -> void:
	var me: Dictionary = players.get(player_id, {})
	if me.is_empty():
		return
	me["damage_bonus"] = damage_bonus
	var new_max := int(config["player"]["max_hp"]) + hp_bonus
	var diff := new_max - int(me["max_hp"])
	me["max_hp"] = new_max
	if is_down(player_id):
		return
	me["hp"] = clampi(int(me["hp"]) + maxi(diff, 0), 0, new_max)
