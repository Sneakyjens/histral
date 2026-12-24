class_name PlayerSync
extends Node
## Überträgt Positionen: Jeder meldet seine Pose an den Host, der Host verteilt sie an alle.
## Jeder bewegt sich selbst. Auf dem eigenen Server prüft MoveGuard, ob das möglich war,
## und jeder bekommt nur die Spieler in seiner Nähe. Der Knoten muss in Host und
## Client gleich heißen und gleich liegen (RPC-Pfad).

const SEND_INTERVAL := 0.066  # ca. 15 Mal pro Sekunde
const VIEW_RANGE := 70.0  # Meter
const MOST_SEEN := 48  # die nächsten; mehr passt nicht in ein Paket
const RECORD := 21  # Bytes je Pose
const LOST_MSEC := 1500  # so lange ohne Meldung gilt jemand als außer Sicht
const CORRECT_MSEC := 500

var _remote := {}  # peer_id -> RemotePlayer3D
var _since_send := 0.0
var _conversations := {}
var _guard := MoveGuard.new()
var _corrected := {}  # peer_id -> letzte Rückholung
var held := {}  # peer_id -> Ort, wer am Boden liegt (setzt der Kampf auf dem Host)
var _seen := {}  # peer_id -> letzte Meldung (Client)


func _ready() -> void:
	add_to_group("player_sync")
	Net.player_left.connect(_remove)
	World.changed.connect(_dress)
	Net.player_joined.connect(func(peer_id: int, id: String, _name: String) -> void:
		var at: Array = World.state.roster.get(id, {}).get("pos", [])
		place(peer_id, Vector3(at[0], at[1], at[2]) if at.size() == 3 else Net.default_spawn))
	_dress.call_deferred()


func _dress() -> void:
	var player := get_parent().get_node_or_null("Player")
	if player != null and player.has_method("figure"):
		player.figure().dress_traveller(Net.local_player_id())
	for peer in _remote:
		if _remote[peer].figure() != null:
			_remote[peer].figure().dress_traveller(Net.player_id_of(peer))


## Der Server setzt jemanden um (Beitritt, Aufwachen im Dorf).
func place(peer_id: int, pos: Vector3) -> void:
	_guard.place(peer_id, pos, Time.get_ticks_msec())


func remote_count() -> int:
	return _remote.size()


func remote_player(peer_id: int) -> RemotePlayer3D:
	return _remote.get(peer_id)


func _process(delta: float) -> void:
	_prune()
	if not Net.is_online() or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_since_send += delta
	if _since_send < SEND_INTERVAL:
		return
	_since_send = 0.0
	var player := get_tree().get_first_node_in_group("player")
	var playing := player != null and player.has_method("network_pose")
	var pose: Dictionary = player.network_pose() if playing else {}
	if Net.role == Net.Role.HOST:
		_share(pose)
	elif playing and not Net.welcome.is_empty():
		var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
		var focus := ""
		if box and box.is_open and is_instance_valid(box.focus_3d) and box.focus_3d.has_method("npc_id"):
			focus = box.focus_3d.npc_id()
		_rpc_pose.rpc_id(1, pose["position"], pose["yaw"], pose["moving"],focus)


## Client -> Host
@rpc("any_peer", "unreliable")
func _rpc_pose(pos: Vector3, yaw: float, moving: bool, focus: String) -> void:
	if Net.role != Net.Role.HOST:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not Net.players.has(peer_id) or not _plausible(pos, yaw):
		return
	if held.has(peer_id):
		pos = Vector3(held[peer_id].x, pos.y, held[peer_id].z)
		yaw = _remote[peer_id].target_yaw if _remote.has(peer_id) else yaw
		moving = false
	if Net.dedicated and not _guard.accept(peer_id, pos, Time.get_ticks_msec()):
		if Time.get_ticks_msec() - int(_corrected.get(peer_id, -10000)) > CORRECT_MSEC:
			_corrected[peer_id] = Time.get_ticks_msec()
			print("Net: pulled back %s: %s" % [Net.players[peer_id]["name"], _guard.last_reason])
			_rpc_correct.rpc_id(peer_id, _guard.position_of(peer_id))
		return
	_show(peer_id, pos, yaw, moving)
	if focus in World.content.npcs:
		_conversations[peer_id] = {"id":focus,"until":Time.get_ticks_msec()+1000}
	else:
		_conversations.erase(peer_id)


## Host: jedem die Posen in seiner Nähe, in einem Paket
func _share(own_pose: Dictionary) -> void:
	var people := []
	if not own_pose.is_empty():
		people.append([1, own_pose["position"], own_pose["yaw"], own_pose["moving"]])
	for peer_id: int in _remote:
		var remote: RemotePlayer3D = _remote[peer_id]
		people.append([peer_id, remote.target_position, remote.target_yaw, remote.moving])
	for peer_id in Net.guests():
		var here: Vector3 = _remote[peer_id].target_position if _remote.has(peer_id) else Net.default_spawn
		var near := people.filter(func(p: Array) -> bool: return p[0] != peer_id and here.distance_squared_to(p[1]) < VIEW_RANGE * VIEW_RANGE)
		if near.is_empty():
			continue
		if near.size() > MOST_SEEN:
			near.sort_custom(func(a: Array, b: Array) -> bool: return here.distance_squared_to(a[1]) < here.distance_squared_to(b[1]))
			near.resize(MOST_SEEN)
		var packet := pack(near)
		Net.sent_bytes += packet.size()
		_rpc_poses.rpc_id(peer_id, packet)


