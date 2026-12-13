extends Node
## Autoload "Net": Koop über Godots High-Level-Multiplayer (ENet).
## Rollen: OFFLINE (Solo), HOST (Server + lokaler Spieler, peer 1), CLIENT.
## Der Host hält die Welt (World) und die KI; Clients schicken nur Befehle und
## bekommen den Weltzustand als Schnappschuss. Der Absender eines Befehls kommt
## immer aus get_remote_sender_id(), nie vom Client selbst.

signal player_joined(peer_id: int, player_id: String, player_name: String)
signal player_left(peer_id: int)
signal connected_to_host
signal connection_failed
signal work_reply(station: String, line: String)

enum Role { OFFLINE, HOST, CLIENT }

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 4
const MAX_NAME_LENGTH := 20
## Befehle, die ein Client direkt schicken darf (Gespräche laufen ab B1 über eigene Befehle)
const CLIENT_COMMANDS: Array[String] = ["give", "use", "check_scales", "work", "draw_water", "gather"]

var _snapshot_queued := false
var role := Role.OFFLINE
var players := {}  # peer_id -> {"id": player_id, "name": Anzeigename} (nur Host; Client: Kopie der Liste)
var local_name := "Player"


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(func() -> void: _reset(); connection_failed.emit())
	multiplayer.server_disconnected.connect(_host_left)
	World.changed.connect(_broadcast_snapshot)
	World.game_reset.connect(func() -> void: _sessions.clear())


func _host_left() -> void:
	leave()
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path == "res://scenes/main3d.tscn":
		get_tree().change_scene_to_file("res://scenes/menu.tscn")


func is_online() -> bool:
	return role != Role.OFFLINE


## Host oder Solo: hier läuft die Simulation
func is_authority() -> bool:
	return role != Role.CLIENT


func local_player_id() -> String:
	if role == Role.CLIENT:
		return player_id_of(multiplayer.get_unique_id())
	return World.LOCAL_PLAYER_ID


static func player_id_of(peer_id: int) -> String:
	return World.LOCAL_PLAYER_ID if peer_id == 1 else "peer_%d" % peer_id


