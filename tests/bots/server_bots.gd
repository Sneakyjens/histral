extends Node
## Bots gegen einen echten Server. Start über: node tools/test_server.cjs
##   phase=play   16 Bots laufen, reden und schummeln; Datenmenge wird gemessen
##   phase=talk   mehrere reden gleichzeitig mit Elda (echtes Modell, nur mit ai=on)
##   phase=voice  dasselbe mit Spracherkennung und Stimmen (ai=on voice=on)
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
	elif phase == "voice":
		await _voices()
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
	await _deal(bots)
	await _together(bots)
	await _skills(bots)
	await _shared_work(bots[14])
	await _winter(bots)
	await _load(bots)
	# Für die zweite Phase: Ort und Beutel festhalten
	var id: String = first.net.welcome["id"]
	await _walk(first, first.pos + Vector3(3.0, 0, 1.0))
	# Gesagtes erreicht den Client erst mit dem nächsten Takt
	_check("the talk is on record", await _until(func() -> bool: return not first.net.world["encounters"]["elda"][id]["last_said"].is_empty(), 25.0))
	await get_tree().create_timer(9.0).timeout  # Kampf schreibt alle 3 s, gespeichert wird alle 5 s
	var note := FileAccess.open("user://expected.json", FileAccess.WRITE)
	note.store_string(JSON.stringify({"id": id, "pos": [first.pos.x, first.pos.z], "met": first.net.world["encounters"]["elda"][id]}))
	note.close()


## Wie lange dauert es vom Loslassen der Sprechtaste bis zum ersten hörbaren Satz?
## Als Aufnahme dient Eldas eigene Begrüßung, danach folgt eine feste Frage.
func _voices() -> void:
	var setting := OS.get_environment("HISTRAL_TEST_SPEAKERS")
	var speakers := _count if setting.is_empty() else clampi(int(setting), 1, _count)
	var all: Array[Bot] = []
	for i in _count:
		all.append(await _enter("Bot %d" % i, "bot%d" % i))
	_check("everyone joined", all.all(func(b: Bot) -> bool: return b.net.in_valley()))
	var elda := _elda()
	var marks := []  # je Sprecher: Zeitpunkte der laufenden Runde
	var speech := []
	for i in speakers:
		var bot := all[i]
		marks.append({})
		var mark: Dictionary = marks[i]
		bot.net.heard.connect(func(ok: bool, _text: String, _why: String) -> void:
			mark["ok"] = ok
			mark["heard"] = Time.get_ticks_msec())
		bot.net.voice_chunk.connect(func(wav: PackedByteArray, first: bool) -> void:
			var piece := WavStream.from_bytes(wav)
			if first:
				mark["pcm"] = PackedByteArray()
				mark.erase("voice")
			if not mark.has("pcm"):
				return  # Rest der vorigen Antwort
			mark["pcm"].append_array(piece.data)
			mark["rate"] = piece.mix_rate
			mark["last"] = Time.get_ticks_msec()
			# Hörbar wird es, sobald der Spieler genug Vorlauf hat (SpeechPlayer)
			if not mark.has("voice") and mark["pcm"].size() >= int(SpeechPlayer.LEAD_SECONDS * piece.mix_rate) * 2:
				mark["voice"] = Time.get_ticks_msec())
		await _walk(bot, elda + Vector3(2.0, 0, i * 0.7 - 1.0))
		bot.net.talk_begin("elda")
		# Der erste Lauf wartet auf das Aufwärmen aller Dienste
		if not await _until(func() -> bool: return mark.has("last") and Time.get_ticks_msec() - int(mark["last"]) > 1500, 100.0):
			_check("Elda can be heard", false)
			return
		speech.append(_as_recording(WavEncoder.with_head(mark["pcm"], mark["rate"])))
	# Die Spracherkennung braucht nach dem Start einmal lange, das zählt nicht zur Antwortzeit
	var warming := Time.get_ticks_msec()
	marks[0].clear()
	all[0].net.transcribe_remote(speech[0])
	_check("speech recognition is ready", await _until(func() -> bool: return marks[0].has("heard"), 90.0))
	print("MEASURED speech_warm_up_ms=%d" % (Time.get_ticks_msec() - warming))
	await get_tree().create_timer(4.0).timeout
	var stages := {"heard": [], "text": [], "voice": []}
	var fallbacks := 0
	for line in ["How is the weather today?", "Have you baked bread this morning?", "What do you think about Bram?"]:
		var start := Time.get_ticks_msec()
		for i in speakers:
			marks[i].clear()
			all[i].net.replies.clear()
			all[i].net.transcribe_remote(speech[i])
		var asked := {}
		var text_at := {}
		await _until(func() -> bool:
			for i in speakers:
				if marks[i].has("heard") and not asked.has(i):
					asked[i] = true
					marks[i].erase("voice")
					marks[i].erase("pcm")
					all[i].net.talk_say("elda", line)
				if not text_at.has(i) and not all[i].net.replies.is_empty():
					text_at[i] = Time.get_ticks_msec()
			return text_at.size() == speakers and marks.all(func(m: Dictionary) -> bool: return m.has("voice")), 40.0)
		for i in speakers:
			var whole: bool = marks[i].get("ok", false) and text_at.has(i) and marks[i].has("voice")
			_check("bot %d was heard, answered and spoken to" % i, whole)
			if not whole:
				continue
			fallbacks += int(all[i].net.replies[0].get("fallback", true))
			for part: Array in [["heard", marks[i]["heard"]], ["text", text_at[i]], ["voice", marks[i]["voice"]]]:
				stages[part[0]].append(int(part[1]) - start)
			print("  %4d ms  heard %d, text %d" % [marks[i]["voice"] - start, marks[i]["heard"] - start, text_at[i] - start])
		await get_tree().create_timer(3.0).timeout
	_check("all replies from the model", fallbacks == 0)
	for part: String in stages:
		var times: Array = stages[part]
		times.sort()
		if not times.is_empty():
			print("MEASURED talking=%d until_%s median_ms=%d longest_ms=%d" % [speakers, part, times[times.size() / 2], times[-1]])


