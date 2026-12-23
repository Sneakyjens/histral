extends Node
## Kampf im Koop (zwei Prozesse): Client greift an, Host entscheidet, Beute geht an den Client.
##   powershell -File tools/test_fight.ps1
var _role := "host"
var _failures := 0


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + "[" + _role + "] " + label)
	if not ok:
		_failures += 1


func _wait_until(cond: Callable, seconds: float) -> bool:
	var t := 0.0
	while t < seconds:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("role="):
			_role = arg.trim_prefix("role=")
	await get_tree().process_frame
	World.reset()
	if _role == "host":  # feste Wölfe wie früher die Spawn-Punkte
		World.state.wolves = []
		World.state.packs = []
		Fauna.fauna_seq_bump(World.state)
		Fauna.spawn_wolf_for_test(World.state, 0, 40, Vector2i(110, 90))
		Fauna.spawn_wolf_for_test(World.state, 1, 40, Vector2i(-110, 80))
		Fauna.spawn_wolf_for_test(World.state, 0, 40, Vector2i(100, -90))
	var scene := (load("res://scenes/main3d.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().create_timer(0.5).timeout
	var combat := scene.get_node("Combat") as CombatController
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var home := Vector3(-11.0, 0.0, 8.0)  # Wolf 1
	if _role == "host":
		Net.local_name = "Host"
		Net.host(7793)
		player.global_position = Vector3(0, 0, 0)
		await _wait_until(func() -> bool: return Net.players.size() == 2, 20.0)
		var killed := await _wait_until(func() -> bool: return combat.sim != null and combat.sim.enemies[1]["hp"] == 0, 30.0)
		_check("host: wolf killed by the client", killed)
		var peer := 0
		for p: int in Net.players:
			if p != 1:
				peer = p
		_check("host: loot went to the client's wallet", TradeRules.coins(World.state, World.content, Net.player_id_of(peer)) == 13)
		_check("host: host's own wallet untouched", TradeRules.coins(World.state, World.content, "p1") == 10)
		# Der Gast versorgt den verletzten Host
		var guest := Net.player_id_of(peer)
		var helped := []
		World.tended.connect(func(by: String, who: String, amount: int) -> void: helped.append([by, who, amount]))
		combat.sim.players["p1"]["hp"] = 5
		TradeRules.wallet(World.state, World.content, guest)["items"]["herbs"] = 1
		World.changed.emit()
		await _wait_until(func() -> bool: return not helped.is_empty(), 10.0)
		_check("host: the guest tended my wounds", helped == [[guest, "p1", 20]] and combat.sim.hp_of("p1") >= 25)
		_check("host: the herbs are used up", TradeRules.count(World.state, World.content, guest, "herbs") == 0)
		await _wait_until(func() -> bool: return Net.players.size() == 1, 25.0)
	else:
		Net.local_name = "Anna"
		Net.join("127.0.0.1", 7793)
		await _wait_until(func() -> bool: return multiplayer.get_peers().size() > 0, 10.0)
		await get_tree().create_timer(1.0).timeout
		player.global_position = home + Vector3(-1.4, 0, 0)
		player._figure.rotation.y = -PI / 2.0
		await get_tree().create_timer(1.0).timeout
		for i in 6:
			combat.attack_local()
			await get_tree().create_timer(0.7).timeout
			player.global_position = combat._views[1].target_position + Vector3(-1.4, 0, 0) if combat._views.has(1) else home + Vector3(-1.4, 0, 0)
		var seen := await _wait_until(func() -> bool: return combat._views.has(1) and combat._views[1]._dead, 8.0)
		_check("client: sees the wolf die", seen)
		var rich := await _wait_until(func() -> bool: return TradeRules.coins(World.state, World.content, Net.local_player_id()) == 13, 8.0)
		_check("client: received the loot via snapshot", rich)
		await _wait_until(func() -> bool: return TradeRules.count(World.state, World.content, Net.local_player_id(), "herbs") == 1, 8.0)
		player.global_position = Vector3(1.5, 0, 0)
		await get_tree().create_timer(0.6).timeout
		combat.tend_local()
		var learned := await _wait_until(func() -> bool: return Skills.xp(World.state, World.content, Net.local_player_id(), "healing") == 12, 6.0)
		_check("client: helping taught me something", learned)
		Net.leave()
	print("RESULT[%s]: %d failure(s)" % [_role, _failures])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(1 if _failures > 0 else 0)
