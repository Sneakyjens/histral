extends Node
## Bots gegen einen echten Server. Start über: node tools/test_server.cjs
##   phase=play   16 Bots laufen, reden und schummeln; Datenmenge wird gemessen
##   phase=talk   mehrere reden gleichzeitig mit Elda (echtes Modell, nur mit ai=on)
##   phase=return nach dem Neustart: derselbe Charakter kommt zurück
## Jeder Bot hat im selben Prozess eine eigene Verbindung (eigener Zweig mit eigener MultiplayerAPI).

var _failures := 0
var _port := 7801
var _count := 16
var _seconds := 20.0


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _until(done: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await get_tree().process_frame
	return done.call()


class Bot:
	var net: Node
	var sync: Node
	var pos := Vector3.ZERO
	var home := Vector3.ZERO
	var root: Node


func _bot(label: String, key: String) -> Bot:
	var bot := Bot.new()
	bot.root = Node.new()
	bot.root.name = key + "_%d" % Time.get_ticks_usec()
	add_child(bot.root)
	get_tree().set_multiplayer(SceneMultiplayer.new(), bot.root.get_path())
	bot.net = preload("res://tests/bots/bot_net.gd").new()
	bot.net.name = "Net"
	bot.net.local_name = label
	bot.net._identity = PlayerIdentity.load_or_create("user://%s.key" % key)
	bot.root.add_child(bot.net)
	var scene := Node3D.new()
	scene.name = "Main3D"
	bot.root.add_child(scene)
	bot.sync = preload("res://tests/bots/bot_sync.gd").new()
	bot.sync.name = "PlayerSync"
	scene.add_child(bot.sync)
	var combat := preload("res://tests/bots/bot_combat.gd").new()
	combat.name = "Combat"
	scene.add_child(combat)
	var residents := preload("res://tests/bots/bot_residents.gd").new()
	residents.name = "Residents"
	scene.add_child(residents)
	return bot


func _enter(label: String, key: String) -> Bot:
	var bot := _bot(label, key)
	bot.net.join("127.0.0.1", _port)
	await _until(func() -> bool: return bot.net.in_valley() or not bot.net.reasons.is_empty(), 15.0)
	if bot.net.in_valley():
		bot.pos = bot.net.welcome["pos"]
		bot.home = bot.pos
	return bot


func _quit_bot(bot: Bot) -> void:
	bot.net.multiplayer.multiplayer_peer.close()


## Geht mit erlaubtem Tempo zu einem Punkt
func _walk(bot: Bot, goal: Vector3) -> void:
	while Vector2(goal.x - bot.pos.x, goal.z - bot.pos.z).length() > 0.3:
		await get_tree().create_timer(0.066).timeout
		bot.pos = bot.pos.move_toward(Vector3(goal.x, bot.pos.y, goal.z), 0.33)
		bot.pos.y = Terrain3D.height(bot.pos.x, bot.pos.z)
		bot.sync.send(bot.pos)


func _ready() -> void:
	var phase := ServerArgs.value("phase", "play")
	_port = int(ServerArgs.value("port", "7801"))
	_count = int(ServerArgs.value("bots", "16"))
	_seconds = float(ServerArgs.value("seconds", "20"))
	await get_tree().process_frame
	if phase == "play":
		await _play()
	elif phase == "talk":
		await _talk()
	else:
		await _return()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _elda() -> Vector3:
	var scene := (load("res://scenes/main3d.tscn") as PackedScene).instantiate()
	var at: Vector3 = scene.get_node("Elda").position
	scene.free()
	return at


func _play() -> void:
	var bots: Array[Bot] = []
	for i in _count:
		bots.append(await _enter("Bot %d" % i, "bot%d" % i))
	_check("%d players enter one valley" % _count, bots.all(func(b: Bot) -> bool: return b.net.in_valley()))
	var ids := {}
	for bot in bots:
		ids[bot.net.welcome.get("id", "")] = true
	_check("each has a lasting character", ids.size() == _count and ids.keys().all(func(id: String) -> bool: return id.begins_with("c_")))
	await _doors(bots)
	var first := bots[0]
	var elda := _elda()
	# Zu weit weg: der Server lässt niemanden über das halbe Tal hinweg reden
	first.net.talk_begin("elda")
	await get_tree().create_timer(1.0).timeout
	_check("no talking across the valley", first.net.replies.is_empty() or first.pos.distance_to(elda) < 6.0)
	await _walk(first, elda + Vector3(2.0, 0, 0))
	first.net.replies.clear()
	first.net.talk_begin("elda")
	_check("Elda answers up close", await _until(func() -> bool: return not first.net.replies.is_empty(), 10.0))
	await _privacy(bots)
	await _cheat(bots)
	await _chatter(bots)
	await _load(bots)
	# Für die zweite Phase: Ort und Beutel festhalten
	var id: String = first.net.welcome["id"]
	await _walk(first, first.pos + Vector3(3.0, 0, 1.0))
	await get_tree().create_timer(9.0).timeout  # Kampf schreibt alle 3 s, gespeichert wird alle 5 s
	var note := FileAccess.open("user://expected.json", FileAccess.WRITE)
	note.store_string(JSON.stringify({"id": id, "pos": [first.pos.x, first.pos.z], "met": first.net.world["encounters"]["elda"][id]}))
	note.close()


## Wie lange wartet man, wenn mehrere zugleich reden?
func _talk() -> void:
	var bots: Array[Bot] = []
	for i in _count:
		bots.append(await _enter("Bot %d" % i, "bot%d" % i))
	var elda := _elda()
	for i in bots.size():
		await _walk(bots[i], elda + Vector3(2.0, 0, i * 0.7 - 1.0))
		bots[i].net.talk_begin("elda")
		await _until(func() -> bool: return bots[i].net.replies.size() == 1, 60.0)
	var waits: Array[int] = []
	for line in ["How is the weather today?", "Have you baked bread this morning?", "What do you think about Bram?"]:
		await get_tree().create_timer(1.0).timeout
		var start := Time.get_ticks_msec()
		var open := {}
		for bot in bots:
			bot.net.replies.clear()
			open[bot] = true
			bot.net.talk_say("elda", line)
		while not open.is_empty() and Time.get_ticks_msec() - start < 30000:
			await get_tree().process_frame
			for bot: Bot in open.keys():
				if not bot.net.replies.is_empty():
					waits.append(Time.get_ticks_msec() - start)
					open.erase(bot)
					print("  %4d ms  fallback=%s  %s" % [waits[-1], bot.net.replies[0].get("fallback"), bot.net.replies[0]["say"]])
		_check("everyone got an answer", open.is_empty())
	waits.sort()
	print("MEASURED talking=%d median_ms=%d longest_ms=%d" % [bots.size(), waits[waits.size() / 2], waits[-1]])


func _doors(bots: Array[Bot]) -> void:
	var full := await _enter("Late", "late")
	_check("a full valley says so", full.net.reasons.any(func(r: String) -> bool: return r.contains("full")))
	var thief := await _enter("Bot 3", "thief")
	_check("a taken name is refused", thief.net.reasons.any(func(r: String) -> bool: return r.contains("name")))
	var old := _bot("Old", "old")
	for link in old.net.multiplayer.connected_to_server.get_connections():
		old.net.multiplayer.connected_to_server.disconnect(link["callable"])
	old.net.multiplayer.connected_to_server.connect(func() -> void: old.net._rpc_hello.rpc_id(1, 1, "Old", old.net._identity.public_pem))
	old.net.join("127.0.0.1", _port)
	_check("another game version is refused", await _until(func() -> bool: return old.net.reasons.any(func(r: String) -> bool: return r.contains("version")), 8.0))
	var forger := _bot("Forger", "forger")
	var real: PlayerIdentity = bots[2].net._identity
	forger.net._identity.public_pem = real.public_pem  # fremder Ausweis, eigene Unterschrift
	forger.net.join("127.0.0.1", _port)
	_check("a stolen public key opens nothing", await _until(func() -> bool: return forger.net.reasons.any(func(r: String) -> bool: return r.contains("verify")), 8.0) and bots[2].net.role == Net.Role.CLIENT)
	# Derselbe Charakter noch einmal: das alte Fenster geht
	var last := bots.size() - 1
	var twin := await _enter("Bot %d" % last, "bot%d" % last)
	_check("a second window takes over the character", twin.net.in_valley() and twin.net.welcome["id"] == bots[last].net.welcome["id"] and not bots[last].net.reasons.is_empty())
	bots[last] = twin
	for guest in [full, thief, old, forger]:
		await _until(func() -> bool: return guest.net.role == Net.Role.OFFLINE, 4.0)
	_check("refused guests are disconnected", [full, thief, old, forger].all(func(b: Bot) -> bool: return b.net.role == Net.Role.OFFLINE))


func _privacy(bots: Array[Bot]) -> void:
	var id: String = bots[0].net.welcome["id"]
	await _until(func() -> bool: return bots[0].net.world["encounters"].get("elda", {}).has(id), 4.0)
	_check("I see that I met Elda", bots[0].net.world["encounters"].get("elda", {}).has(id))
	var other: Dictionary = bots[1].net.world.duplicate(true)
	other["inventory"].erase(id)
	_check("others do not", not JSON.stringify(other).contains(id))


func _cheat(bots: Array[Bot]) -> void:
	var cheat := bots[4]
	var watcher := bots[5]
	var peer: int = cheat.net.multiplayer.get_unique_id()
	cheat.sync.send(cheat.pos)
	watcher.sync.send(watcher.pos)
	await get_tree().create_timer(0.5).timeout
	var before: Vector3 = watcher.sync.seen.get(peer, Vector3.INF)
	for i in 10:
		cheat.sync.send(cheat.pos + Vector3(40, 0, 0))
		await get_tree().create_timer(0.066).timeout
	await get_tree().create_timer(0.3).timeout
	var after: Vector3 = watcher.sync.seen.get(peer, Vector3.INF)
	_check("a teleport is refused and corrected", cheat.sync.corrections > 0 and before.is_finite() and after.distance_to(before) < 0.1)
	var bag := func() -> Dictionary: return cheat.net.world["inventory"].get(cheat.net.welcome["id"], {"coins": 10.0, "items": {}})
	var coins: Dictionary = bag.call().duplicate(true)
	cheat.net._rpc_command.rpc_id(1, {"cmd": "reward", "coins": 999})
	cheat.net._rpc_command.rpc_id(1, {"cmd": "give", "to": watcher.net.welcome["id"], "coins": -5})
	cheat.net._rpc_command.rpc_id(1, {"cmd": "give", "to": watcher.net.welcome["id"], "item": "bread", "quantity": -5})
	# Unsinnige Typen in jedem erlaubten Feld: darf den Server nicht aus dem Tritt bringen
	for junk: Variant in [null, [], {}, -1, 1e30, "x".repeat(3000), Vector3.ZERO]:
		for command: String in Net.CLIENT_COMMANDS:
			cheat.net._rpc_command.rpc_id(1, {"cmd": command, "to": junk, "item": junk, "quantity": junk, "coins": junk, "station": junk, "task": junk, "site": junk, "tree": junk})
			await get_tree().create_timer(0.11).timeout
	cheat.net._rpc_players.rpc_id(1, {})
	for i in 200:
		cheat.net._rpc_command.rpc_id(1, {"cmd": "use", "item": "bread"})
	await get_tree().create_timer(1.0).timeout
	_check("forged commands change nothing", bag.call() == coins and cheat.net.role == Net.Role.CLIENT)


func _chatter(bots: Array[Bot]) -> void:
	var near := bots[6]
	var close := bots[7]
	var far := bots[8]
	await _walk(far, Vector3(-60, 0, far.pos.z))
	near.sync.send(near.pos)
	close.sync.send(close.pos)
	await get_tree().create_timer(0.3).timeout
	near.net.chat.submit("Is anyone here?")
	near.net.chat.submit("/v Hello valley")
	var heard := func(bot: Bot, text: String) -> bool: return bot.net.chat.lines.any(func(l: Dictionary) -> bool: return l["text"] == text and l["name"] == "Bot 6")
	_check("the valley hears a call", await _until(func() -> bool: return heard.call(far, "Hello valley") and heard.call(close, "Hello valley"), 4.0))
	_check("only neighbours hear a quiet word", heard.call(close, "Is anyone here?") and not heard.call(far, "Is anyone here?"))


func _load(bots: Array[Bot]) -> void:
	var state_before := 0
	var pose_before := 0
	for bot in bots:
		state_before += bot.net.received_bytes
		pose_before += bot.sync.bytes
		bot.home = bot.pos
	var began := Time.get_ticks_msec()
	var angle := 0.0
	var talk := 0.0
	while Time.get_ticks_msec() - began < _seconds * 1000.0:
		await get_tree().create_timer(0.066).timeout
		var time := (Time.get_ticks_msec() - began) / 1000.0
		angle = time * 1.2
		for i in bots.size():
			var bot := bots[i]
			var goal := bot.home + Vector3(sin(angle + i), 0, cos(angle + i)) * 3.0
			bot.pos = bot.pos.move_toward(goal, 0.3)
			bot.pos.y = Terrain3D.height(bot.pos.x, bot.pos.z)
			bot.sync.send(bot.pos)
		if time - talk > 2.0:
			talk = time
			bots[0].net.talk_say("elda", "How is the weather today?")
	var seconds := (Time.get_ticks_msec() - began) / 1000.0
	var state_bytes := -state_before
	var pose_bytes := -pose_before
	for bot in bots:
		state_bytes += bot.net.received_bytes
		pose_bytes += bot.sync.bytes
	var each := (state_bytes + pose_bytes) / 1024.0 / seconds / bots.size()
	print("MEASURED players=%d seconds=%.0f state_kb_s=%.2f poses_kb_s=%.2f per player" % [bots.size(), seconds, state_bytes / 1024.0 / seconds / bots.size(), pose_bytes / 1024.0 / seconds / bots.size()])
	_check("each player needs little data (%.1f KB/s)" % each, each < 20.0)
	_check("everyone is still here", bots.all(func(b: Bot) -> bool: return b.net.role == Net.Role.CLIENT))
	_check("honest players are never pulled back", bots.all(func(b: Bot) -> bool: return b == bots[4] or b.sync.corrections == 0))


func _return() -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://expected.json"))
	var bot := await _enter("Bot 0", "bot0")
	_check("the character is back after a server crash", bot.net.in_valley() and bot.net.welcome["id"] == expected["id"])
	if not bot.net.in_valley():
		return
	var off := Vector2(bot.pos.x - expected["pos"][0], bot.pos.z - expected["pos"][1]).length()
	_check("at the same spot (%.2f m off)" % off, off < 0.5)
	_check("Elda still knows the visit", bot.net.world["encounters"].get("elda", {}).get(expected["id"], {}) == expected["met"])
