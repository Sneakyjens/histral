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

var config: Dictionary
var enemies: Array[Dictionary] = []  # {id, kind, pos, home, hp, cooldown, dead_for}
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
	if me.is_empty() or float(me["cooldown"]) > 0.0:
		return -1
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
	enemy_hit.emit(best, damage, player_id)
	# Rückstoß und kurze Benommenheit; ein Angriff in Vorbereitung wird unterbrochen
	var push: Vector3 = (target["pos"] as Vector3) - (me["pos"] as Vector3)
	push.y = 0.0
	if push.length() > 0.001:
		target["pos"] += push.normalized() * float(rules["knockback"])
	target["stagger"] = float(rules["stagger"])
	target["windup"] = -1.0
	if int(target["hp"]) <= 0:
		target["hp"] = 0
		target["dead_for"] = 0.0
		var loot := int(config["enemies"][target["kind"]]["loot_coins"])
		enemy_died.emit(best, player_id, loot)
	return best


func step(delta: float) -> void:
	for id: String in players:
		var me: Dictionary = players[id]
		me["cooldown"] = maxf(0.0, float(me["cooldown"]) - delta)
		me["invulnerable"] = maxf(0.0, float(me["invulnerable"]) - delta)
		me["roll_cooldown"] = maxf(0.0, float(me["roll_cooldown"]) - delta)
		_regenerate(me, delta)
	for enemy in enemies:
		_step_enemy(enemy, delta)


func _step_enemy(enemy: Dictionary, delta: float) -> void:
	var kind: Dictionary = config["enemies"][enemy["kind"]]
	if enemy["gone"]:
		return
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
	elif float(enemy["cooldown"]) <= 0.0:
		enemy["windup"] = float(kind["windup"])
		enemy["target"] = target_id
		enemy_windup.emit(enemy["id"])


## Dorfplatz und Stonefold
func _is_safe(pos: Vector3) -> bool:
	return Vector2(pos.x, pos.z).length() < float(config["safe_radius"]) or Hamlet.is_safe(pos.x, pos.z)


## Nächster Spieler im Aggro-Radius, aber nie in der sicheren Zone und nie zu weit vom Heimatplatz.
func _nearest_target(enemy: Dictionary, aggro: float) -> String:
	var kind: Dictionary = config["enemies"][enemy["kind"]]
	var best := ""
	var best_distance := aggro
	for id: String in players:
		var pos: Vector3 = players[id]["pos"]
		if _is_safe(pos):
			continue
		if _ground_distance(pos, enemy["home"]) > float(kind["leash"]):
			continue
		var distance := _ground_distance(pos, enemy["pos"]) / float(players[id].get("notice", 1.0))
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
	if float(me["invulnerable"]) > 0.0:
		return
	me["hp"] = maxi(0, int(me["hp"]) - damage)
	player_hit.emit(player_id, damage)
	if int(me["hp"]) == 0:
		me["hp"] = max_hp_of(player_id)
		me["invulnerable"] = float(config["player"]["invulnerable_seconds"])
		me["pos"] = _v(config["player"]["respawn"])
		me["respawned"] = true
		player_died.emit(player_id)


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
	if me.is_empty() or float(me["roll_cooldown"]) > 0.0:
		return false
	me["roll_cooldown"] = float(config["player"]["roll_cooldown"])
	me["invulnerable"] = maxf(float(me["invulnerable"]), float(config["player"]["roll_invulnerable"]))
	player_rolled.emit(player_id)
	return true


## Ende des Ausholens: trifft nur, wenn das Ziel noch nahe ist und nicht ausgewichen ist.
func _resolve_bite(enemy: Dictionary, kind: Dictionary) -> void:
	enemy["windup"] = -1.0
	enemy["cooldown"] = float(kind["cooldown"])
	var target_id: String = enemy["target"]
	if not players.has(target_id):
		return
	var distance := _ground_distance(players[target_id]["pos"], enemy["pos"])
	if distance <= float(kind["range"]) * float(kind["reach_factor"]):
		_hurt_player(target_id, int(kind["damage"]))


## In der sicheren Zone erholt sich das Leben langsam (Bruchteile werden gesammelt).
func _regenerate(me: Dictionary, delta: float) -> void:
	var max_hp := int(me["max_hp"])
	var pos: Vector3 = me["pos"]
	if int(me["hp"]) >= max_hp or not _is_safe(pos):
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
	if me.is_empty():
		return false
	var max_hp := int(me["max_hp"])
	if int(me["hp"]) >= max_hp:
		return false
	me["hp"] = mini(max_hp, int(me["hp"]) + amount)
	return true


## Nächste verletzte Person in Reichweite, sonst man selbst, sonst niemand ("")
func patient_for(healer: String, reach: float) -> String:
	if not players.has(healer):
		return ""
	var best := ""
	var best_distance := reach
	for id: String in players:
		if id == healer or hp_of(id) >= max_hp_of(id):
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
	me["hp"] = clampi(int(me["hp"]) + maxi(diff, 0), 0, new_max)
