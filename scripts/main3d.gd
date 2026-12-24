extends Node3D
## Einstieg der 3D-Probeszene. F3 zeigt Bildrate und Grafikspeicher des Spiels.
## Messlauf: "-- stats=<Sekunden>" schreibt alle 10 s Werte in die Konsole und beendet das Spiel.

@onready var _stats: Label = $HUD/Stats
var _elapsed := 0.0
var _run_time := 0.0
var _measure_seconds := 0.0
var _next_print := 10.0
var _net_port := Net.DEFAULT_PORT


func _ready() -> void:
	World.set_in_menu(false)
	Net.default_spawn = $Player.global_position
	if ServerArgs.active():
		_open_server()
		return
	if Net.welcome.get("pos") is Vector3:
		$Player.global_position = Net.welcome["pos"]
	print("The Valley That Remembers (3D): started")
	_setup_toast()
	_setup_bag()
	_add_village()
	add_child(PauseMenu.new())
	add_child(AudioDirector.new())
	$HUD.add_child(Guide.new())
	$HUD.add_child(SocialPanel.new())
	$HUD.add_child(ChatPanel.new())
	$HUD.add_child(BarterPanel.new())
	$HUD/Hint.visible = false  # ersetzt durch Tastenleiste unten rechts
	# Zuerst der Port: Er gilt auch, wenn er hinter "host" oder "join" steht
	_net_port = int(ServerArgs.value("port", str(_net_port)))
	for arg in OS.get_cmdline_user_args():
		if arg == "host":
			Net.host(_net_port)
		elif arg.begins_with("join="):
			Net.join(arg.trim_prefix("join="), _net_port)
		elif arg.begins_with("name="):
			Net.local_name = arg.trim_prefix("name=")
		elif arg.begins_with("stats="):
			_measure_seconds = float(arg.trim_prefix("stats="))
	if Net.role != Net.Role.CLIENT:
		AI.warm_up_all()  # nur wer die KI hostet (Solo/Host) lädt die Modelle


func _open_server() -> void:
	# Niemand spielt hier: ohne Spielfigur, Anzeige und Ton
	$Player.remove_from_group("player")
	$Player.free()
	_add_village()
	var opened: bool = World.open_server_world(ServerArgs.world_path())
	if not opened or Net.serve(int(ServerArgs.value("port", str(Net.DEFAULT_PORT))), int(ServerArgs.value("max", "16"))) != OK:
		push_error("Server not started. " + ("The port is busy." if opened else "The saved valley cannot be read and was left untouched."))
		get_tree().quit(1)
		return
	Engine.max_fps = 60  # sonst rechnet ein Server ohne Bild einen Kern voll aus
	AI.warm_up_all()
	var every := float(ServerArgs.value("report", "0"))
	if every > 0.0:
		var clock := Timer.new()
		add_child(clock)
		clock.timeout.connect(_report_load.bind(every))
		clock.start(every)


var _sent_before := 0
var _frame_at := 0
var _longest := 0  # längster Schritt seit der letzten Meldung (msec); Aussetzer spüren alle


