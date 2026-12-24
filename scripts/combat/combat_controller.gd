class_name CombatController
extends Node
## Verbindet Kampf-Simulation, Eingabe, Netz und Anzeige.
## Host/Solo: führt CombatSim aus und schickt den Zustand (10 Hz) an die Clients.
## Client: meldet nur "Angriff" und zeigt, was der Host sendet.
## Angriff: Taste F oder linke Maustaste (nicht im Gespräch).

const SEND_INTERVAL := 0.1
const ENEMY_RANGE := 80.0  # Meter, weiter weg sieht man keine Tiere
const CONFIG_PATH := "res://data/world/combat.json"

var sim: CombatSim = null
var bridge: WolfBridge = null
var _bridge_wait := 0.0
var _config: Dictionary
var _views := {}  # enemy id -> EnemyView3D
var _since_send := 0.0
var _my_hp := 50
const AIM_RANGE := 3.4  # so weit zieht der Schlag zum Gegner
const TEND_RANGE := 4.0  # Meter, so nah muss jemand zum Versorgen sein
const AIM_COS := -0.2  # etwa 100 Grad um die Blickrichtung
var _max_hp := 50
var _bar := ProgressBar.new()
var _hud := HudLabel.new(15, Color(0.85, 0.8, 0.68), HORIZONTAL_ALIGNMENT_RIGHT)
var _message := HudLabel.new(20, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_CENTER)
var _bar_text := Label.new()
var _clean_up_msec := 0
var _attack_ready_msec := 0
var _flash := ColorRect.new()  # roter Treffer-Schleier
var _sounds := {}  # Name -> AudioStreamWAV
var _speakers: Array[AudioStreamPlayer] = []
var _fallen := {}  # Kennung -> {"id", "pos", "left", "by", "done"}, wer gerade am Boden liegt
var _helping := false  # E gehalten, um jemandem aufzuhelfen
var _giving_up := 0.0  # so lange ist E am Boden schon gehalten
var _prompt := RevivePrompt.new()
const GIVE_UP_SECONDS := 1.2


func _ready() -> void:
	add_to_group("combat_controller")
	_config = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	_max_hp = int(_config["player"]["max_hp"])
	_my_hp = _max_hp
	_setup_hud.call_deferred()
	Net.player_left.connect(_on_peer_left)
	World.game_reset.connect(_on_game_reset)
	for kind in ["swing", "hit", "hurt", "roll", "die", "coin", "howl"]:
		_sounds[kind] = Sfx.variants(kind)
	for i in 6:
		var speaker := AudioStreamPlayer.new()
		add_child(speaker)
		_speakers.append(speaker)


func _setup_hud() -> void:
	var layer := get_parent().get_node_or_null("HUD")
	if layer == null:
		return
	_hud.plain = true
	layer.add_child(_hud)
	_hud.add_to_group("hud_bottom")
	_hud.place(Control.PRESET_BOTTOM_RIGHT, Vector2(16, 16))
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bar.position = Vector2(20, -84)
	_bar.custom_minimum_size = Vector2(240, 14)
	_bar.show_percentage = false
	_bar.max_value = 100.0
	_bar.add_theme_stylebox_override("fill", _box_style(Color(0.62, 0.16, 0.13)))
	_bar.add_theme_stylebox_override("background", _box_style(Color(0.07, 0.06, 0.05, 0.8), true))
	layer.add_child(_bar)
	_bar_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bar_text.add_theme_font_size_override("font_size", 12)
	_bar_text.add_theme_color_override("font_outline_color", Color.BLACK)
	_bar_text.add_theme_constant_override("outline_size", 4)
	_bar.add_child(_bar_text)
	layer.add_child(_message)
	_message.place(Control.PRESET_CENTER_TOP, Vector2(0, 120))
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0.8, 0.05, 0.05, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_flash)
	layer.add_child(_prompt)
	_refresh_hud()


