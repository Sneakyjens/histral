extends Node
## Zwei Prozesse: Der Gast fällt, der Host hilft auf. Dann fällt der Host, der Gast hilft mit Kräutern auf.
## Danach gibt der Gast am Boden auf, und zuletzt trennt er sich liegend und kommt wieder.
## Start mit -- role=host und -- role=client, Port 7799.

const PORT := 7799
const SPOT := Vector3(30, 0, 0)
var _role := "host"
var _failures := 0
var _stage := 0


func _check(label: String, ok: bool) -> void:
	print("%s  [%s] %s" % ["PASS" if ok else "FAIL", _role, label])
	if not ok:
		_failures += 1


func _wait_until(done: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await get_tree().process_frame
	return done.call()


@rpc("any_peer", "call_remote", "reliable")
func _seen(stage: int) -> void:
	_stage = stage


func _reached(stage: int) -> bool:
	return await _wait_until(func() -> bool: return _stage >= stage, 20)


func _hold(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.physical_keycode = KEY_E
	event.pressed = down
	Input.parse_input_event(event)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("role="):
			_role = arg.trim_prefix("role=")
	await get_tree().process_frame
	World.reset()
	World._clock.paused = true
	World.state.wolves = []
	World.state.packs = []
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(0.5).timeout
	var combat := scene.get_node("Combat") as CombatController
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	Net.local_name = "Tom" if _role == "host" else "Anna"
	if _role == "host":
		Net.host(PORT)
	else:
		Net.join("127.0.0.1", PORT)
	var connected := await _wait_until(func() -> bool: return Net.players.size() == 2, 15)
	_check("connected", connected)
	if connected:
		player.global_position = SPOT + Vector3(0 if _role == "host" else 1.4, Terrain3D.height(SPOT.x, SPOT.z) + 0.2, 0)
		if _role == "host":
			await _host(combat, player)
		else:
			await _guest(combat, player)
	Net.leave()
	scene.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT[%s]: %d failure(s)" % [_role, _failures])
	get_tree().quit(1 if _failures else 0)


func _host(combat: CombatController, player: CharacterBody3D) -> void:
	var guest: String = Net.player_id_of(Net.guests()[0])
	var sync := get_tree().get_first_node_in_group("player_sync") as PlayerSync
	await _wait_until(func() -> bool: return combat.sim.players.has(guest) and combat.sim.players[guest]["pos"].distance_to(player.global_position) < 2.0, 10)
	await get_tree().create_timer(0.5).timeout
	# 1. Der Gast fällt
	TradeRules.wallet(World.state, World.content, guest)["items"]["bread"] = 1
	combat.sim._hurt_player(guest, 99)
	_check("the guest is on the ground", combat.sim.is_down(guest))
	_check("the guest knows it", await _reached(1))
	var lying: Vector3 = combat.sim.players[guest]["pos"]
	await _reached(2)
	_check("a cheating guest does not crawl away", combat.sim.players[guest]["pos"] == lying and Vector2(sync.remote_poses()[guest]["pos"].x - lying.x, sync.remote_poses()[guest]["pos"].z - lying.z).length() < 0.01)
	_check("nor eat, strike or stand up by wish", combat.sim.is_down(guest) and TradeRules.count(World.state, World.content, guest, "bread") == 1)
	_check("everybody sees the guest lying there", sync.figure_of(guest)._posture == "down")
	_check("the prompt offers help", combat._prompt.title() == "Hold E to help Anna up")
	_hold(true)
	_check("holding E raises the guest", await _wait_until(func() -> bool: return not combat.sim.is_down(guest), 6) and combat.sim.hp_of(guest) == 15)
	_hold(false)
	_check("I learned from it", Skills.xp(World.state, World.content, "p1", "healing") == 15)
	_check("the guest is back", await _reached(3))
	# 2. Der Host fällt, der Gast hat Kräuter
	TradeRules.wallet(World.state, World.content, guest)["items"]["herbs"] = 1
	World.changed.emit()
	combat.sim._hurt_player("p1", 99)
	_check("now I am down", combat.sim.is_down("p1"))
	_check("the guest helps me up with herbs", await _wait_until(func() -> bool: return not combat.sim.is_down("p1"), 15) and combat.sim.hp_of("p1") == 35 and TradeRules.count(World.state, World.content, guest, "herbs") == 0)
	await get_tree().create_timer(0.2).timeout
	_check("and I can move again", not player.down)
	await _reached(4)
	# 3. Aufgeben
	combat.sim.players[guest]["invulnerable"] = 0.0
	combat.sim._hurt_player(guest, 99)
	_check("the guest gives up and wakes in the village", await _wait_until(func() -> bool: return not combat.sim.is_down(guest) and combat.sim.players[guest]["pos"].distance_to(Vector3(0, 0, 3)) < 2.0, 10) and combat.sim.hp_of(guest) == 50)
	await _reached(5)
	# 4. Trennen am Boden
	await _wait_until(func() -> bool: return combat.sim.players[guest]["pos"].distance_to(player.global_position) < 3.0, 8)
	combat.sim.players[guest]["invulnerable"] = 0.0
	combat.sim._hurt_player(guest, 99)
	_check("down once more", combat.sim.is_down(guest))
	combat.sim.start_help("p1")
	_check("the guest drops out", await _wait_until(func() -> bool: return not combat.sim.players.has(guest), 15))
	await get_tree().create_timer(0.3).timeout
	_check("I am not stuck helping nobody", not combat.sim.players["p1"].has("helps") and combat._fallen.is_empty() and player.figure()._posture == "")
	_check("the guest returns", await _wait_until(func() -> bool: return combat.sim.players.has(guest), 20))
	_check("and stands in the village", not combat.sim.is_down(guest) and combat.sim.hp_of(guest) == 50 and combat.sim.players[guest]["pos"].distance_to(Vector3(0, 0, 3)) < 3.0)
	await _reached(6)


func _guest(combat: CombatController, player: CharacterBody3D) -> void:
	var sync := get_tree().get_first_node_in_group("player_sync") as PlayerSync
	var down := func() -> bool: return player.down
	var up := func() -> bool: return not player.down
	# 1.
	_check("I fall", await _wait_until(down, 15))
	_check("and am told what to do", await _wait_until(func() -> bool: return combat._prompt.title().begins_with("You are down"), 2))
	_seen.rpc_id(1, 1)
	# Schummeln: an der eigenen Anzeige vorbei
	combat.set_physics_process(false)
	for i in 10:
		sync._rpc_pose.rpc_id(1, player.global_position + Vector3(i * 0.4, 0, 0), 1.0, true, "")
		Net._rpc_command.rpc_id(1, {"cmd": "use", "item": "bread"})
		combat._rpc_attack.rpc_id(1, 0.0)
		combat._rpc_help.rpc_id(1, true)
		await get_tree().create_timer(0.03).timeout
	await get_tree().create_timer(0.4).timeout
	combat.set_physics_process(true)
	_seen.rpc_id(1, 2)
	_check("I see who is helping", await _wait_until(func() -> bool: return combat._prompt.title() == "Tom is helping you up.", 8))
	_check("Tom kneels beside me", sync.figure_of("p1")._posture == "help")
	_check("I stand again", await _wait_until(up, 8))
	_check("with little health", await _wait_until(func() -> bool: return combat._my_hp == 15, 2))
	_seen.rpc_id(1, 3)
	# 2.
	_check("Tom falls", await _wait_until(func() -> bool: return combat.lies("p1"), 10))
	_check("I have herbs", await _wait_until(func() -> bool: return TradeRules.count(World.state, World.content, Net.local_player_id(), "herbs") == 1, 5))
	await get_tree().create_timer(0.3).timeout
	_check("his name plate says so", "down" in sync.remote_player(1)._label.text and combat._prompt.title() == "Hold E to help Tom up")
	_hold(true)
	_check("I help him up", await _wait_until(func() -> bool: return not combat.lies("p1"), 8))
	_hold(false)
	_check("I learned from it", await _wait_until(func() -> bool: return Skills.xp(World.state, World.content, Net.local_player_id(), "healing") == 15, 5))
	_seen.rpc_id(1, 4)
	# 3.
	_check("down again", await _wait_until(down, 10))
	_hold(true)
	_check("I would rather go home", await _wait_until(func() -> bool: return not player.down and player.global_position.distance_to(Vector3(0, 0, 3)) < 2.0, 6))
	_hold(false)
	player.global_position = SPOT + Vector3(1.4, Terrain3D.height(SPOT.x, SPOT.z) + 0.2, 0)
	_seen.rpc_id(1, 5)
	# 4.
	_check("the last fall", await _wait_until(down, 15))
	await get_tree().create_timer(0.3).timeout
	Net.leave()
	await get_tree().create_timer(1.5).timeout
	_check("on my own I am not stuck", not player.down and player.figure()._posture == "")
	Net.join("127.0.0.1", PORT)
	_check("back in the valley", await _wait_until(func() -> bool: return Net.players.size() == 2, 15))
	await get_tree().create_timer(1.0).timeout
	_check("on my feet in the village", not player.down and combat._my_hp == 50 and player.global_position.distance_to(Vector3(0, 0, 3)) < 3.0)
	_seen.rpc_id(1, 6)
	await get_tree().create_timer(0.5).timeout