## WAV vom Server in das Format einer Mikrofonaufnahme (16 kHz, Mono)
func _as_recording(wav: PackedByteArray) -> PackedInt32Array:
	var stream := WavStream.from_bytes(wav)
	var out := PackedInt32Array()
	if stream == null:
		return out
	var count := stream.data.size() / 2
	for i in mini(16000 * 5, int(count * 16000.0 / stream.mix_rate)):
		out.append(stream.data.decode_s16(int(i * stream.mix_rate / 16000.0) * 2))
	return out


## Wie lange wartet man, wenn mehrere zugleich reden?
func _talk() -> void:
	# M7: Weitere Spieler bleiben im Tal, während nur ein Teil mit Elda spricht.
	var connected: Array[Bot] = []
	var setting := OS.get_environment("HISTRAL_TEST_SPEAKERS")
	var speakers := _count if setting.is_empty() else int(setting)
	if speakers < 1 or speakers > _count:
		_check("valid number of speakers", false)
		return
	for i in _count:
		connected.append(await _enter("Bot %d" % i, "bot%d" % i))
	if not connected.all(func(b: Bot) -> bool: return b.net.in_valley()):
		_check("everyone joined before the conversation", false)
		return
	var bots := connected.slice(0, speakers)
	var fallbacks := 0
	var elda := _elda()
	for i in bots.size():
		await _walk(bots[i], elda + Vector3(2.0, 0, i * 0.7 - 1.0))
		bots[i].net.talk_begin("elda")
		if not await _until(func() -> bool: return bots[i].net.replies.size() == 1, 60.0):
			_check("speaker got a greeting", false)
			return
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
					fallbacks += int(bot.net.replies[0].get("fallback", true))
					open.erase(bot)
					print("  %4d ms  fallback=%s  %s" % [waits[-1], bot.net.replies[0].get("fallback"), bot.net.replies[0]["say"]])
		_check("everyone got an answer", open.is_empty())
	_check("%d stay connected" % connected.size(), connected.all(func(b: Bot) -> bool:
		return b.net.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED))
	_check("all timed replies from the model", fallbacks == 0 and waits.size() == speakers * 3)
	if waits.is_empty():
		return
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


