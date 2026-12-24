extends Node
## Zwei Prozesse gegen ein Rudel: Der Gast sieht Leitwolf, Heulen und Bau, trifft mit und bekommt den Dank.
## Start mit -- role=host und -- role=client, Port 7798.

const DEN := Vector2i(300, 250)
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


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("role="):
			_role = arg.trim_prefix("role=")
	await get_tree().process_frame
	World.reset()
	World._clock.paused = true
	if _role == "host":
		World.state.wolves = []
		World.state.packs = []
		var wolves := []
		for i in 3:
			wolves.append(Fauna.spawn_wolf_for_test(World.state, i % 2, 50 - i, DEN))
		Fauna._settle_pack(World.state, wolves)
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(0.5).timeout
	var combat := scene.get_node("Combat") as CombatController
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	player.global_position = Vector3(12, 0, 12)
	if _role == "host":
		Net.host(7798)
	else:
		Net.join("127.0.0.1", 7798)
	var connected := await _wait_until(func() -> bool: return Net.players.size() == 2, 15)
	_check("connected", connected)
	if connected and _role == "host":
		await _host(combat)
	elif connected:
		await _guest(combat, player)
	Net.leave()
	scene.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT[%s]: %d failure(s)" % [_role, _failures])
	get_tree().quit(1 if _failures else 0)


func _host(combat: CombatController) -> void:
	var guest: String = Net.player_id_of(Net.guests()[0])
	_check("the guest stands before the pack", await _wait_until(func() -> bool: return _stage == 1, 20))
	var leader: Dictionary = combat.sim.enemies.filter(func(e: Dictionary) -> bool: return e["kind"] == "leader")[0]
	# Heulen erzwingen: Der Gast steht in Reichweite, die Wartezeit ist um
	combat.sim.players[guest]["invulnerable"] = 999.0
	combat.sim.packs[int(leader["pack"])]["howl_wait"] = 0.0
	combat.sim.packs[int(leader["pack"])]["alarm"] = 5.0
	_check("the guest hears the howl", await _wait_until(func() -> bool: return _stage == 2, 15))
	leader["hp"] = 10
	leader["cooldown"] = 60.0
	_check("the guest brings the leader down", await _wait_until(func() -> bool: return float(leader["dead_for"]) >= 0.0, 20))
	_check("the valley knows it was the guest", World.state.facts.has(Fauna.BROKEN) and World.state.events[int(World.state.facts[Fauna.BROKEN])]["data"]["helpers"] == [guest])
	await _wait_until(func() -> bool: return _stage == 3, 10)


func _guest(combat: CombatController, player: CharacterBody3D) -> void:
	_check("the guest's map knows the den", await _wait_until(func() -> bool: return World.state.packs.size() == 1 and World.state.wolves.size() == 3, 8))
	var at := Vector3(30, 0, 13)
	at.y = Terrain3D.height(at.x, at.z) + 0.1
	player.global_position = at
	var leads := func() -> Array: return combat._views.values().filter(func(v: EnemyView3D) -> bool: return v.kind_id == "leader")
	_check("the guest sees which one leads", await _wait_until(func() -> bool: return leads.call().size() == 1, 8))
	_seen.rpc_id(1, 1)
	_check("the howl arrives", await _wait_until(func() -> bool: return combat._message.text.contains("howls"), 15))
	_seen.rpc_id(1, 2)
	for i in 24:
		var there: Array = leads.call()
		if there.is_empty() or not there[0].is_alive():
			break
		player.global_position = there[0].target_position + Vector3(0, 0.1, 1.4)
		player._figure.rotation.y = 0.0
		await get_tree().create_timer(0.35).timeout
		combat.attack_local()
		await get_tree().create_timer(0.35).timeout
	_check("the news reaches the guest", await _wait_until(func() -> bool: return World.state.facts.has(Fauna.BROKEN), 10))
	_check("Bram would thank the guest", Fauna.facts_text(World.state, "bram", Net.local_player_id()).contains("grateful"))
	_seen.rpc_id(1, 3)
	await get_tree().create_timer(0.5).timeout
