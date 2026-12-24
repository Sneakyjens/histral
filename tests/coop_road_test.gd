extends Node
## Zwei Prozesse: Der Gast sieht Tess laufen, handeln und heimkehren und liest die Tafel in Stonefold.
## Start mit -- role=host und -- role=client, Port 7797.

var _role := "host"
var _failures := 0
var _stage := 0
var director
var tess: Node3D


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


func _phase(name_: String) -> bool:
	return Road.trip(World.state).get("phase", "") == name_


## Schneller als in Echtzeit, aber in gleichmäßigen Schritten
func _walk(done: Callable) -> void:
	for i in 1200:
		for k in 6:
			if done.call():
				return
			director._physics_process(1.0 / 60)
		await get_tree().process_frame


func _host() -> void:
	_check("guest is ready", await _wait_until(func() -> bool: return _stage == 1, 15))
	World.state.tick = 2
	await _walk(func() -> bool: return tess.global_position.z < 30.0)
	_check("guest sees her on the road", await _wait_until(func() -> bool: return _stage == 2, 10))
	await _walk(func() -> bool: return _phase(Road.THERE))
	_check("guest sees her at the market", await _wait_until(func() -> bool: return _stage == 3, 10))
	for i in 8:
		World.advance()
	await _walk(func() -> bool: return Road.trip(World.state).is_empty())
	_check("guest sees her home", await _wait_until(func() -> bool: return _stage == 4, 10))


func _guest() -> void:
	var home := tess.global_position
	_check("same Stonefold for the guest", home.y > 8.0 and World.content.npcs.has("hazel"))
	_seen.rpc_id(1, 1)
	_check("she walks", await _wait_until(func() -> bool: return _phase(Road.OUT) and tess.global_position.distance_to(home) > 12.0, 40))
	var at := tess.global_position
	_check("on the ground", absf(at.y - Terrain3D.height(at.x, at.z)) < 0.4)
	_check("the guest's map follows her", director.journeys().any(func(j: Dictionary) -> bool: return j["title"] == "Off to the village"))
	_seen.rpc_id(1, 2)
	_check("she stands in the square", await _wait_until(func() -> bool: return _phase(Road.THERE) and Vector2(tess.global_position.x, tess.global_position.z).distance_to(Hamlet.MARKET) < 1.0, 40))
	_seen.rpc_id(1, 3)
	_check("she is home again", await _wait_until(func() -> bool: return World.state.facts.has(Road.LAST) and Road.trip(World.state).is_empty() and tess.global_position.distance_to(home) < 1.0, 60))
	_check("the guest reads the same tally", Road.board(World.state, World.content).contains("grain from Bram"))
	_seen.rpc_id(1, 4)
	await get_tree().create_timer(0.5).timeout


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("role="):
			_role = arg.trim_prefix("role=")
	await get_tree().process_frame
	World.reset()
	World._clock.paused = true
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	director = get_tree().get_first_node_in_group("resident_director")
	tess = scene.get_node("Tess")
	scene.get_node("Player").global_position = Vector3(12, 0, 12)
	if _role == "host":
		director.set_physics_process(false)
		Net.host(7797)
	else:
		Net.join("127.0.0.1", 7797)
	var connected := await _wait_until(func() -> bool: return Net.players.size() == 2, 15)
	_check("connected", connected)
	if connected and _role == "host":
		await _host()
		await _wait_until(func() -> bool: return Net.players.size() == 1, 3)
	elif connected:
		await _guest()
	Net.leave()
	scene.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT[%s]: %d failure(s)" % [_role, _failures])
	get_tree().quit(1 if _failures else 0)
