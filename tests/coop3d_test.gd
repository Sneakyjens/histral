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
			var guest := Net.player_id_of(int(sync._remote.keys()[0]))
			TradeRules.wallet(World.state,World.content,guest).items["wool"] = 3
			_position_checked.rpc()
			_check("host raises ridge", World.reshape({"site":"east","core":3,"radius":9,"rim":0}))
	# Hostende wartet, bis der Client geht
	if _role == "host":
		if seen:
			_check("host sees visitor's shawl",await _wait_until(func() -> bool:
				var guest = sync.figure_of(Net.player_id_of(int(sync._remote.keys()[0]))) if not sync._remote.is_empty() else null
				return guest!=null and guest._shawl!=null and guest._shawl.visible,8.0))
		await _wait_until(func() -> bool: return Net.players.size() == 1, 20.0)
		await get_tree().create_timer(0.3).timeout
		_check("remote figure removed after leaving", sync.remote_count() == 0)
	else:
		_check("host finished checking start pose",await _wait_until(func() -> bool: return _ready_for_mill, 5.0))
		_check("client shares ridge",await _wait_until(func() -> bool: return is_equal_approx(Terrain3D.height(64,0),Terrain3D.base_height(64,0)+3),5.0))
		_check("client cannot reshape valley",not World.reshape({"site":"west","core":3,"radius":9,"rim":0}))
		var journal = scene.get_node("Chronicle")
		journal._switch(KEY_I)
		_check("guest sees their own bag",journal._travel.selected == "wool" and journal._travel.rows.wool.get_node("Count").text == "× 3")
		journal._switch(KEY_M)
		journal._travel.zoom.pressed.emit()
		_check("guest can mark the new ridge",journal._travel.targets.get_child_count()==2)
		journal._switch(0)
		var who := Net.local_player_id()
		var tree := World.Firewood.nearest(World.state,int(World.content.rules.day_ticks),Vector3.ZERO)
		var spot := World.Firewood.spot(tree)
		player.global_position = Vector3(spot.x,Terrain3D.height(spot.x,spot.y)+0.25,spot.y)
		await get_tree().create_timer(0.6).timeout
		Net.send_command({"cmd":"gather","tree":tree.id})
		Net.send_command({"cmd":"gather","tree":tree.id})
		_check("guest gathers shared firewood",await _wait_until(func() -> bool: return TradeRules.count(World.state,World.content,who,"wood")==1,3.0))
		await get_tree().create_timer(0.3).timeout
		_check("same pile cannot pay twice",TradeRules.count(World.state,World.content,who,"wood")==1 and not get_tree().get_first_node_in_group("firewood")._piles.has(tree.id))
		var rack = get_tree().get_nodes_in_group("village_rooms").filter(func(room): return room.shop=="Herbs")[0]
		player.global_position = rack.to_global(Vector3.ZERO)
		await get_tree().create_timer(0.5).timeout
		journal._switch(KEY_C)
		journal._travel.weave.pressed.emit()
		_check("guest weaves at rack",await _wait_until(func() -> bool: return TradeRules.count(World.state,World.content,who,"wool_wrap")==1,4.0))
		_check("guest wears shawl",player.figure()._shawl!=null and player.figure()._shawl.visible)
		journal._switch(0)
		player.global_position = Vector3(55.8,Terrain3D.height(55.8,0)+0.25,0)
		_check("guest surveys ridge",await _wait_until(func() -> bool: return World.Fieldwork.visited(World.state,who,"east"),4.0))
		player.global_position = Vector3(7.2,0,-8.04)
		await get_tree().create_timer(0.65).timeout
		journal._switch(KEY_C)
		journal._travel.submit.pressed.emit()
		_check("host pays visitor",await _wait_until(func() -> bool: return World.state.facts.get("report:east")==who,4.0))
		journal._switch(0)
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
