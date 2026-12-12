class_name AudioDirector
extends Node
## Musik und Umgebungsgeräusche der 3D-Welt (CC0-Dateien in assets/audio/).
## Musik: Dorf / Tal / Kampf blenden ineinander über. Wind läuft leise durch, Vögel zwitschern in
## zufälligen Abständen. Spricht ein NPC, wird die Musik leiser (Ducking). Eigene Busse "Music" und "Ambient".

const MUSIC_DIR := "res://assets/audio/music/%s.mp3"
const AMBIENT_DIR := "res://assets/audio/ambient/%s.wav"
const SAFE_RADIUS := 8.0  # Dorfmitte (etwas größer als die sichere Zone)
const COMBAT_RANGE := 9.0
const FADE_SPEED := 14.0  # dB pro Sekunde
const SILENT_DB := -60.0

var _tracks := {}  # Name -> AudioStreamPlayer
var _targets := {"village": 0.0, "valley": SILENT_DB, "combat": SILENT_DB}  # Ziel-Lautstärke in dB
var _wind := AudioStreamPlayer.new()
var _bird := AudioStreamPlayer.new()
var _bird_timer := Timer.new()
var _duck := 0.0  # aktuelle Absenkung der Musik in dB (negativ)


func _ready() -> void:
	_ensure_bus("Music")
	_ensure_bus("Ambient")
	Settings.apply()
	for track: String in ["village_inn", "valley_harvest", "combat_feast"]:
		var stream: AudioStream = load(MUSIC_DIR % track) if ResourceLoader.exists(MUSIC_DIR % track) else null
		if stream == null:
			continue
		(stream as AudioStreamMP3).loop = true
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.bus = "Music"
		player.volume_db = SILENT_DB
		add_child(player)
		player.play()
		_tracks[track.get_slice("_", 0)] = player
	_setup_loop(_wind, "wind1", -22.0)
	_bird.bus = "Ambient"
	_bird.volume_db = -14.0
	add_child(_bird)
	add_child(_bird_timer)
	_bird_timer.one_shot = true
	_bird_timer.timeout.connect(_play_bird)
	_bird_timer.start(randf_range(3.0, 8.0))


func _process(delta: float) -> void:
	_choose_music()
	for key: String in _tracks:
		var player: AudioStreamPlayer = _tracks[key]
		var wanted: float = _targets.get(key, SILENT_DB)
		player.volume_db = move_toward(player.volume_db, wanted + _duck_for(key), FADE_SPEED * delta)
	_duck = move_toward(_duck, _wanted_duck(), 30.0 * delta)


## Dorf in der Mitte, Kampfmusik bei lebendem Wolf in der Nähe, sonst Tal
func _choose_music() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var state := "village"
	if player != null:
		var flat := Vector2(player.global_position.x, player.global_position.z)
		state = "village" if flat.length() < SAFE_RADIUS else "valley"
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.has_method("is_alive") and enemy.is_alive() and (enemy as Node3D).global_position.distance_to(player.global_position) < COMBAT_RANGE and flat.length() >= SAFE_RADIUS - 2.0:
				state = "combat"
	for key: String in _targets:
		_targets[key] = 0.0 if key == state else SILENT_DB


func _duck_for(key: String) -> float:
	return _duck if key != "combat" else _duck * 0.5


func _wanted_duck() -> float:
	var speech := get_tree().get_first_node_in_group("speech_player") as SpeechPlayer
	if speech != null and speech.is_speaking():
		return -9.0
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return -3.0 if box != null and box.is_open else 0.0


func _setup_loop(player: AudioStreamPlayer, file: String, volume: float) -> void:
	if not ResourceLoader.exists(AMBIENT_DIR % file):
		return
	player.stream = load(AMBIENT_DIR % file)
	player.bus = "Ambient"
	player.volume_db = volume
	player.finished.connect(player.play)  # Endlosschleife
	add_child(player)
	player.play()


func _play_bird() -> void:
	var file := "bird%d" % (randi() % 3 + 1)
	if ResourceLoader.exists(AMBIENT_DIR % file):
		_bird.stream = load(AMBIENT_DIR % file)
		_bird.pitch_scale = randf_range(0.9, 1.1)
		_bird.play()
	_bird_timer.start(randf_range(6.0, 16.0))


static func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")