## report=<Sekunden>: Last des Servers in der Konsole
func _report_load(every: float) -> void:
	var step := (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	print("LOAD players=%d step_ms=%.2f out_kb_s=%.1f memory_mb=%.0f longest_ms=%d" % [Net.players.size(), step, (Net.sent_bytes - _sent_before) / 1024.0 / every, OS.get_static_memory_usage() / 1048576.0, _longest])
	_longest = 0
	_sent_before = Net.sent_bytes


## Was die Welt auch ohne Zuschauer braucht
func _add_village() -> void:
	add_child(preload("res://scripts/art3d/mill_scales.gd").new())
	add_child(preload("res://scripts/art3d/village_well.gd").new())
	add_child(preload("res://scripts/art3d/village_projects.gd").new())
	var residents := preload("res://scripts/npc/resident_director.gd").new()
	residents.name = "Residents"  # RPC-Pfad: muss auf Server und Client gleich heißen
	add_child(residents)
	add_child(preload("res://scripts/world/land_director.gd").new())
	add_child(preload("res://scripts/world/pact_director.gd").new())
	add_child(preload("res://scripts/world/bakery.gd").new())
	add_child(preload("res://scripts/art3d/woodland_pickup.gd").new())


func _process(delta: float) -> void:
	if Net.dedicated:
		_longest = maxi(_longest, Time.get_ticks_msec() - _frame_at)
		_frame_at = Time.get_ticks_msec()
		return
	_watch_calm()
	_run_time += delta
	if _measure_seconds > 0.0 and _run_time >= _next_print:
		_next_print += 10.0
		print("STATS t=%ds %s" % [int(_run_time), _stats_text()])
		if _run_time >= _measure_seconds:
			get_tree().quit()
	_elapsed += delta
	if _elapsed < 0.5 or not _stats.visible:
		return
	_elapsed = 0.0
	_stats.text = _stats_text()


func _stats_text() -> String:
	var video_mb := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
	return "%d FPS   video memory used by the game: %.0f MB" % [Engine.get_frames_per_second(), video_mb]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		_stats.visible = not _stats.visible


# --- Hinweis bei neuem/erledigtem Auftrag ---

var _toast := HudLabel.new(UiTheme.BODY, UiTheme.CHALK, HORIZONTAL_ALIGNMENT_CENTER)


func _setup_toast() -> void:
	$HUD.add_child(_toast)
	_toast.place(Control.PRESET_CENTER_TOP, Vector2(0, 60))
	_toast.visible = false
	World.quest_event.connect(_on_quest_event)


func _on_quest_event(quest_id: String, status: String) -> void:
	var title := str(World.content.quests.get(quest_id, {}).get("title", quest_id))
	_toast.text = ("New task: " if status == "started" else "Task done: ") + title + "   [J]"
	_toast.visible = true
	await get_tree().create_timer(5.0).timeout
	_toast.visible = false


# --- Münzen (unten links) ---

const HUD_LEFT := 24.0
const BAR_WIDTH := 240.0

var _bag := HudLabel.new(UiTheme.BODY)


func _setup_bag() -> void:
	_bag.plain = true
	$HUD.add_child(_bag)
	_bag.add_to_group("hud_calm")
	_bag.place(Control.PRESET_BOTTOM_LEFT, Vector2(HUD_LEFT + BAR_WIDTH, 38))  # rechtsbündig über dem Lebensbalken
	_bag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bag.offset_right = _bag.offset_left
	World.changed.connect(_refresh_bag)
	_refresh_bag()


func _refresh_bag() -> void:
	_bag.text = "%d coins" % TradeRules.coins(World.state, World.content, Net.local_player_id())


var _calm := false


## Wer liest oder spricht, braucht die Spielansicht nicht: alles in "hud_calm" tritt zurück
func _watch_calm() -> void:
	var book := get_tree().get_first_node_in_group("blocks_pause") as Control
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var menu := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	var barter := get_tree().get_first_node_in_group("barter_panel") as BarterPanel
	var calm := (book != null and book.visible) or (box != null and box.is_open) or (menu != null and menu.is_open()) or (barter != null and barter.is_open())
	if calm != _calm:
		_calm = calm
		get_tree().call_group("hud_calm", "set_modulate", Color.TRANSPARENT if calm else Color.WHITE)


var _survey_time := 0.0


func _physics_process(delta: float) -> void:
	if not Net.is_authority():
		return
	_survey_time -= delta
	if _survey_time > 0:
		return
	_survey_time = 0.25
	var positions := {}
	if has_node("Player"):
		positions[Net.local_player_id()] = $Player.global_position
	var poses: Dictionary = $PlayerSync.remote_poses()
	for who in poses:
		positions[who] = poses[who].pos
	World.explore_positions(positions)
	World.survey_positions(positions)