## Taschen beider zusammen: bei jedem Tausch und jedem Abbruch gleich
func _goods(bots: Array) -> Dictionary:
	var sum := {"coins": 0}
	for bot: Bot in bots:
		var bag: Dictionary = bot.net.world["inventory"].get(bot.net.welcome["id"], {"coins": 10, "items": {}})
		sum["coins"] += int(bag["coins"])
		for item: String in bag["items"]:
			sum[item] = int(sum.get(item, 0)) + int(bag["items"][item])
	return sum


func _coins(bot: Bot) -> int:
	return _goods([bot])["coins"]


func _open_trade(a: Bot, b: Bot) -> bool:
	a.net.social.request("ask", {"kind": "trade", "to": b.net.welcome["id"]})
	if not await _until(func() -> bool: return not b.net.social.ask.is_empty(), 3.0):
		return false
	b.net.social.request("answer", {"yes": true})
	return await _until(func() -> bool: return not a.net.social.barter.is_empty() and not b.net.social.barter.is_empty(), 3.0)


func _put(bot: Bot, other: Bot, coins: int) -> void:
	bot.net.social.request("offer", {"offer": {"coins": coins, "items": {}}})
	await _until(func() -> bool: return other.net.social.barter.get("theirs", {}).get("coins", -1) == coins, 3.0)


func _deal(bots: Array[Bot]) -> void:
	var a := bots[9]
	var b := bots[10]
	var far := bots[8]
	a.sync.send(a.pos)
	b.sync.send(b.pos)
	await get_tree().create_timer(0.3).timeout
	far.net.social.request("ask", {"kind": "trade", "to": a.net.welcome["id"]})
	await get_tree().create_timer(0.5).timeout
	_check("no trade across the valley", a.net.social.ask.is_empty())
	var before := _goods([a, b])
	_check("two players open a trade", await _open_trade(a, b))
	await _put(a, b, 4)
	await _put(b, a, 1)
	await get_tree().create_timer(1.2).timeout
	var seen: int = b.net.social.barter["rev"]
	a.net.social.request("agree", {"rev": seen})
	await _until(func() -> bool: return b.net.social.barter["they_agree"], 3.0)
	# Betrug: Angebot senken und im selben Augenblick auf die alte Zusage hoffen
	a.net.social.request("offer", {"offer": {"coins": 0, "items": {}}})
	b.net.social.request("agree", {"rev": seen})
	await get_tree().create_timer(1.5).timeout
	_check("a last moment switch does not go through", _coins(a) == 10 and _coins(b) == 10 and not b.net.social.barter.get("i_agree", true))
	await _put(a, b, 4)
	await get_tree().create_timer(1.2).timeout
	for bot: Bot in [a, b]:
		bot.net.social.request("agree", {"rev": bot.net.social.barter["rev"]})
	_check("an honest trade is booked", await _until(func() -> bool: return _coins(a) == 7 and _coins(b) == 13, 4.0) and a.net.social.barter.is_empty())
	_check("nothing appears or vanishes", _goods([a, b]) == before)
	for junk: Variant in [null, [], "x", -3, 1e20, {"coins": "9"}]:
		for action in ["ask", "answer", "offer", "agree", "stop", "remove", "nonsense"]:
			a.net.social.request(action, {"kind": junk, "to": junk, "yes": junk, "offer": junk, "rev": junk, "id": junk})
			await get_tree().create_timer(0.11).timeout
	_check("junk requests change nothing", _goods([a, b]) == before and a.net.social.barter.is_empty())
	# Weglaufen und Trennen mitten im Tausch
	_check("a second trade opens", await _open_trade(a, b))
	await _put(a, b, 7)
	var spot := a.pos
	await _walk(a, a.pos + Vector3(-13, 0, 0))
	_check("walking off ends the trade", await _until(func() -> bool: return b.net.social.barter.is_empty(), 3.0))
	await _walk(a, spot)
	await get_tree().create_timer(1.0).timeout
	_check("a third trade opens", await _open_trade(a, b))
	await _put(a, b, 7)
	_quit_bot(a)
	_check("a lost connection ends the trade", await _until(func() -> bool: return b.net.social.barter.is_empty(), 12.0))
	bots[9] = await _enter("Bot 9", "bot9")
	_check("both still own what is theirs", _coins(bots[9]) == 7 and _coins(b) == 13)