func _refresh_hud() -> void:
	_bar.max_value = _max_hp
	_bar.value = _my_hp
	_bar_text.text = "%d / %d" % [_my_hp, _max_hp]
	# voll = ruhig: Balken blass, Zahl nur bei Schaden
	_bar_text.visible = _my_hp < _max_hp
	_bar.visible = _my_hp < _max_hp and not _in_dialogue()
	_hud.text = "K   Craft      C   Character      I   Inventory      M   Map      J   Journal      Esc   Menu"


func _box_style(color: Color, border := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	if border:
		style.border_color = Color(0.78, 0.62, 0.32, 0.85)
		style.set_border_width_all(1)
	return style


func _say(text: String, color: Color) -> void:
	_message.text = text
	_message.set_color(color)
	_clean_up_msec = Time.get_ticks_msec() + 2500


func _local_player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _in_dialogue() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and box.is_open


## E gehört zuerst dem Gefallenen neben mir, dann erst Dingen und Bewohnern
func _input(event: InputEvent) -> void:
	if _local_player() == null or not event.is_action_pressed("interact") or _hands_full():
		return
	if lies(Net.local_player_id()):
		get_viewport().set_input_as_handled()
	elif not _fallen_in_reach().is_empty():
		get_viewport().set_input_as_handled()
		if not event.is_echo():
			help_local(true)


func _hands_full() -> bool:
	var player := _local_player()
	return player == null or player.has_method("_interface_open") and player._interface_open()


func lies(player_id: String) -> bool:
	return _fallen.has(player_id)


## Der nächste Gefallene, dem ich aufhelfen könnte; leer = keiner
func _fallen_in_reach() -> Dictionary:
	var player := _local_player()
	var best := {}
	if player == null or lies(Net.local_player_id()):
		return best
	var reach := float(_config["revive"]["reach"])
	for entry: Dictionary in _fallen.values():
		var distance := CombatSim._ground_distance(entry["pos"], player.global_position)
		if distance <= reach:
			reach = distance
			best = entry
	return best


## Aufhelfen beginnen oder loslassen. Nur ein Wunsch, der Host prüft.
func help_local(active: bool) -> void:
	_helping = active
	if Net.role == Net.Role.CLIENT:
		_rpc_help.rpc_id(1, active)
	elif sim != null:
		_help(Net.local_player_id(), active)


func _help(who: String, active: bool) -> void:
	if active:
		sim.start_help(who)
	else:
		sim.stop_help(who)


@rpc("any_peer", "reliable")
func _rpc_help(active: bool) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if Net.role == Net.Role.HOST and sim != null and Net.players.has(peer_id):
		_help(Net.player_id_of(peer_id), active)


## Nicht auf Hilfe warten, sondern gleich im Dorf aufwachen
func give_up_local() -> void:
	if Net.role == Net.Role.CLIENT:
		_rpc_give_up.rpc_id(1)
	elif sim != null:
		sim.give_up(Net.local_player_id())


@rpc("any_peer", "reliable")
func _rpc_give_up() -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if Net.role == Net.Role.HOST and sim != null and Net.players.has(peer_id):
		sim.give_up(Net.player_id_of(peer_id))


func _process(delta: float) -> void:
	if _local_player() == null:
		return  # eigener Server: niemand drückt hier Tasten
	var holding := Input.is_action_pressed("interact") and not _hands_full()
	if _helping and (not holding or _walks_off()):
		help_local(false)
	if lies(Net.local_player_id()) and holding:
		var before := _giving_up
		_giving_up += delta
		if before < GIVE_UP_SECONDS and _giving_up >= GIVE_UP_SECONDS:
			give_up_local()
	else:
		_giving_up = 0.0
	if _prompt.is_inside_tree():
		_refresh_prompt()


## Wer schon kniet und wieder losläuft, lässt los. Wer im Lauf E drückt, hat kurz Zeit zum Anhalten.
func _walks_off() -> bool:
	var friend := _fallen_in_reach()
	return friend.get("by", "") == Net.local_player_id() and float(friend["done"]) > 0.12 and Input.get_vector("move_left", "move_right", "move_up", "move_down").length() > 0.1


func _refresh_prompt() -> void:
	var me := Net.local_player_id()
	var mine: Dictionary = _fallen.get(me, {})
	if not mine.is_empty():
		if str(mine["by"]).is_empty():
			_prompt.tell("You are down. A friend can help you up.", "Hold E to wake up in the village now.   %d s" % ceili(mine["left"]), _giving_up / GIVE_UP_SECONDS)
		else:
			_prompt.tell("%s is helping you up." % _name_of(mine["by"]), "Hold still.", mine["done"])
		return
	var friend := _fallen_in_reach()
	if friend.is_empty() or _hands_full():
		_prompt.clear()
	elif friend["by"] == me:
		_prompt.tell("Helping %s up" % _name_of(friend["id"]), "Keep holding E. A bite breaks it off.", friend["done"])
	else:
		var herbs := TradeRules.count(World.state, World.content, me, "herbs") > 0
		_prompt.tell("Hold E to help %s up" % _name_of(friend["id"]), "Uses a bundle of herbs for more health." if herbs else "Herbs would give more health.", 0.0)


func _name_of(player_id: String) -> String:
	return str(Net.players.get(Net.peer_of(player_id), {}).get("name", "Your friend"))


## Host und Client: wer liegt, wer kniet daneben
func _show_fallen(list: Array) -> void:
	var before := _fallen
	_fallen = {}
	var helpers := {}
	for entry: Dictionary in list:
		_fallen[entry["id"]] = entry
		if not str(entry["by"]).is_empty():
			helpers[entry["by"]] = true
	var me := Net.local_player_id()
	var player := _local_player()
	if player != null and "down" in player:
		player.down = lies(me)
	if lies(me) and not before.has(me):
		_helping = false
	var people := {me: true}
	for info: Dictionary in Net.players.values():
		people[info["id"]] = true
	var sync := get_parent().get_node_or_null("PlayerSync") as PlayerSync
	for id: String in people:
		var figure := _figure_of(id)
		if figure != null:
			figure.set_posture("down" if lies(id) else ("help" if helpers.has(id) else ""))
		if sync != null and id != me:
			sync.show_fallen(id, "down   %d s" % ceili(_fallen[id]["left"]) if lies(id) else "")


func _unhandled_input(event: InputEvent) -> void:
	if AI.preview or lies(Net.local_player_id()):
		return
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	var pause := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	if (journal != null and journal.visible) or (pause != null and pause.is_open()):
		return
	var attack := false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R and not _in_dialogue():
		roll_local()
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F:
		attack = true
	if key != null and key.pressed and not key.echo and key.keycode == KEY_Q and not _in_dialogue():
		eat_local()
	if key != null and key.pressed and not key.echo and key.keycode == KEY_H and not _in_dialogue():
		tend_local()
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		attack = true
	if attack and not _in_dialogue():
		attack_local()


## Q: das stärkste vorhandene Essen (Fisch vor Brot)
func eat_local() -> void:
	var me := Net.local_player_id()
	var choice := ""
	var best := 0
	for item: String in World.state.inventory.get(me, {}).get("items", {}):
		var heal := int(World.content.items["items"][item].get("heal", 0))
		if heal > best:
			best = heal
			choice = item
	if choice.is_empty():
		_say("You have nothing to eat.", Color(1, 0.8, 0.5))
		return
	if _my_hp >= _max_hp:
		_say("You are not hurt.", Color(1, 0.9, 0.7))
		return
	Net.send_command({"cmd": "use", "item": choice})
	_sound("coin")


## Angriff des lokalen Spielers
func attack_local() -> void:
	if Time.get_ticks_msec() < _attack_ready_msec or lies(Net.local_player_id()):
		return
	_attack_ready_msec = Time.get_ticks_msec() + int(float(_config["player"]["cooldown"]) * 1000.0)
	var player := _local_player()
	var yaw := _soft_aim(player)
	if player != null and player.has_method("note_swing"):
		player.note_swing()  # sofort zeigen, der Host entscheidet über den Treffer
	_sound("swing")
	if Net.role == Net.Role.CLIENT:
		_rpc_attack.rpc_id(1, yaw)
	elif sim != null:
		sim.set_player(Net.local_player_id(), player.global_position, yaw)
		sim.player_attack(Net.local_player_id())


## Ausweichrolle des lokalen Spielers
func roll_local() -> void:
	var player := _local_player()
	if player == null or not player.has_method("try_roll") or not player.try_roll():
		return
	_sound("roll")
	if Net.role == Net.Role.CLIENT:
		_rpc_roll.rpc_id(1)
	elif sim != null:
		sim.player_roll(Net.local_player_id())


@rpc("any_peer", "reliable")
func _rpc_roll() -> void:
	if Net.role == Net.Role.HOST and sim != null and Net.players.has(multiplayer.get_remote_sender_id()):
		sim.player_roll(Net.player_id_of(multiplayer.get_remote_sender_id()))


@rpc("any_peer", "reliable")
func _rpc_attack(yaw: float) -> void:
	if Net.role != Net.Role.HOST or sim == null or not is_finite(yaw):
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if Net.players.has(peer_id):
		var who := Net.player_id_of(peer_id)
		if sim.players.has(who):
			sim.players[who]["facing"] = yaw
		sim.player_attack(who)


func _physics_process(delta: float) -> void:
	if _clean_up_msec > 0 and Time.get_ticks_msec() > _clean_up_msec:
		_message.text = ""
		_clean_up_msec = 0
	if Net.role == Net.Role.CLIENT:
		return
	if sim == null:
		var sim_config := _config.duplicate(true)
		sim_config["spawns"] = []  # Wölfe kommen aus dem Natur-Bestand (WolfBridge)
		sim = CombatSim.new(sim_config)
		bridge = WolfBridge.new(sim, World.state)
		World.item_used.connect(sim.heal)
		World.can_heal = _can_heal
		World.is_down = func(who: String) -> bool: return sim.is_down(who)
		sim.player_downed.connect(_on_downed)
		sim.player_revived.connect(_on_revived)
		sim.help_broken.connect(_on_help_broken)
		World.find_patient = func(who: String) -> String: return sim.patient_for(who, TEND_RANGE)
		World.tended.connect(_on_tended)
		sim.enemy_died.connect(_on_enemy_died)
		sim.enemy_died.connect(bridge.on_enemy_died.unbind(2))
		sim.player_died.connect(_on_player_died)
		sim.player_hit.connect(_on_player_hit)
		sim.player_swung.connect(func(who: String, hit: int) -> void: _emit_fx("swing", who, hit, 0))
		sim.enemy_hit.connect(func(id: int, damage: int, by: String) -> void: _emit_fx("hit", by, id, damage))
		sim.enemy_windup.connect(func(id: int) -> void: _emit_fx("windup", "", id, 0))
		sim.leader_howls.connect(_on_howl.bind("howl", "%s howls. Strike now to break it off."))
		sim.leader_howled.connect(_on_howl.bind("", "The pack takes heart and closes in."))
		sim.pack_broken.connect(_on_pack_broken)
		sim.player_rolled.connect(func(who: String) -> void: _emit_fx("roll", who, -1, 0))
	_feed_positions()
	sim.step(delta)
	_bridge_wait -= delta
	if _bridge_wait <= 0.0:
		_bridge_wait = 1.0
		if bridge.state != World.state:
			bridge.rebind(World.state)
		bridge.update()
	_apply_respawn()
	_hold_fallen()
	_show_fallen(sim.fallen_snapshot())
	_show_enemies(sim.enemy_snapshot())
	_max_hp = sim.max_hp_of(Net.local_player_id())
	_set_my_hp(sim.hp_of(Net.local_player_id()))
	_record_local(delta)
	if Net.role == Net.Role.HOST:
		_since_send += delta
		if _since_send >= SEND_INTERVAL:
			_since_send = 0.0
			_send_combat()


## Wer liegt, bleibt für alle dort liegen, was sein Rechner auch meldet
func _hold_fallen() -> void:
	var sync := get_parent().get_node_or_null("PlayerSync") as PlayerSync
	if sync == null:
		return
	sync.held.clear()
	for entry in sim.fallen_snapshot():
		sync.held[_peer_of(entry["id"])] = entry["pos"]


## Jeder bekommt nur die Gegner in Sichtweite und das eigene Leben.
func _send_combat() -> void:
	var enemies := sim.enemy_snapshot()
	var fallen := sim.fallen_snapshot()
	for peer_id in Net.guests():
		var id := Net.player_id_of(peer_id)
		if not sim.players.has(id):
			continue
		var here: Vector3 = sim.players[id]["pos"]
		var near := enemies.filter(func(e: Dictionary) -> bool: return e.get("gone", false) or here.distance_squared_to(e["pos"]) < ENEMY_RANGE * ENEMY_RANGE)
		var lying := fallen.filter(func(e: Dictionary) -> bool: return here.distance_squared_to(e["pos"]) < ENEMY_RANGE * ENEMY_RANGE)
		_rpc_state.rpc_id(peer_id, near, sim.hp_of(id), sim.max_hp_of(id), lying)


func _feed_positions() -> void:
	var me := Net.local_player_id()
	var player := _local_player()
	if player != null:
		sim.set_player(me, player.global_position, float(player.network_pose()["yaw"]))
		if not _restored:
			_restore_local()
	var present := {me: true}
	for id: String in sim.players:
		_equip(id)
	var sync := get_parent().get_node_or_null("PlayerSync") as PlayerSync
	if sync != null:
		for id: String in sync.remote_poses():
			var pose: Dictionary = sync.remote_poses()[id]
			var arrives := not sim.players.has(id)
			sim.set_player(id, pose["pos"], pose["yaw"])
			present[id] = true
			if arrives and World.state.roster.get(id, {}).has("hp"):
				# Wer verletzt geht, kommt verletzt zurück
				_equip(id)
				sim.players[id]["hp"] = clampi(int(World.state.roster[id]["hp"]), 1, sim.max_hp_of(id))
	for id: String in sim.players.keys():
		if not present.has(id):
			sim.remove_player(id)


## Nach dem Tod setzt der Host den lokalen Spieler zurück zum Dorf (Clients bekommen es als Befehl)
func _apply_respawn() -> void:
	for id: String in sim.players:
		if not sim.players[id].get("respawned", false):
			continue
		sim.players[id]["respawned"] = false
		sim.players[id]["pos"] = CombatSim._v(_config["player"]["respawn"])  # wer aufgibt, hat dazwischen noch den alten Ort gemeldet
		if id == Net.local_player_id():
			var player := _local_player()
			if player != null:
				player.global_position = sim.players[id]["pos"]
		else:
			var peer_id := _peer_of(id)
			if peer_id > 0:
				get_parent().get_node("PlayerSync").place(peer_id, sim.players[id]["pos"])
				_rpc_teleport.rpc_id(peer_id, sim.players[id]["pos"])


func _peer_of(player_id: String) -> int:
	return Net.peer_of(player_id)


@rpc("authority", "reliable")
func _rpc_teleport(pos: Vector3) -> void:
	var player := _local_player()
	if player != null and pos.is_finite():
		player.global_position = pos
	_say("You were knocked out and wake up in the village.", Color(1, 0.6, 0.5))


@rpc("authority", "unreliable")
func _rpc_state(enemies: Array, hp: int, max_hp: int, lying: Array) -> void:
	_show_fallen(lying)
	var listed := {}
	for entry: Dictionary in enemies:
		listed[entry["id"]] = true
	for id: int in _views.keys():
		if not listed.has(id):
			_views[id].queue_free()
			_views.erase(id)
	_show_enemies(enemies)
	_max_hp = max_hp
	_set_my_hp(hp)


@rpc("authority", "reliable")
func _rpc_note(text: String) -> void:
	_say(text, Color(1, 0.9, 0.5))


func _set_my_hp(value: int) -> void:
	if value == _my_hp:
		return
	_my_hp = value
	_refresh_hud()


func _show_enemies(list: Array) -> void:
	var me := _local_player()
	var danger := false
	for entry: Dictionary in list:
		var id: int = entry["id"]
		if entry.get("gone", false):
			if _views.has(id):
				_views[id].queue_free()
				_views.erase(id)
			continue
		var ground := Terrain3D.height(entry["pos"].x, entry["pos"].z)
		entry["pos"] = Vector3(entry["pos"].x, ground, entry["pos"].z)
		if me != null and not entry["dead"] and me.global_position.distance_squared_to(entry["pos"]) < 144.0:
			danger = true
		if _views.has(id) and _views[id].kind_id != entry["kind"]:  # Platz neu vergeben
			_views[id].queue_free()
			_views.erase(id)
		if not _views.has(id):
			var kind: Dictionary = _config["enemies"][entry["kind"]]
			var view := EnemyView3D.new()
			view.setup(str(entry.get("name", "")) if str(entry.get("name", "")) != "" else str(kind["name"]), int(kind["max_hp"]))
			view.kind_id = entry["kind"]
			if entry["kind"] == "leader":
				view.lead()
			view.target_position = entry["pos"]
			get_parent().add_child(view)
			view.position = entry["pos"]
			_views[id] = view
		_views[id].show_state(entry["pos"], int(entry["hp"]), entry["dead"])
	if _hud.is_inside_tree():
		_bar.visible = (danger or _my_hp < _max_hp) and not _in_dialogue()
		var line := "F   Attack      R   Roll      Space   Jump      Q   Eat" if danger else "K   Craft      C   Character      I   Inventory      M   Map      J   Journal      Esc   Menu"
		if _hud.text != line:
			_hud.text = line
			_hud.visible = not _in_dialogue()


func _on_enemy_died(enemy_id: int, killer: String, loot: int) -> void:
	_emit_fx("died", killer, enemy_id, loot)
	World.reward_coins(killer, loot, "kill")
	for helper: String in sim.enemies[enemy_id].get("struck_by", {}):
		if helper != killer and sim.players.has(helper):
			World.note_assist(helper)
			_notify(helper, "The wolf is dead. You helped bring it down.")
	_notify(killer, "The wolf is dead. You find %d coins." % loot)


func _on_howl(enemy_id: int, fx: String, text: String) -> void:
	if not fx.is_empty():
		_emit_fx(fx, "", enemy_id, 0)
	var enemy: Dictionary = sim.enemies[enemy_id]
	for id: String in sim.players:
		if CombatSim._ground_distance(sim.players[id]["pos"], enemy["pos"]) < 25.0:
			_notify(id, text.replace("%s", str(enemy.get("name", "The leader"))))


func _on_pack_broken(pack: int, leader_id: int, helpers: Array) -> void:
	World.pack_broken(pack, str(sim.enemies[leader_id].get("name", "")), helpers)
	for id: String in helpers:
		_notify(id, "The leader is down. The pack scatters into the hills.")


func _on_player_hit(player_id: String, damage: int) -> void:
	_emit_fx("hurt", player_id, -1, damage)
	_notify(player_id, "You are bitten (-%d)." % damage)


func _on_player_died(player_id: String) -> void:
	World.play_log.write("player_died %s" % player_id)


func _on_downed(player_id: String) -> void:
	World.play_log.write("player_downed %s" % player_id)
	for id: String in sim.players:
		if id != player_id and CombatSim._ground_distance(sim.players[id]["pos"], sim.players[player_id]["pos"]) <= float(_config["revive"]["near"]):
			_notify(id, "%s is down. Stand close and hold E to help." % _name_of(player_id))


func _on_revived(helper: String, patient: String) -> void:
	var health := sim.hp_of(patient)
	health += World.note_revive(helper, patient, health)
	sim.players[patient]["hp"] = mini(sim.max_hp_of(patient), health)
	_notify(helper, "%s is back on their feet." % _name_of(patient))
	_notify(patient, "%s helped you up." % _name_of(helper))


func _on_help_broken(helper: String, patient: String) -> void:
	_notify(helper, "You lose hold of %s. Try again." % _name_of(patient))


func _notify(player_id: String, text: String) -> void:
	if player_id == Net.local_player_id():
		_say(text, Color(1, 0.9, 0.5))
	else:
		var peer_id := _peer_of(player_id)
		if peer_id > 0:
			_rpc_note.rpc_id(peer_id, text)


func _on_peer_left(peer_id: int) -> void:
	var id := Net.player_id_of(peer_id)
	if sim != null and sim.players.has(id):
		_record(id)  # wer liegend geht, kommt im Dorf zurück
		sim.remove_player(id)


# --- Effekte: Host löst aus, alle zeigen (Animation, Blitz, Zahl, Ton) ---

func _emit_fx(kind: String, who: String, id: int, amount: int) -> void:
	_play_fx(kind, who, id, amount)
	if Net.role == Net.Role.HOST:
		for peer_id in Net.guests():
			_rpc_fx.rpc_id(peer_id, kind, who, id, amount)


@rpc("authority", "reliable")
func _rpc_fx(kind: String, who: String, id: int, amount: int) -> void:
	_play_fx(kind, who, id, amount)


func _figure_of(player_id: String) -> Figure3D:
	if player_id == Net.local_player_id():
		var player := _local_player()
		return player.figure() if player != null and player.has_method("figure") else null
	var sync := get_parent().get_node_or_null("PlayerSync") as PlayerSync
	return sync.figure_of(player_id) if sync != null else null


func _play_fx(kind: String, who: String, id: int, amount: int) -> void:
	var me := who == Net.local_player_id()
	var player := _local_player()
	match kind:
		"swing":
			if not me:
				var figure := _figure_of(who)
				if figure != null:
					figure.play_attack()
		"hit":
			var view: EnemyView3D = _views.get(id)
			if view != null:
				view.flash()
				_damage_number(view.position, amount)
			_sound("hit")
			if me and player != null and player.has_method("shake"):
				player.shake(0.05)
		"windup":
			var view: EnemyView3D = _views.get(id)
			if view != null:
				view.windup(float(_config["enemies"]["wolf"]["windup"]))
		"howl":
			var view: EnemyView3D = _views.get(id)
			if view != null:
				view.howl(float(_config["pack"]["howl_seconds"]))
				if player != null and player.global_position.distance_to(view.global_position) < 60.0:
					_sound("howl")
		"roll":
			if not me:
				var figure := _figure_of(who)
				if figure != null:
					figure.play_roll()
		"hurt":
			var figure := _figure_of(who)
			if figure != null:
				figure.play_hit()
			if me:
				_sound("hurt")
				var tween := create_tween()
				_flash.color.a = 0.35
				tween.tween_property(_flash, "color:a", 0.0, 0.35)
				if player != null and player.has_method("shake"):
					player.shake(0.12)
		"died":
			_sound("die")
			if me:
				_sound("coin")


func _damage_number(at: Vector3, amount: int) -> void:
	var label := Label3D.new()
	label.text = str(amount)
	label.font_size = 64
	label.outline_size = 12
	label.modulate = Color(1.0, 0.9, 0.3)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.006
	get_parent().add_child(label)
	label.global_position = at + Vector3(randf_range(-0.2, 0.2), 1.3, 0.0)
	var tween := label.create_tween()
	tween.tween_property(label, "global_position:y", label.global_position.y + 0.9, 0.7)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.7)
	tween.tween_callback(label.queue_free)


