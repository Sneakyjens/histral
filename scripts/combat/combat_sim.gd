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
		enemies.append({"id": enemies.size(), "kind": spawn["kind"], "pos": pos, "home": pos, "hp": int(kind["max_hp"]), "cooldown": 0.0, "dead_for": -1.0, "windup": -1.0, "stagger": 0.0, "target": ""})


func set_player(player_id: String, pos: Vector3, facing_yaw: float) -> void:
	if not players.has(player_id):
		players[player_id] = {"pos": pos, "facing": facing_yaw, "hp": int(config["player"]["max_hp"]), "cooldown": 0.0, "invulnerable": 0.0, "roll_cooldown": 0.0}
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
		if float(enemy["dead_for"]) >= 0.0:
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
	target["hp"] = int(target["hp"]) - int(rules["damage"])
	enemy_hit.emit(best, int(rules["damage"]), player_id)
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
	for enemy in enemies:
		_step_enemy(enemy, delta)


func _step_enemy(enemy: Dictionary, delta: float) -> void:
	var kind: Dictionary = config["enemies"][enemy["kind"]]
	if float(enemy["dead_for"]) >= 0.0:
		enemy["dead_for"] = float(enemy["dead_for"]) + delta
		if float(enemy["dead_for"]) >= float(kind["respawn_seconds"]):
			enemy["hp"] = int(kind["max_hp"])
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
	var target_id := _nearest_target(enemy, float(kind["aggro"]))
	var goal: Vector3 = enemy["home"]
	if not target_id.is_empty():
		goal = players[target_id]["pos"]
	var to_goal: Vector3 = goal - enemy["pos"]
	to_goal.y = 0.0
	var distance: float = to_goal.length()
	if target_id.is_empty():
		if distance > 0.3:
			enemy["pos"] += to_goal / distance * minf(float(kind["speed"]) * delta, distance)
		return
	if distance > float(kind["range"]) * 0.9:
		enemy["pos"] += to_goal / distance * minf(float(kind["speed"]) * delta, distance)
	elif float(enemy["cooldown"]) <= 0.0:
		enemy["windup"] = float(kind["windup"])
		enemy["target"] = target_id
		enemy_windup.emit(enemy["id"])


## Nächster Spieler im Aggro-Radius, aber nie in der sicheren Zone und nie zu weit vom Heimatplatz.
func _nearest_target(enemy: Dictionary, aggro: float) -> String:
	var kind: Dictionary = config["enemies"][enemy["kind"]]
	var best := ""
	var best_distance := aggro
	for id: String in players:
		var pos: Vector3 = players[id]["pos"]
		if Vector2(pos.x, pos.z).length() < float(config["safe_radius"]):
			continue
		if (pos - enemy["home"]).length() > float(kind["leash"]):
			continue
		var distance: float = (pos - enemy["pos"]).length()
		if distance < best_distance:
			best = id
			best_distance = distance
	return best


func _hurt_player(player_id: String, damage: int) -> void:
	var me: Dictionary = players[player_id]
	if float(me["invulnerable"]) > 0.0:
		return
	me["hp"] = maxi(0, int(me["hp"]) - damage)
	player_hit.emit(player_id, damage)
	if int(me["hp"]) == 0:
		me["hp"] = int(config["player"]["max_hp"])
		me["invulnerable"] = float(config["player"]["invulnerable_seconds"])
		me["pos"] = _v(config["player"]["respawn"])
		me["respawned"] = true
		player_died.emit(player_id)


## Zustand für die Anzeige beim Client: [{id, kind, pos, hp, dead}] 
func enemy_snapshot() -> Array:
	var list := []
	for enemy in enemies:
		list.append({"id": enemy["id"], "kind": enemy["kind"], "pos": enemy["pos"], "hp": enemy["hp"], "dead": float(enemy["dead_for"]) >= 0.0})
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
	var distance: float = ((players[target_id]["pos"] as Vector3) - (enemy["pos"] as Vector3)).length()
	if distance <= float(kind["range"]) * float(kind["reach_factor"]):
		_hurt_player(target_id, int(kind["damage"]))
