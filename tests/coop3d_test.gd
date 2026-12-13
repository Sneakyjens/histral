extends Node
## Koop mit der echten 3D-Szene, zwei Prozesse (Host/Client): jeder sieht den anderen Spieler.
##   powershell -File tools/test_coop.ps1
var _role := "host"
var _failures := 0
var _ready_for_mill := false


@rpc("authority","reliable")
func _position_checked() -> void:
	_ready_for_mill = true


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
	var scene := (load("res://scenes/main3d.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout
	var sync := scene.get_node("PlayerSync") as PlayerSync
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if _role == "host":
		Net.local_name = "Host"
		Net.host(7792)
		player.global_position = Vector3(1, 0, -2)
	else:
		Net.local_name = "Anna"
		Net.join("127.0.0.1", 7792)
		player.global_position = Vector3(-3, 0, 4)
	var seen := await _wait_until(func() -> bool: return sync.remote_count() == 1, 20.0)
	_check("sees the other player", seen)
	if seen:
		var remote: RemotePlayer3D = sync.remote_player(sync._remote.keys()[0])
		await get_tree().create_timer(1.5).timeout
		var want := Vector3(-3, 0, 4) if _role == "host" else Vector3(1, 0, -2)
		_check("other player is at the right place", remote.position.distance_to(want) < 0.5)
		if _role == "host":
			_position_checked.rpc()
	# Hostende wartet, bis der Client geht
	if _role == "host":
		await _wait_until(func() -> bool: return Net.players.size() == 1, 20.0)
		await get_tree().create_timer(0.3).timeout
		_check("remote figure removed after leaving", sync.remote_count() == 0)
	else:
		_check("host finished checking start pose",await _wait_until(func() -> bool: return _ready_for_mill, 5.0))
		player.global_position = Vector3(7.2,0,-8.04)
		await get_tree().create_timer(0.65).timeout
		Net.send_command({"cmd":"work", "station":"Mill"})
		var read := await _wait_until(func() -> bool: return World.state.facts.get(Net.local_player_id()+":ledger",false), 5.0)
		_check("host replicates the visitor's ledger finding",read)
		_check("room reply reaches the visitor",scene.get_node("DialogueBox").is_open)
		await get_tree().create_timer(0.45).timeout
		Net.leave()
	scene.queue_free()
	print("RESULT[%s]: %d failure(s)" % [_role, _failures])
	await get_tree().create_timer(0.5).timeout
	get_tree().quit(1 if _failures > 0 else 0)