func _sound(kind: String) -> void:
	if DisplayServer.get_name() == "headless" or not _sounds.has(kind):
		return
	for speaker in _speakers:
		if not speaker.playing:
			var choices: Array = _sounds[kind]
			speaker.stream = choices[randi() % choices.size()]
			speaker.volume_db = -6.0
			speaker.play()
			return


var _restored := false
var _record_timer := 0.0


## Beim Start: Leben und Ort aus dem Spielstand wiederherstellen (nur der lokale Spieler)
func _restore_local() -> void:
	_restored = true
	var me := Net.local_player_id()
	var record: Dictionary = World.state.players.get(me, {})
	var player := _local_player()
	if record.is_empty() or player == null or not sim.players.has(me):
		return
	var at: Array = record["pos"]
	var pos := Vector3(float(at[0]), float(at[1]), float(at[2]))
	if pos.is_finite():
		player.global_position = pos
		sim.set_player(me, pos, float(player.network_pose()["yaw"]))
	_equip(me)
	sim.players[me]["hp"] = clampi(int(record["hp"]), 1, sim.max_hp_of(me))


## Alle paar Sekunden Leben und Ort der Spieler in den Spielstand schreiben (Host/Solo)
func _record_local(delta: float) -> void:
	_record_timer += delta
	if _record_timer < 3.0:
		return
	_record_timer = 0.0
	for id: String in sim.players:
		_record(id)
	World.save()


