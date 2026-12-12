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

enum Role { OFFLINE, HOST, CLIENT }

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 4
const MAX_NAME_LENGTH := 20
## Befehle, die ein Client direkt schicken darf (Gespräche laufen ab B1 über eigene Befehle)
const CLIENT_COMMANDS: Array[String] = []

var role := Role.OFFLINE
var players := {}  # peer_id -> {"id": player_id, "name": Anzeigename} (nur Host; Client: Kopie der Liste)
var local_name := "Player"


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(func() -> void: _reset(); connection_failed.emit())
	multiplayer.server_disconnected.connect(func() -> void: leave())
	World.changed.connect(_broadcast_snapshot)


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
	if role == Role.CLIENT:
		World.set_follower(false)
	role = Role.OFFLINE
	players.clear()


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
	World.apply(player_id_of(multiplayer.get_remote_sender_id()), cmd)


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
		players.erase(peer_id)
		_rpc_players.rpc(players)
	player_left.emit(peer_id)
