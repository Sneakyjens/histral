class_name CombatController
extends Node
## Verbindet Kampf-Simulation, Eingabe, Netz und Anzeige.
## Host/Solo: führt CombatSim aus und schickt den Zustand (10 Hz) an die Clients.
## Client: meldet nur "Angriff" und zeigt, was der Host sendet.
## Angriff: Taste F oder linke Maustaste (nicht im Gespräch).

const SEND_INTERVAL := 0.1
const CONFIG_PATH := "res://data/world/combat.json"

var sim: CombatSim = null
var _config: Dictionary
var _views := {}  # enemy id -> EnemyView3D
var _since_send := 0.0
var _my_hp := 50
var _max_hp := 50
var _hud := Label.new()
var _message := Label.new()
var _clean_up_msec := 0


func _ready() -> void:
	_config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	_max_hp = int(_config["player"]["max_hp"])
	_my_hp = _max_hp
	_setup_hud.call_deferred()
	Net.player_left.connect(_on_peer_left)


func _setup_hud() -> void:
	var layer := get_parent().get_node_or_null("HUD")
	if layer == null:
		return
	_hud.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hud.position = Vector2(16, -78)
	_hud.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud.add_theme_constant_override("outline_size", 5)
	layer.add_child(_hud)
	_message.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_message.position.y = 100.0
	_message.add_theme_font_size_override("font_size", 24)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)
	_message.add_theme_constant_override("outline_size", 6)
	layer.add_child(_message)
	_refresh_hud()


func _refresh_hud() -> void:
	_hud.text = "Health: %d/%d   (F or left click = attack)" % [_my_hp, _max_hp]


func _flash(text: String, color: Color) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	_clean_up_msec = Time.get_ticks_msec() + 2500


func _local_player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _in_dialogue() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and box.is_open


func _unhandled_input(event: InputEvent) -> void:
	var attack := false
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F:
		attack = true
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		attack = true
	if attack and not _in_dialogue():
		attack_local()


## Angriff des lokalen Spielers
func attack_local() -> void:
	if Net.role == Net.Role.CLIENT:
		_rpc_attack.rpc_id(1)
	elif sim != null:
		sim.player_attack(Net.local_player_id())


@rpc("any_peer", "reliable")
func _rpc_attack() -> void:
	if Net.role != Net.Role.HOST or sim == null:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if Net.players.has(peer_id):
		sim.player_attack(Net.player_id_of(peer_id))


func _physics_process(delta: float) -> void:
	if _clean_up_msec > 0 and Time.get_ticks_msec() > _clean_up_msec:
		_message.text = ""
		_clean_up_msec = 0
	if Net.role == Net.Role.CLIENT:
		return
	if sim == null:
		sim = CombatSim.new(_config)
		sim.enemy_died.connect(_on_enemy_died)
		sim.player_died.connect(_on_player_died)
		sim.player_hit.connect(_on_player_hit)
	_feed_positions()
	sim.step(delta)
	_apply_respawn()
	_show_enemies(sim.enemy_snapshot())
	_set_my_hp(sim.hp_of(Net.local_player_id()))
	if Net.role == Net.Role.HOST:
		_since_send += delta
		if _since_send >= SEND_INTERVAL:
			_since_send = 0.0
			var hp := {}
			for id: String in sim.players:
				hp[id] = sim.hp_of(id)
			_rpc_state.rpc(sim.enemy_snapshot(), hp)


func _feed_positions() -> void:
	var me := Net.local_player_id()
	var player := _local_player()
	if player != null:
		sim.set_player(me, player.global_position, float(player.network_pose()["yaw"]))
	var present := {me: true}
	var sync := get_parent().get_node_or_null("PlayerSync") as PlayerSync
	if sync != null:
		for id: String in sync.remote_poses():
			var pose: Dictionary = sync.remote_poses()[id]
			sim.set_player(id, pose["pos"], pose["yaw"])
			present[id] = true
	for id: String in sim.players.keys():
		if not present.has(id):
			sim.remove_player(id)


## Nach dem Tod setzt der Host den lokalen Spieler zurück zum Dorf (Clients bekommen es als Befehl)
func _apply_respawn() -> void:
	for id: String in sim.players:
		if not sim.players[id].get("respawned", false):
			continue
		sim.players[id]["respawned"] = false
		if id == Net.local_player_id():
			var player := _local_player()
			if player != null:
				player.global_position = sim.players[id]["pos"]
		else:
			var peer_id := _peer_of(id)
			if peer_id > 0:
				_rpc_teleport.rpc_id(peer_id, sim.players[id]["pos"])


func _peer_of(player_id: String) -> int:
	for peer_id: int in Net.players:
		if Net.player_id_of(peer_id) == player_id:
			return peer_id
	return 0


@rpc("authority", "reliable")
func _rpc_teleport(pos: Vector3) -> void:
	var player := _local_player()
	if player != null and pos.is_finite():
		player.global_position = pos
	_flash("You were knocked out and wake up in the village.", Color(1, 0.6, 0.5))


@rpc("authority", "unreliable")
func _rpc_state(enemies: Array, hp: Dictionary) -> void:
	_show_enemies(enemies)
	_set_my_hp(int(hp.get(Net.local_player_id(), _my_hp)))


@rpc("authority", "reliable")
func _rpc_note(text: String) -> void:
	_flash(text, Color(1, 0.9, 0.5))


func _set_my_hp(value: int) -> void:
	if value == _my_hp:
		return
	_my_hp = value
	_refresh_hud()


func _show_enemies(list: Array) -> void:
	for entry: Dictionary in list:
		var id: int = entry["id"]
		if not _views.has(id):
			var kind: Dictionary = _config["enemies"][entry["kind"]]
			var view := EnemyView3D.new()
			view.setup(str(kind["name"]), int(kind["max_hp"]))
			view.target_position = entry["pos"]
			get_parent().add_child(view)
			view.position = entry["pos"]
			_views[id] = view
		_views[id].show_state(entry["pos"], int(entry["hp"]), entry["dead"])


func _on_enemy_died(_enemy_id: int, killer: String, loot: int) -> void:
	World.reward_coins(killer, loot, "kill")
	_notify(killer, "The wolf is dead. You find %d coins." % loot)


func _on_player_hit(player_id: String, damage: int) -> void:
	_notify(player_id, "You are bitten (-%d)." % damage)


func _on_player_died(player_id: String) -> void:
	World.play_log.write("player_died %s" % player_id)


func _notify(player_id: String, text: String) -> void:
	if player_id == Net.local_player_id():
		_flash(text, Color(1, 0.9, 0.5))
	else:
		var peer_id := _peer_of(player_id)
		if peer_id > 0:
			_rpc_note.rpc_id(peer_id, text)


func _on_peer_left(peer_id: int) -> void:
	if sim != null:
		sim.remove_player(Net.player_id_of(peer_id))
