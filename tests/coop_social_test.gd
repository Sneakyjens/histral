extends "res://tests/coop3d_test.gd"
## Tausch, Gruppe und gemeinsames Bauen, wenn der Host selbst mitspielt. Zwei Prozesse wie coop3d_test, Port 7795:
##   godot --headless --path . --quit-after 6000 res://tests/coop_social_test.tscn -- role=host   (dann role=client)


func _press(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	await get_tree().create_timer(0.3).timeout


func _ready() -> void:
	_role = ServerArgs.value("role", "host")
	await get_tree().process_frame
	World.reset()
	var scene := (load("res://scenes/main3d.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().create_timer(1.0).timeout
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var sync := scene.get_node("PlayerSync") as PlayerSync
	var window := get_tree().get_first_node_in_group("barter_panel") as BarterPanel
	var social := Net.social
	var hosting := _role == "host"
	Net.local_name = "Tom" if hosting else "Anna"
	if hosting:
		Net.host(7795)
	else:
		Net.join("127.0.0.1", 7795)
	player.global_position = Vector3(0, 0.1, 5) if hosting else Vector3(1.8, 0.1, 5)
	_check("both are here", await _wait_until(func() -> bool: return sync.remote_count() == 1, 20.0))
	await get_tree().create_timer(1.0).timeout
	# Anna fragt mit T, Tom sagt mit Y zu
	if hosting:
		_check("the question arrives", await _wait_until(func() -> bool: return social.ask.get("kind", "") == "trade", 8.0))
		await _press(KEY_Y)
	else:
		await _press(KEY_T)
	_check("the trade window opens", await _wait_until(func() -> bool: return window.is_open(), 8.0))
	social.request("offer", {"offer": {"coins": 4 if hosting else 1, "items": {}}})
	_check("both offers show", await _wait_until(func() -> bool: return social.barter.get("theirs", {}).get("coins", 0) == (1 if hosting else 4) and social.barter["mine"]["coins"] == (4 if hosting else 1), 5.0))
	await get_tree().create_timer(1.5).timeout
	social.request("agree", {"rev": social.barter["rev"]})
	_check("the coins changed hands", await _wait_until(func() -> bool: return TradeRules.coins(World.state, World.content, Net.local_player_id()) == (7 if hosting else 13), 6.0))
	_check("the window closes", await _wait_until(func() -> bool: return not window.is_open(), 3.0))
	await get_tree().create_timer(0.5).timeout  # der Hinweis auf Personen erneuert sich alle 0,2 s
	# Tom lädt mit G ein
	if hosting:
		await _press(KEY_G)
	else:
		_check("the invitation arrives", await _wait_until(func() -> bool: return social.ask.get("kind", "") == "party", 8.0))
		await _press(KEY_Y)
	_check("we are a group", await _wait_until(func() -> bool: return social.party.size() == 2, 6.0))
	var text := "Hello from Tom" if hosting else "Hello from Anna"
	Net.chat.submit("/g " + text)
	var other := "Hello from Anna" if hosting else "Hello from Tom"
	_check("group chat works both ways", await _wait_until(func() -> bool: return Net.chat.lines.any(func(l: Dictionary) -> bool: return l["text"] == other), 5.0))
	# Beide legen Holz auf dieselbe Baustelle
	if hosting:
		for id: String in ["p1", Net.players.values().filter(func(p: Dictionary) -> bool: return p["id"] != "p1")[0]["id"]]:
			TradeRules.wallet(World.state, World.content, id)["items"]["wood"] = 2
		World.save()
		World.changed.emit()
	var me := Net.local_player_id()
	_check("firewood is in my bag", await _wait_until(func() -> bool: return TradeRules.count(World.state, World.content, me, "wood") == 2, 5.0))
	Net.send_command({"cmd": "build", "project": "watchfire"})
	await get_tree().create_timer(0.6).timeout
	_check("nothing is built from afar", Projects.entry(World.state, "watchfire")["have"].is_empty())
	player.global_position = Vector3(1.6 if hosting else 3.4, 0.1, 7.6)
	await get_tree().create_timer(1.5).timeout
	for i in 2:
		await _press(KEY_E)
		await get_tree().create_timer(0.4).timeout
	_check("both see the shared work", await _wait_until(func() -> bool: return Projects.entry(World.state, "watchfire")["have"].get("wood", 0) == 4 and Projects.entry(World.state, "watchfire")["by"].size() == 2, 6.0))
	_check("my firewood is used", TradeRules.count(World.state, World.content, me, "wood") == 0)
	await get_tree().create_timer(1.5).timeout
	if not hosting:
		Net.leave()
	else:
		_check("the guest leaves cleanly", await _wait_until(func() -> bool: return Net.players.size() == 1, 10.0))
	print("RESULT[%s]: %d failure(s)" % [_role, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
