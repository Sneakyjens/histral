extends Node
## Autoload "Net": Koop über Godots High-Level-Multiplayer (ENet).
## Rollen: OFFLINE (Solo), HOST (Server + lokaler Spieler, peer 1), CLIENT.
## "dedicated": eigener Server ohne lokalen Spieler, mit strengen Prüfungen und privaten Daten.
## Beitreten: Client nennt Name und öffentlichen Schlüssel, der Host prüft eine Unterschrift.
## Der Host hält die Welt (World) und die KI; Clients schicken nur Befehle und
## bekommen den Weltzustand als Schnappschuss. Der Absender eines Befehls kommt
## immer aus get_remote_sender_id(), nie vom Client selbst.

signal player_joined(peer_id: int, player_id: String, player_name: String)
signal player_left(peer_id: int)
signal connected_to_host
signal connection_failed
## Der Host lehnt den Beitritt ab (Text für den Spieler)
signal refused(reason: String)
signal work_reply(station: String, line: String)

enum Role { OFFLINE, HOST, CLIENT }

const DEFAULT_PORT := 7777
const PROTOCOL := 9  # bei jeder Änderung erhöhen, die alte und neue Versionen unverträglich macht
const LOGIN_SECONDS := 10.0
const SYNC_INTERVAL_MSEC := 100
const SERVER_SYNC_INTERVAL_MSEC := 250
const MAX_STATE_BYTES := 32 * 1024 * 1024
const COMMANDS_PER_SECOND := 10.0
const TALK_RANGE := 6.0  # Server: so nah muss man für ein Gespräch oder eine Übergabe sein
const MAX_PLAYERS := 4
var max_players := MAX_PLAYERS
const MAX_NAME_LENGTH := 20
## Befehle, die ein Client direkt schicken darf (Gespräche laufen ab B1 über eigene Befehle)
const CLIENT_COMMANDS: Array[String] = ["give", "use", "check_scales", "work", "draw_water", "gather", "tend", "build", "winter_gift"]

var dedicated := false
var welcome := {}  # Client: {"id", "pos"} vom Host
var default_spawn := Vector3.ZERO
var sent_bytes := 0  # Weltzustand und Posen, für Lastmessungen
var received_bytes := 0
var chat := Chat.new()  # /root/Net/Chat
var social := Social.new()  # /root/Net/Social
var _identity: PlayerIdentity
var _synced := {}  # peer_id -> true: hat den ganzen Stand, Änderungen passen dazu
var _guests := {}  # peer_id -> {"nonce", "pem", "name", "until"} vor der Prüfung
var _budget := {}  # peer_id -> [Guthaben, msec] gegen Befehlsflut
var _sync := StateSync.new()
var _sync_dirty := false
var _sync_next := 0
var _view := {"common": {}, "own": {}}  # Client: zuletzt empfangener Stand
var role := Role.OFFLINE
var players := {}  # peer_id -> {"id": player_id, "name": Anzeigename} (nur Host; Client: Kopie der Liste)
var local_name := "Player"


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(func() -> void: _reset(); connection_failed.emit())
	multiplayer.server_disconnected.connect(_host_left)
	chat.name = "Chat"
	add_child(chat)
	social.name = "Social"
	add_child(social)
	World.changed.connect(func() -> void: _sync_dirty = true)
	World.game_reset.connect(_clear_talks)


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
		return str(welcome.get("id", player_id_of(multiplayer.get_unique_id())))
	return "" if dedicated else World.LOCAL_PLAYER_ID


## Dauerhafte Kennung des Charakters hinter einer Verbindung. "peer_…" nur, solange sie unbekannt ist.
func player_id_of(peer_id: int) -> String:
	if players.has(peer_id):
		return str(players[peer_id]["id"])
	return World.LOCAL_PLAYER_ID if peer_id == 1 else "peer_%d" % peer_id


func peer_of(player_id: String) -> int:
	for peer_id: int in players:
		if players[peer_id]["id"] == player_id:
			return peer_id
	return 0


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