func _record(id: String) -> void:
	var pos: Vector3 = sim.players[id]["pos"]
	var hp := sim.hp_of(id)
	if sim.is_down(id):  # Trennen oder Absturz: weiter geht es im Dorf, nicht hilflos zwischen den Wölfen
		pos = CombatSim._v(_config["player"]["respawn"])
		hp = sim.max_hp_of(id)
	World.state.players[id] = {"hp": hp, "pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)]}


## Ausrüstung und Können zusammen
func _equip(id: String) -> void:
	var s := World.state
	var c := World.content
	sim.set_gear(id, TradeRules.bonus(s, c, id, "damage") + Skills.effect(s, c, id, "fighting", "damage"), TradeRules.bonus(s, c, id, "max_hp") + Skills.effect(s, c, id, "fighting", "max_hp"))
	sim.players[id]["help_health"] = Skills.effect(s, c, id, "healing", "revive")
	sim.players[id]["help_percent"] = Skills.effect(s, c, id, "healing", "revive_percent")
	sim.players[id]["notice"] = Skills.effect(s, c, id, "exploring", "notice_percent") / 100.0


func _on_tended(healer: String, patient: String, amount: int) -> void:
	sim.heal(patient, amount)
	if healer == patient:
		_notify(healer, "You dress your wounds with herbs (+%d)." % amount)
	else:
		_notify(healer, "You tend their wounds (+%d)." % amount)
		_notify(patient, "Someone tends your wounds (+%d)." % amount)


## H: Kräuter für die nächste verletzte Person, sonst für sich selbst
func tend_local() -> void:
	if TradeRules.count(World.state, World.content, Net.local_player_id(), "herbs") < 1:
		_say("You have no herbs. Try the herbalist’s rack.", Color(1, 0.8, 0.5))
		return
	if Net.send_command({"cmd": "tend"}).get("reason", "") == "nobody_hurt":
		_say("Nobody here is hurt.", Color(1, 0.9, 0.7))


func _can_heal(who: String) -> bool:
	return sim != null and not sim.is_down(who) and sim.hp_of(who) < sim.max_hp_of(who)


func _on_game_reset() -> void:
	if bridge != null:
		bridge.rebind(World.state)
	_restored = true
	var me := Net.local_player_id()
	if sim != null:
		for id: String in sim.players:
			sim.give_up(id)
		sim.remove_player(me)
	var player := _local_player()
	if player != null:
		var spawn: Array = _config["player"]["respawn"]
		player.global_position = Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2]))


## Weiches Zielen: zeigt der nächste lebende Gegner in Reichweite ungefähr in Blickrichtung, dreht sich die Figur zu ihm.
## Gibt die Blickrichtung (Drehung um y) zurück, die der Host für den Treffer bekommt.
func _soft_aim(player: Node3D) -> float:
	if player == null or not player.has_method("network_pose"):
		return 0.0
	var yaw := float(player.network_pose()["yaw"])
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var best: Node3D = null
	var best_distance := AIM_RANGE
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.has_method("is_alive") or not enemy.is_alive():
			continue
		var offset: Vector3 = (enemy as Node3D).global_position - player.global_position
		offset.y = 0.0
		var distance := offset.length()
		if distance < best_distance and distance > 0.01 and forward.dot(offset / distance) > AIM_COS:
			best = enemy
			best_distance = distance
	if best == null:
		return yaw
	if player.has_method("face_point"):
		player.face_point(best.global_position)
	return float(player.network_pose()["yaw"])
