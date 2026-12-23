extends "res://scripts/net/net.gd"
## Netzteil eines Bots: spricht das echte Protokoll, zeigt aber keine Welt an.
var world := {}
var reasons: Array[String] = []
var replies: Array[Dictionary] = []


func _ready() -> void:
	chat.name = "Chat"
	add_child(chat)
	social.name = "Social"
	add_child(social)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.server_disconnected.connect(func() -> void: role = Role.OFFLINE)
	refused.connect(func(reason: String) -> void: reasons.append(reason))
	talk_reply.connect(func(reply: Dictionary) -> void: replies.append(reply))


func _process(_delta: float) -> void:
	pass


func _show_state(data: Dictionary) -> void:
	world = data


func in_valley() -> bool:
	return not welcome.is_empty() and not world.is_empty()