## Eigener Server: niemand spielt an diesem Rechner mit.
func serve(port := DEFAULT_PORT, seats := 16) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	# Zwei Plätze mehr, damit Abgewiesene den Grund noch erfahren
	var error := peer.create_server(port, clampi(seats, 1, 200) + 2)
	if error != OK:
		return error
	(multiplayer as SceneMultiplayer).server_relay = false  # Clients erreichen einander nur über geprüfte Wege
	multiplayer.multiplayer_peer = peer
	role = Role.HOST
	dedicated = true
	max_players = clampi(seats, 1, 200)
	_sync.private_views = true
	players = {}
	print("Net: valley open on port %d for %d players" % [port, max_players])
	return OK


func join(address: String, port := DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var error := peer.create_client(address, port)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	role = Role.CLIENT
	if _identity == null:
		_identity = PlayerIdentity.load_or_create()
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
	dedicated = false
	(multiplayer as SceneMultiplayer).server_relay = true
	max_players = MAX_PLAYERS
	welcome = {}
	players = {}
	_guests.clear()
	_budget.clear()
	_synced.clear()
	chat.lines.clear()
	social.reset()
	_sync = StateSync.new()
	_view = {"common": {}, "own": {}}
	_clear_talks()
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
	if _lies(local_player_id()):
		return {"ok": false, "reason": "down"}
	return World.apply(local_player_id(), cmd)


## Wer am Boden liegt, kann nichts tun außer warten oder aufgeben
func _lies(player_id: String) -> bool:
	return World.is_down.is_valid() and World.is_down.call(player_id)


@rpc("any_peer", "reliable")
func _rpc_command(cmd: Dictionary) -> void:
	if role != Role.HOST or not _may_act(multiplayer.get_remote_sender_id()):
		return
	if _lies(player_id_of(multiplayer.get_remote_sender_id())):
		return
	var name := str(cmd.get("cmd", ""))
	if not CLIENT_COMMANDS.has(name):
		push_warning("Net: command '%s' from peer %d refused" % [name, multiplayer.get_remote_sender_id()])
		return
	var peer := multiplayer.get_remote_sender_id()
	if name == "give" and not (_valid_give(cmd) and _in_reach(peer, position_of(peer_of(cmd["to"])))):
		return
	if name == "draw_water":
		var avatars := get_tree().get_first_node_in_group("player_sync")
		var visitor = avatars.remote_player(peer) if avatars != null else null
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


# --- Beitritt ---

@rpc("any_peer", "reliable")
func _rpc_hello(protocol: int, display_name: String, pem: String) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if role != Role.HOST or players.has(peer_id) or _guests.has(peer_id) and _guests[peer_id].has("nonce"):
		return
	var known := PlayerIdentity.clean(pem)
	if protocol != PROTOCOL:
		_refuse(peer_id, "This valley runs a different version of the game.")
	elif known.is_empty():
		_refuse(peer_id, "Your character key could not be read.")
	else:
		var nonce := Crypto.new().generate_random_bytes(32)
		_guests[peer_id] = {"nonce": nonce, "pem": known, "name": clean_name(display_name), "until": Time.get_ticks_msec() + int(LOGIN_SECONDS * 1000)}
		_rpc_challenge.rpc_id(peer_id, nonce)


@rpc("authority", "reliable")
func _rpc_challenge(nonce: PackedByteArray) -> void:
	if role == Role.CLIENT and nonce.size() == 32:
		_rpc_prove.rpc_id(1, _identity.sign(nonce))


@rpc("any_peer", "reliable")
func _rpc_prove(signature: PackedByteArray) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if role != Role.HOST or not _guests.get(peer_id, {}).has("nonce"):
		return
	var guest: Dictionary = _guests[peer_id]
	_guests.erase(peer_id)
	if not PlayerIdentity.verify(guest["pem"], guest["nonce"], signature):
		_refuse(peer_id, "This valley could not verify your character.")
		return
	_admit(peer_id, PlayerIdentity.id_of(guest["pem"]), guest["name"])


func _admit(peer_id: int, id: String, wanted: String) -> void:
	var old := peer_of(id)
	var display := _free_name(id, wanted)
	if display.is_empty():
		_refuse(peer_id, "That name is already taken in this valley. Choose another.")
		return
	if old != 0:
		# Derselbe Charakter von einem anderen Fenster: die neue Verbindung gewinnt
		_part(old)
		_refuse(old, "Your character joined from somewhere else.")
	if players.size() >= max_players:
		_refuse(peer_id, "This valley is full right now.")
		return
	players[peer_id] = {"id": id, "name": display}
	var record: Dictionary = World.character_joined(id, display)
	var spawn := default_spawn
	if record.has("pos"):
		spawn = Vector3(record["pos"][0], record["pos"][1], record["pos"][2])
	var info := {"id": id, "name": display}
	if dedicated or record.has("pos"):
		info["pos"] = spawn
	player_joined.emit(peer_id, id, display)
	_push_state()  # alle auf denselben Stand bringen, dann dem Neuen das Ganze schicken
	_rpc_welcome.rpc_id(peer_id, info)
	_send_players()
	var whole := _sync.full(id)
	_send_state(peer_id, true, JSON.stringify(whole["common"]), JSON.stringify(whole["own"]))
	_synced[peer_id] = true
	chat.announce("%s entered the valley." % display)
	social.joined(id)
	print("Net: %s joined (%d/%d)" % [display, players.size(), max_players])


@rpc("authority", "reliable")
func _rpc_welcome(info: Dictionary) -> void:
	welcome = info
	if info.get("pos") is Vector3:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		if player != null:
			player.global_position = info["pos"]
	connected_to_host.emit()


func _refuse(peer_id: int, reason: String) -> void:
	_guests[peer_id] = {"until": Time.get_ticks_msec() + 1000}  # erst die Nachricht, dann trennen
	if reachable(peer_id):
		_rpc_refused.rpc_id(peer_id, reason)


@rpc("authority", "reliable")
func _rpc_refused(reason: String) -> void:
	last_refusal = reason
	refused.emit(reason)


var last_refusal := ""  # für das Menü, falls die Spielszene schon lief


## Nur Buchstaben, Ziffern und einfache Trenner. So kann ein Name nichts vortäuschen oder die Anzeige zerreißen.
static func clean_name(text: String) -> String:
	var clean := RegEx.create_from_string("[^\\p{L}0-9 '\\-]").sub(text, "", true)
	return RegEx.create_from_string(" {2,}").sub(clean, " ", true).strip_edges().left(MAX_NAME_LENGTH).strip_edges()


## Auf dem Server gehört ein Name seinem ersten Träger, auch wenn der gerade nicht da ist.
## Unter Freunden wird nur durchgezählt. Leer = vergeben.
func _free_name(id: String, wanted: String) -> String:
	var base := wanted if not wanted.is_empty() else "Traveller"
	var taken := []
	for npc: String in World.content.npcs:
		taken.append_array(World.content.spoken_names(npc))
	for other: String in World.state.roster:
		if other != id:
			taken.append(str(World.state.roster[other]["name"]).to_lower())
	for entry: Dictionary in players.values():
		if entry["id"] != id:
			taken.append(str(entry["name"]).to_lower())
	if not base.to_lower() in taken:
		return base
	if dedicated and not wanted.is_empty():
		return ""
	var number := 2
	while "%s %d" % [base.to_lower(), number] in taken:
		number += 1
	return "%s %d" % [base, number]


## Genug Guthaben für einen Befehl? Fremde ohne Beitritt dürfen gar nichts.
func _may_act(peer_id: int) -> bool:
	if not players.has(peer_id):
		return false
	var now := Time.get_ticks_msec()
	var entry: Array = _budget.get(peer_id, [COMMANDS_PER_SECOND * 2.0, now])
	var left := minf(COMMANDS_PER_SECOND * 2.0, float(entry[0]) + (now - int(entry[1])) * 0.001 * COMMANDS_PER_SECOND)
	_budget[peer_id] = [maxf(left - 1.0, 0.0), now]
	return left >= 1.0


func position_of(peer_id: int) -> Vector3:
	if peer_id == 1:
		var player := get_tree().get_first_node_in_group("player") as Node3D
		return player.global_position if player != null else Vector3.INF
	var avatars := get_tree().get_first_node_in_group("player_sync")
	var visitor = avatars.remote_player(peer_id) if avatars != null else null
	return visitor.target_position if visitor != null else Vector3.INF


## Nur der Server ist streng. Unter Freunden zählt die Entfernung nicht.
func _in_reach(peer_id: int, spot: Vector3) -> bool:
	return not dedicated or spot.is_finite() and position_of(peer_id).distance_to(spot) < TALK_RANGE


## Wer liegt oder zu weit weg ist, bekommt keine Antwort mehr
func _can_hear(peer_id: int, npc: String) -> bool:
	return players.has(peer_id) and not _lies(player_id_of(peer_id)) and _near_villager(peer_id, npc)


func _near_villager(peer_id: int, npc: String) -> bool:
	if not dedicated:
		return true
	for villager in get_tree().get_nodes_in_group("npcs"):
		if villager is Node3D and villager.has_method("npc_id") and villager.npc_id() == npc:
			return _in_reach(peer_id, villager.global_position)
	return false


func _send_players() -> void:
	for peer_id in guests():
		_rpc_players.rpc_id(peer_id, players)


## Zugelassene Mitspieler an anderen Rechnern. Rundrufe gehen nur an sie, nie an ungeprüfte Verbindungen.
func guests() -> Array[int]:
	var found: Array[int] = []
	for peer_id: int in players:
		if reachable(peer_id):
			found.append(peer_id)
	return found


## Falsch für den eigenen Rechner und für Verbindungen, die gerade abreißen
func reachable(peer_id: int) -> bool:
	var link := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer_id == 1 or link == null or not peer_id in multiplayer.get_peers():
		return false
	var peer := link.get_peer(peer_id)
	return peer != null and peer.get_state() == ENetPacketPeer.STATE_CONNECTED


@rpc("authority", "reliable")
func _rpc_players(list: Dictionary) -> void:
	players = list


# --- Weltzustand: einmal ganz, danach nur Änderungen (StateSync) ---

func _process(_delta: float) -> void:
	if role != Role.HOST:
		return
	var now := Time.get_ticks_msec()
	for peer_id: int in _guests.keys():
		if now > int(_guests[peer_id]["until"]):
			_guests.erase(peer_id)
			if peer_id in multiplayer.get_peers():
				multiplayer.multiplayer_peer.disconnect_peer(peer_id)
	_voices.expire()
	if _sync_dirty and now >= _sync_next:
		_push_state()


func _push_state() -> void:
	_sync_dirty = false
	_sync_next = Time.get_ticks_msec() + (SERVER_SYNC_INTERVAL_MSEC if dedicated else SYNC_INTERVAL_MSEC)
	var ids := []
	for peer_id: int in players:
		if peer_id != 1:
			ids.append(players[peer_id]["id"])
	if ids.is_empty():
		return
	var change := _sync.step(World.state, ids)
	var common := JSON.stringify(change["common"])
	for peer_id: int in players:
		if not _synced.has(peer_id) or not reachable(peer_id):
			continue
		var own: Dictionary = change["own"][players[peer_id]["id"]]
		if not change["common"].is_empty() or not own.is_empty():
			_send_state(peer_id, false, common, JSON.stringify(own))


func _send_state(peer_id: int, whole: bool, common: String, own: String) -> void:
	var raw := ('{"common":%s,"own":%s}' % [common, own]).to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	sent_bytes += packed.size()
	_rpc_state_change.rpc_id(peer_id, whole, raw.size(), packed)


@rpc("authority", "reliable")
func _rpc_state_change(whole: bool, size: int, packed: PackedByteArray) -> void:
	if size <= 0 or size > MAX_STATE_BYTES:
		return
	var parsed: Variant = JSON.parse_string(packed.decompress(size, FileAccess.COMPRESSION_ZSTD).get_string_from_utf8())
	if not parsed is Dictionary:
		return
	if whole:
		_view = {"common": {}, "own": {}}
	StateSync.patch(_view["common"], parsed["common"])
	StateSync.patch(_view["own"], parsed["own"])
	received_bytes += packed.size()
	_show_state(StateSync.join(_view["common"], _view["own"]))


func _show_state(data: Dictionary) -> void:
	World.apply_snapshot(data)


func _on_connected_to_server() -> void:
	_rpc_hello.rpc_id(1, PROTOCOL, local_name, _identity.public_pem)


func _on_peer_connected(peer_id: int) -> void:
	print("Net: peer %d connected" % peer_id)
	if role == Role.HOST:
		_guests[peer_id] = {"until": Time.get_ticks_msec() + int(LOGIN_SECONDS * 1000)}


func _on_peer_disconnected(peer_id: int) -> void:
	_guests.erase(peer_id)
	if role == Role.HOST:
		if players.has(peer_id):
			_part(peer_id)
	else:
		player_left.emit(peer_id)


## Ein Spieler geht. Sein Charakter bleibt im Tal gespeichert.
func _part(peer_id: int) -> void:
	player_left.emit(peer_id)  # der Kampf schreibt noch Ort und Leben auf, dafür braucht er die Kennung
	World.character_left(player_id_of(peer_id))
	social.left(player_id_of(peer_id))
	var display := str(players[peer_id]["name"])
	_forget_talk(peer_id)
	for npc: String in World.content.npcs:
		_sessions.erase("%d:%s" % [peer_id, npc])
	_last_talk_msec.erase(peer_id)
	_transcribing.erase(peer_id)
	_budget.erase(peer_id)
	_synced.erase(peer_id)
	chat.forget(peer_id)
	players.erase(peer_id)
	_send_players()
	chat.announce("%s left the valley." % display)


# --- Gespräche im Koop (B1): Client -> Host (Sitzung läuft beim Host) -> Antwort zurück ---

## Antwort des Hosts auf eine Spielernachricht: {"npc", "say", "fallback", "goes_on", "hostile"}
signal talk_reply(reply: Dictionary)
## Zuruf des Hosts an diesen Client
signal talk_bark(npc: String, line: String)

const MAX_TALK_LENGTH := 400

var _sessions := {}  # "peer_id:npc" -> NpcSession (nur Host)
var _last_talk_msec := {}  # peer_id -> letzte Nachricht, gegen Überflutung
const MIN_TALK_INTERVAL_MSEC := 400
const VoiceQueue := preload("res://scripts/ai/service_queue.gd")
var _voices := VoiceQueue.new()
var _speakers := {}
var _answering := {}

func _forget_talk(peer_id: int) -> void:
	_speakers.erase(peer_id)
	_answering.erase(peer_id)
	for key: String in _sessions:
		if key.begins_with(str(peer_id) + ":"):
			_sessions[key].cancel()

func _clear_talks() -> void:
	for session: NpcSession in _sessions.values():
		session.cancel()
	_sessions.clear()
	_speakers.clear()
	_answering.clear()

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
		_sessions[key].in_reach = _can_hear.bind(peer_id, npc)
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
	if session == null or not _may_act(peer_id) or _lies(player_id_of(peer_id)) or not _near_villager(peer_id, npc):
		return
	if _answering.has(peer_id):
		_answering[peer_id].session.cancel()
	session.begin()
	await _answer(peer_id, session, NpcSession.GREETING)


@rpc("any_peer", "reliable")
func _rpc_talk_say(npc: String, text: String) -> void:
	if role != Role.HOST or not players.has(multiplayer.get_remote_sender_id()):
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if _answering.has(peer_id) or not _may_act(peer_id):
		return
	if Time.get_ticks_msec() - int(_last_talk_msec.get(peer_id, -10000)) < MIN_TALK_INTERVAL_MSEC:
		return
	_last_talk_msec[peer_id] = Time.get_ticks_msec()
	var session := _session_for(peer_id, npc.left(32))
	if session == null or text.strip_edges().is_empty() or _lies(player_id_of(peer_id)) or not _near_villager(peer_id, npc):
		return
	await _answer(peer_id, session, text.strip_edges().left(MAX_TALK_LENGTH))


func _answer(peer_id: int, session: NpcSession, text: String) -> void:
	_speakers.erase(peer_id)
	var turn := {"session": session}
	_answering[peer_id] = turn
	var reply: Dictionary = await session.reply_to(text)
	if not is_same(_answering.get(peer_id), turn):
		return
	_answering.erase(peer_id)
	if not players.has(peer_id):
		return
	if reply.get("discard", false):
		_rpc_talk_reply.rpc_id(peer_id, {"npc":session.profile.id, "say":"I can’t hear you from here.", "goes_on":false, "hostile":false, "fallback":true})
		return
	reply["npc"] = session.profile.id
	_rpc_talk_reply.rpc_id(peer_id, reply)
	_speak_to(peer_id, session.profile.voice, str(reply["say"]))
	if text != NpcSession.GREETING and not reply.get("withdrawn", false) and not reply.get("busy", false):
		await session.listen_for_rumor(text)


@rpc("any_peer", "reliable")
func _rpc_talk_bark(npc: String) -> void:
	if role != Role.HOST or not players.has(multiplayer.get_remote_sender_id()):
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var session := _session_for(peer_id, npc.left(32))
	if session == null or not _may_act(peer_id) or _lies(player_id_of(peer_id)) or not _near_villager(peer_id, npc):
		return
	if _answering.has(peer_id) or _speakers.has(peer_id):
		return
	var line := session.bark()
	if not line.is_empty():
		_rpc_talk_bark_back.rpc_id(peer_id, npc, line)
		_speak_to(peer_id, session.profile.voice, line, VoiceQueue.Lane.BARK)


@rpc("authority", "reliable")
func _rpc_talk_reply(reply: Dictionary) -> void:
	talk_reply.emit(reply)


@rpc("authority", "reliable")
func _rpc_talk_bark_back(npc: String, line: String) -> void:
	talk_bark.emit(npc, line)


# --- Sprache im Koop (B1): Aufnahme zum Host, Stimme zurück ---

## Ergebnis der Spracherkennung beim Host: ok mit Text oder Fehlerart ("silent", "too_short", "unavailable")
signal heard(ok: bool, text: String, reason: String)
## Ein Stück Stimme (WAV) vom Host. first: Hier beginnt eine neue Antwort.
signal voice_chunk(wav: PackedByteArray, first: bool)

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


## Host: Satz für Satz sprechen. Der Ton geht stückweise zum Spieler, schon während er entsteht.
func _speaking(peer_id: int, token: RefCounted) -> bool:
	return players.has(peer_id) and _speakers.get(peer_id) == token

func _speak_to(peer_id: int, voice_name: String, text: String, lane := VoiceQueue.Lane.REPLY) -> void:
	var token := RefCounted.new()
	_speakers[peer_id] = token
	var begun := [false]
	var send := func(piece: PackedByteArray) -> void:
		if _speaking(peer_id, token):
			_rpc_voice.rpc_id(peer_id, piece, not begun[0])
			begun[0] = true
	for sentence in TextToSpeech.speech_units(text):
		var request := TtsRequest.new()
		request.text = sentence
		request.voice = voice_name
		request.on_piece = send
		var job := await _voices.acquire(player_id_of(peer_id), lane, _speaking.bind(peer_id, token))
		if job.started < 0:
			break
		var result: TtsResult = await AI.voice.synthesize(request)
		_voices.release(job)
		if not result.ok or not _speaking(peer_id, token):
			break
	if _speaking(peer_id, token):
		_speakers.erase(peer_id)


@rpc("authority", "reliable")
func _rpc_voice(wav: PackedByteArray, first: bool) -> void:
	voice_chunk.emit(wav, first)


## Befehl "give" von einem Client: Typen prüfen, Empfänger muss ein anderer verbundener Spieler sein
func _valid_give(cmd: Dictionary) -> bool:
	if not (cmd.get("to") is String and cmd.get("item") is String and cmd.get("quantity") is int):
		return false
	return peer_of(cmd["to"]) != 0