func _together(bots: Array[Bot]) -> void:
	var a := bots[11]
	var b := bots[12]
	var far := bots[8]
	for other: Bot in [b, far]:
		a.net.social.request("ask", {"kind": "party", "to": other.net.welcome["id"]})
		await _until(func() -> bool: return not other.net.social.ask.is_empty(), 3.0)
		other.net.social.request("answer", {"yes": true})
		await _until(func() -> bool: return other.net.social.party.size() > 1, 3.0)
	_check("three form a group", await _until(func() -> bool: return a.net.social.party.size() == 3 and far.net.social.party.size() == 3, 3.0))
	var entry: Array = a.net.social.party.filter(func(m: Dictionary) -> bool: return m["id"] == far.net.welcome["id"])
	_check("friends are found beyond sight", entry.size() == 1 and entry[0]["pos"].distance_to(far.pos) < 1.0 and int(entry[0].get("hp", 0)) > 0)
	a.net.chat.submit("/g Meet at the well")
	var heard := func(bot: Bot) -> bool: return bot.net.chat.lines.any(func(l: Dictionary) -> bool: return l["text"] == "Meet at the well")
	_check("group chat reaches the group only", await _until(func() -> bool: return heard.call(far) and heard.call(b), 3.0) and not heard.call(bots[13]))
	b.net.social.request("remove", {"id": far.net.welcome["id"]})
	await get_tree().create_timer(0.5).timeout
	_check("only the leader removes", far.net.social.party.size() == 3)
	b.net.social.request("leave")
	_check("leaving works", await _until(func() -> bool: return b.net.social.party.is_empty() and a.net.social.party.size() == 2, 3.0))


## Können zählt der Server. Ein Spaziergang lehrt etwas, Behauptungen nicht.
func _skills(bots: Array[Bot]) -> void:
	var a := bots[13]
	var id: String = a.net.welcome["id"]
	var level := func(bot: Bot) -> int: return Skills.xp(WorldState.from_dict(bot.net.world), World.content, id, "exploring")
	var before: int = level.call(a)
	a.net._rpc_command.rpc_id(1, {"cmd": "explore", "cell": [9, 9]})
	a.net._rpc_command.rpc_id(1, {"cmd": "tend", "to": 7, "heal": 999})
	await get_tree().create_timer(1.0).timeout
	_check("claimed skill and missing herbs do nothing", level.call(a) == before and a.net.in_valley())
	var home := a.pos
	await _walk(a, Vector3(0, 0, 26) if absf(a.pos.x) < 10.0 else Vector3(a.pos.x * 1.6, 0, a.pos.z * 1.6))
	_check("walking out teaches the way", await _until(func() -> bool: return level.call(a) > before, 4.0))
	_check("others do not see it", level.call(bots[1]) == 0)
	await _walk(a, home)