func host(port := DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_server(port, MAX_PLAYERS - 1)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	role = Role.HOST
	players = {1: {"id": World.LOCAL_PLAYER_ID, "name": local_name}}
	print("Net: hosting on port %d" % port)
	return OK


func join(address: String, port := DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	role = Role.CLIENT
	# Die Simulation läuft beim Host: Takt und Speichern ausschalten
	World.set_follower(true)
	return OK


func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	_reset()


func _reset() -> void:
	var was_client := role == Role.CLIENT
	role = Role.OFFLINE
	players.clear()
	_sessions.clear()
	_last_talk_msec.clear()
	_transcribing.clear()
	if was_client:
		World.set_follower(false)


## Befehl des lokalen Spielers an die Welt. Solo und Host gehen direkt in World.apply,
## Clients schicken ihn an den Host (der Host prüft ihn).
func send_command(cmd: Dictionary) -> Dictionary:
	if role == Role.CLIENT:
		_rpc_command.rpc_id(1, cmd)
		return {}
	return World.apply(local_player_id(), cmd)


@rpc("any_peer", "reliable")
func _rpc_command(cmd: Dictionary) -> void:
	if role != Role.HOST:
		return
	var name := str(cmd.get("cmd", ""))
	if not CLIENT_COMMANDS.has(name):
		push_warning("Net: command '%s' from peer %d refused" % [name, multiplayer.get_remote_sender_id()])
		return
	if name == "give" and not _valid_give(cmd):
		return
	var peer := multiplayer.get_remote_sender_id()
	if name == "draw_water":
		var players := get_tree().get_first_node_in_group("player_sync")
		var visitor = players.remote_player(peer) if players != null else null
		if visitor == null or visitor.target_position.distance_to(Terrain3D.WELL) > 2.5:
			return
	if name == "work":
		var sync := get_tree().get_first_node_in_group("player_sync")
		var remote = sync.remote_player(peer) if sync != null else null
		var station := str(cmd.get("station", ""))
		var nearby := false
		if remote != null:
			for room in get_tree().get_nodes_in_group("village_rooms"):
				if room.shop == station and room.contains(remote.target_position) and room.in_reach(remote.target_position, 0.45):
					nearby = true
					break
		if not nearby:
			_work_reply.rpc_id(peer, station, "Step closer and try again.")
			return
	var result := World.apply(player_id_of(peer), cmd)
	if name == "work":
		_work_reply.rpc_id(peer, str(cmd.get("station", "")), str(result.get("text", "")))


@rpc("authority", "reliable")
func _work_reply(station: String, line: String) -> void:
	work_reply.emit(station, line)


@rpc("any_peer", "reliable")
func _rpc_hello(display_name: String) -> void:
	if role != Role.HOST:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var clean := display_name.strip_edges().left(MAX_NAME_LENGTH)
	if clean.is_empty():
		clean = "Player %d" % peer_id
	players[peer_id] = {"id": player_id_of(peer_id), "name": clean}
	player_joined.emit(peer_id, player_id_of(peer_id), clean)
	_rpc_players.rpc(players)
	_rpc_snapshot.rpc_id(peer_id, JSON.stringify(World.state.to_dict()))


@rpc("authority", "reliable")
func _rpc_players(list: Dictionary) -> void:
	players = list


@rpc("authority", "reliable")
func _rpc_snapshot(json: String) -> void:
	var parsed: Variant = JSON.parse_string(json)
	if parsed is Dictionary:
		World.apply_snapshot(parsed)


func _broadcast_snapshot() -> void:
	if _snapshot_queued or role != Role.HOST or multiplayer.get_peers().is_empty():
		return
	_snapshot_queued = true  # mehrere Änderungen im selben Frame = ein Versand
	_send_snapshot.call_deferred()


func _send_snapshot() -> void:
	_snapshot_queued = false
	if role != Role.HOST or multiplayer.get_peers().is_empty():
		return
	_rpc_snapshot.rpc(JSON.stringify(World.state.to_dict()))


func _on_connected_to_server() -> void:
	_rpc_hello.rpc_id(1, local_name)
	connected_to_host.emit()


func _on_peer_connected(peer_id: int) -> void:
	print("Net: peer %d connected" % peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if role == Role.HOST:
		var id := player_id_of(peer_id)
		World.state.players.erase(id)
		for npc: String in World.content.npcs:
			_sessions.erase("%d:%s" % [peer_id, npc])
		_last_talk_msec.erase(peer_id)
		_transcribing.erase(peer_id)
		players.erase(peer_id)
		_rpc_players.rpc(players)
	player_left.emit(peer_id)


# --- Gespräche im Koop (B1): Client -> Host (Sitzung läuft beim Host) -> Antwort zurück ---

## Antwort des Hosts auf eine Spielernachricht: {"npc", "say", "fallback", "goes_on", "hostile"}
signal talk_reply(reply: Dictionary)
## Zuruf des Hosts an diesen Client
signal talk_bark(npc: String, line: String)

const MAX_TALK_LENGTH := 400

var _sessions := {}  # "peer_id:npc" -> NpcSession (nur Host)
var _last_talk_msec := {}  # peer_id -> letzte Nachricht, gegen Überflutung
const MIN_TALK_INTERVAL_MSEC := 400
var _profiles := {}  # npc -> NpcProfile


func _session_for(peer_id: int, npc: String) -> NpcSession:
	var key := "%d:%s" % [peer_id, npc]
	if not _sessions.has(key):
		if not _profiles.has(npc):
			# nur bekannte Kennungen: der Name kommt vom Client und landet in einem Dateipfad
			var valid := npc.is_valid_identifier() and FileAccess.file_exists("res://data/npcs/%s.json" % npc)
			if not valid:
				return null
			_profiles[npc] = NpcProfile.load_file("res://data/npcs/%s.json" % npc)
		var profile: NpcProfile = _profiles[npc]
		if profile == null or not profile.has_brain():
			return null
		_sessions[key] = NpcSession.new(profile, player_id_of(peer_id))
	return _sessions[key]


## Client: Gespräch mit einem NPC beginnen (der Host schickt die erste Antwort)
func talk_begin(npc: String) -> void:
	_rpc_talk_begin.rpc_id(1, npc)


func talk_say(npc: String, text: String) -> void:
	_rpc_talk_say.rpc_id(1, npc, text)


func talk_request_bark(npc: String) -> void:
	_rpc_talk_bark.rpc_id(1, npc)


@rpc("any_peer", "reliable")
func _rpc_talk_begin(npc: String) -> void:
	if role != Role.HOST or not players.has(multiplayer.get_remote_sender_id()):
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var session := _session_for(peer_id, npc.left(32))
	if session == null:
		return
	session.begin()
	await _answer(peer_id, session, NpcSession.GREETING)


@rpc("any_peer", "reliable")
func _rpc_talk_say(npc: String, text: String) -> void:
	if role != Role.HOST or not players.has(multiplayer.get_remote_sender_id()):
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if Time.get_ticks_msec() - int(_last_talk_msec.get(peer_id, -10000)) < MIN_TALK_INTERVAL_MSEC:
		return
	_last_talk_msec[peer_id] = Time.get_ticks_msec()
	var session := _session_for(peer_id, npc.left(32))
	if session == null or text.strip_edges().is_empty():
		return
	await _answer(peer_id, session, text.strip_edges().left(MAX_TALK_LENGTH))


func _answer(peer_id: int, session: NpcSession, text: String) -> void:
	var reply: Dictionary = await session.reply_to(text)
	if reply.get("discard", false) or not players.has(peer_id):
		return
	reply["npc"] = session.profile.id
	if players.has(peer_id):
		_rpc_talk_reply.rpc_id(peer_id, reply)
		_speak_to(peer_id, session.profile.voice, str(reply["say"]))
	if text != NpcSession.GREETING and not reply.get("withdrawn", false):
		await session.listen_for_rumor(text)


@rpc("any_peer", "reliable")
func _rpc_talk_bark(npc: String) -> void:
	if role != Role.HOST or not players.has(multiplayer.get_remote_sender_id()):
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var session := _session_for(peer_id, npc.left(32))
	if session == null:
		return
	var line := session.bark()
	if not line.is_empty():
		_rpc_talk_bark_back.rpc_id(peer_id, npc, line)
		_speak_to(peer_id, session.profile.voice, line)


@rpc("authority", "reliable")
func _rpc_talk_reply(reply: Dictionary) -> void:
	talk_reply.emit(reply)


@rpc("authority", "reliable")
func _rpc_talk_bark_back(npc: String, line: String) -> void:
	talk_bark.emit(npc, line)


# --- Sprache im Koop (B1): Aufnahme zum Host, Stimme zurück ---

## Ergebnis der Spracherkennung beim Host: ok mit Text oder Fehlerart ("silent", "too_short", "unavailable")
signal heard(ok: bool, text: String, reason: String)
## Ein gesprochener Satz (WAV) vom Host
signal voice_chunk(wav: PackedByteArray)

const MAX_AUDIO_SECONDS := 20.0
var _transcribing := {}  # peer_id -> true, nur eine Erkennung gleichzeitig pro Spieler


## Client: Aufnahme (16 kHz, Werte -32768..32767) zum Host schicken
func transcribe_remote(samples: PackedInt32Array) -> void:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, clampi(samples[i], -32768, 32767))
	_rpc_transcribe.rpc_id(1, bytes)


@rpc("any_peer", "reliable")
func _rpc_transcribe(bytes: PackedByteArray) -> void:
	if role != Role.HOST:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not players.has(peer_id) or _transcribing.has(peer_id):
		return
	if bytes.size() % 2 != 0 or bytes.size() > int(MAX_AUDIO_SECONDS * SttRequest.SAMPLE_RATE) * 2:
		_rpc_heard.rpc_id(peer_id, false, "", "too_long")
		return
	var request := SttRequest.new()
	request.samples.resize(bytes.size() / 2)
	for i in request.samples.size():
		request.samples[i] = bytes.decode_s16(i * 2)
	request.hint_words = _npc_names()
	_transcribing[peer_id] = true
	var result: SttResult = await AI.speech.transcribe(request)
	_transcribing.erase(peer_id)
	if not players.has(peer_id):
		return
	if result.ok:
		_rpc_heard.rpc_id(peer_id, true, result.text, "")
	else:
		var quiet := result.error in [SttResult.ErrorKind.SILENT, SttResult.ErrorKind.TOO_SHORT]
		_rpc_heard.rpc_id(peer_id, false, "", "not_heard" if quiet else "unavailable")


func _npc_names() -> Array[String]:
	var names: Array[String] = []
	for profile: NpcProfile in _profiles.values():
		if profile != null:
			names.append(profile.display_name)
	return names


@rpc("authority", "reliable")
func _rpc_heard(ok: bool, text: String, reason: String) -> void:
	heard.emit(ok, text, reason)


## Host: Satz für Satz sprechen und zum Spieler schicken (Satz 1 läuft, während Satz 2 entsteht)
func _speak_to(peer_id: int, voice_name: String, text: String) -> void:
	for sentence in TextToSpeech.speech_units(text):
		var request := TtsRequest.new()
		request.text = sentence
		request.voice = voice_name
		var result: TtsResult = await AI.voice.synthesize(request)
		if not result.ok or not players.has(peer_id):
			return
		_rpc_voice.rpc_id(peer_id, result.wav)


@rpc("authority", "reliable")
func _rpc_voice(wav: PackedByteArray) -> void:
	voice_chunk.emit(wav)


## Befehl "give" von einem Client: Typen prüfen, Empfänger muss ein anderer verbundener Spieler sein
func _valid_give(cmd: Dictionary) -> bool:
	if not (cmd.get("to") is String and cmd.get("item") is String and cmd.get("quantity") is int):
		return false
	for entry: Dictionary in players.values():
		if entry["id"] == cmd["to"]:
			return true
	return false