static func pack(poses: Array) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(poses.size() * RECORD)
	for i in poses.size():
		var at := i * RECORD
		bytes.encode_s32(at, poses[i][0])
		bytes.encode_float(at + 4, poses[i][1].x)
		bytes.encode_float(at + 8, poses[i][1].y)
		bytes.encode_float(at + 12, poses[i][1].z)
		bytes.encode_float(at + 16, poses[i][2])
		bytes.encode_u8(at + 20, 1 if poses[i][3] else 0)
	return bytes


static func unpack(bytes: PackedByteArray) -> Array:
	var poses := []
	for at in range(0, bytes.size() - RECORD + 1, RECORD):
		poses.append([bytes.decode_s32(at), Vector3(bytes.decode_float(at + 4), bytes.decode_float(at + 8), bytes.decode_float(at + 12)), bytes.decode_float(at + 16), bytes.decode_u8(at + 20) == 1])
	return poses


func speaking_to(id: String,position: Vector3) -> bool:
	for peer in _conversations:
		var talk: Dictionary = _conversations[peer]
		if talk.id==id and talk.until>Time.get_ticks_msec() and _remote.has(peer) and position.distance_to(_remote[peer].target_position)<2.5:
			return true
	return false


## Host -> Client
@rpc("authority", "unreliable")
func _rpc_poses(packet: PackedByteArray) -> void:
	for pose: Array in unpack(packet):
		if pose[0] != multiplayer.get_unique_id() and Net.players.has(pose[0]) and _plausible(pose[1], pose[2]):
			_seen[pose[0]] = Time.get_ticks_msec()
			_show(pose[0], pose[1], pose[2], pose[3])


## Der Server glaubt die gemeldete Position nicht: zurück an die letzte gültige
@rpc("authority", "reliable")
func _rpc_correct(pos: Vector3) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and pos.is_finite():
		player.global_position = pos


func _plausible(pos: Vector3, yaw: float) -> bool:
	return pos.is_finite() and is_finite(yaw) and absf(pos.x) < 1000.0 and absf(pos.z) < 1000.0 and absf(pos.y) < 100.0


func _show(peer_id: int, pos: Vector3, yaw: float, moving: bool) -> void:
	var remote: RemotePlayer3D = _remote.get(peer_id)
	if remote == null:
		remote = RemotePlayer3D.new()
		remote.target_position = pos
		add_child(remote)
		remote.add_to_group("remote_avatar")
		remote.position = pos
		_remote[peer_id] = remote
		if remote.figure() != null:
			remote.figure().dress_traveller(Net.player_id_of(peer_id))
	remote.set_player_name(str(Net.players.get(peer_id, {}).get("name", "Player")))
	remote.set_pose(pos, yaw, moving)


func _remove(peer_id: int) -> void:
	_conversations.erase(peer_id)
	_seen.erase(peer_id)
	if not Net.players.has(peer_id) or Net.role == Net.Role.HOST:
		_guard.forget(peer_id)
		_corrected.erase(peer_id)
	var remote: RemotePlayer3D = _remote.get(peer_id)
	if remote != null:
		remote.queue_free()
	_remote.erase(peer_id)


## Spieler, die nicht mehr in der Liste stehen (z. B. nach Verbindungsabbruch), entfernen
func _prune() -> void:
	for peer_id: int in _remote.keys():
		var silent := Net.role == Net.Role.CLIENT and Time.get_ticks_msec() - int(_seen.get(peer_id, 0)) > LOST_MSEC
		if silent or not Net.players.has(peer_id):
			_remove(peer_id)


## Posen der anderen Spieler für den Host: player_id -> {"pos", "yaw"}
func remote_poses() -> Dictionary:
	var poses := {}
	for peer_id: int in _remote:
		var remote: RemotePlayer3D = _remote[peer_id]
		poses[Net.player_id_of(peer_id)] = {"pos": remote.target_position, "yaw": remote.target_yaw}
	return poses


## Host und Client: "" = steht, sonst die Zeile unter dem Namen
func show_fallen(player_id: String, note: String) -> void:
	for peer_id: int in _remote:
		if Net.player_id_of(peer_id) == player_id:
			_remote[peer_id].set_note(note)


## Figur eines anderen Spielers (für Angriffs- und Trefferanimationen)
func figure_of(player_id: String) -> Figure3D:
	for peer_id: int in _remote:
		if Net.player_id_of(peer_id) == player_id:
			return (_remote[peer_id] as RemotePlayer3D).figure()
	return null