## Echter Weg: Zweige im Wald sammeln, zur Baustelle tragen, einbauen
func _shared_work(bot: Bot) -> void:
	var state := WorldState.from_dict(bot.net.world)
	bot.net._rpc_command.rpc_id(1, {"cmd": "build", "project": "watchfire"})
	bot.net._rpc_command.rpc_id(1, {"cmd": "build", "project": 7, "item": "iron_sword"})
	var tree := World.Firewood.nearest(state, 36, bot.pos)
	var spot := World.Firewood.spot(tree)
	await _walk(bot, Vector3(spot.x, 0, spot.y))
	bot.net._rpc_command.rpc_id(1, {"cmd": "gather", "tree": tree["id"]})
	var wood := func() -> int: return int(bot.net.world["inventory"].get(bot.net.welcome["id"], {}).get("items", {}).get("wood", 0))
	_check("a bot gathers firewood", await _until(func() -> bool: return wood.call() > 0, 4.0))
	_check("no wood, no building", not bot.net.world["projects"].has("watchfire"))
	await _walk(bot, Vector3(2.5, 0, 7.4))
	bot.net._rpc_command.rpc_id(1, {"cmd": "build", "project": "watchfire"})
	_check("and adds it to the watch fire", await _until(func() -> bool: return bot.net.world["projects"].get("watchfire", {}).get("have", {}).get("wood", 0) == 1, 4.0))


## Der Winter kommt nur durch den Betreiber (test_server.cjs legt die Datei an), Gaben nur am Baum
func _winter(bots: Array[Bot]) -> void:
	var bot := bots[12]
	var me: String = bot.net.welcome["id"]
	bot.net._rpc_command.rpc_id(1, {"cmd": "start_winter"})
	bot.net._rpc_command.rpc_id(1, {"cmd": "winter_gift"})
	var spot := World.Firewood.spot(World.Firewood.nearest(WorldState.from_dict(bot.net.world), 36, bot.pos))
	await _walk(bot, Vector3(spot.x, 0, spot.y))
	bot.net._rpc_command.rpc_id(1, {"cmd": "gather", "tree": World.Firewood.nearest(WorldState.from_dict(bot.net.world), 36, bot.pos)["id"]})
	var wood := func() -> int: return int(bot.net.world["inventory"].get(me, {}).get("items", {}).get("wood", 0))
	_check("firewood for the winter", await _until(func() -> bool: return wood.call() > 0, 4.0))
	_check("no player can call the winter", bot.net.world["winter"].is_empty())
	print("WINTER PLEASE")
	_check("the server announces it", await _until(func() -> bool: return not bot.net.world["winter"].is_empty(), 12.0))
	if bot.net.world["winter"].is_empty():
		return
	_check("it counts who is here", int(bot.net.world["winter"]["people"]) == mini(bots.size(), 8))
	var before: int = wood.call()
	bot.net._rpc_command.rpc_id(1, {"cmd": "winter_gift"})
	await get_tree().create_timer(1.0).timeout
	_check("no gifts from afar", wood.call() == before and bot.net.world["winter"]["have"].is_empty())
	var tree := Winter.place(World.content)
	await _walk(bot, Vector3(tree.x + 1.5, 0, tree.y))
	bot.net._rpc_command.rpc_id(1, {"cmd": "winter_gift", "item": "blanket"})
	bot.net._rpc_command.rpc_id(1, {"cmd": "winter_gift"})
	_check("one bundle reaches the old tree", await _until(func() -> bool: return bot.net.world["winter"]["have"] == {"wood": 1.0} and wood.call() == before - 1, 4.0))
	var other: Dictionary = bots[1].net.world["winter"]
	_check("others see the name, not the share", await _until(func() -> bool: return bots[1].net.world["winter"]["names"] == ["Bot 12"], 4.0) and other["gave"].is_empty() and other["counted"].is_empty() and int(bot.net.world["winter"]["gave"][me]) == 1)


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
	_check("the shared work still stands", bot.net.world["projects"].get("watchfire", {}).get("have", {}).get("wood", 0) == 1)
	var winter: Dictionary = bot.net.world["winter"]
	_check("the winter goes on", winter.get("names", []) == ["Bot 12"] and winter["have"] == {"wood": 1.0} and int(winter["people"]) > 0)
	_check("Elda still knows the visit", bot.net.world["encounters"].get("elda", {}).get(expected["id"], {}) == expected["met"])
