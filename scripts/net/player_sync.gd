class_name PlayerSync
extends Node
## Überträgt Positionen: Jeder meldet seine Pose an den Host, der Host verteilt sie an alle.
## Bewegung ist in B0 client-autoritativ (Koop unter Freunden). Der Knoten muss in Host und
## Client gleich heißen und gleich liegen (RPC-Pfad).

const SEND_INTERVAL := 0.066  # ca. 15 Mal pro Sekunde
const MAX_STEP := 60.0  # Meter: größere Sprünge deuten auf Fehler hin, werden aber nur begrenzt

var _remote := {}  # peer_id -> RemotePlayer3D
var _since_send := 0.0


func _ready() -> void:
	add_to_group("player_sync")
	Net.player_left.connect(_remove)
	World.changed.connect(_dress)
	_dress.call_deferred()


func _dress() -> void:
	var player := get_parent().get_node_or_null("Player")
	if player != null and player.has_method("figure"):
		player.figure().dress_traveller(Net.local_player_id())
	for peer in _remote:
		_remote[peer].figure().dress_traveller(Net.player_id_of(peer))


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
	if player == null or not player.has_method("network_pose"):
		return
	var pose: Dictionary = player.network_pose()
	if Net.role == Net.Role.HOST:
		_rpc_pose_all.rpc(1, pose["position"], pose["yaw"], pose["moving"])
	else:
		_rpc_pose.rpc_id(1, pose["position"], pose["yaw"], pose["moving"])


## Client -> Host
@rpc("any_peer", "unreliable")
func _rpc_pose(pos: Vector3, yaw: float, moving: bool) -> void:
	if Net.role != Net.Role.HOST:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not Net.players.has(peer_id) or not _plausible(pos, yaw):
		return
	_show(peer_id, pos, yaw, moving)
	_rpc_pose_all.rpc(peer_id, pos, yaw, moving)


## Host -> alle
@rpc("authority", "unreliable")
func _rpc_pose_all(peer_id: int, pos: Vector3, yaw: float, moving: bool) -> void:
	if peer_id == multiplayer.get_unique_id() or not _plausible(pos, yaw):
		return
	_show(peer_id, pos, yaw, moving)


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
		remote.figure().dress_traveller(Net.player_id_of(peer_id))
	remote.set_player_name(str(Net.players.get(peer_id, {}).get("name", "Player")))
	remote.set_pose(pos, yaw, moving)


func _remove(peer_id: int) -> void:
	var remote: RemotePlayer3D = _remote.get(peer_id)
	if remote != null:
		remote.queue_free()
	_remote.erase(peer_id)


## Spieler, die nicht mehr in der Liste stehen (z. B. nach Verbindungsabbruch), entfernen
func _prune() -> void:
	for peer_id: int in _remote.keys():
		if not Net.players.has(peer_id):
			_remove(peer_id)


## Posen der anderen Spieler für den Host: player_id -> {"pos", "yaw"}
func remote_poses() -> Dictionary:
	var poses := {}
	for peer_id: int in _remote:
		var remote: RemotePlayer3D = _remote[peer_id]
		poses[Net.player_id_of(peer_id)] = {"pos": remote.target_position, "yaw": remote.target_yaw}
	return poses


## Figur eines anderen Spielers (für Angriffs- und Trefferanimationen)
func figure_of(player_id: String) -> Figure3D:
	for peer_id: int in _remote:
		if Net.player_id_of(peer_id) == player_id:
			return (_remote[peer_id] as RemotePlayer3D).figure()
	return null
