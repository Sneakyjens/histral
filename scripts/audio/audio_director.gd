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
var _inside := false
var _hearth: AudioStreamPlayer3D
var _mill: AudioStreamPlayer3D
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
	_setup_village()
	_bird.bus = "Ambient"
	_bird.volume_db = -14.0
	add_child(_bird)
	add_child(_bird_timer)
	_bird_timer.one_shot = true
	_bird_timer.timeout.connect(_play_bird)
	_bird_timer.start(randf_range(3.0, 8.0))


func _process(delta: float) -> void:
	_choose_music()
	_wind.volume_db = move_toward(_wind.volume_db,-42.0 if _inside else -22.0,delta*25.0)
	_bird.volume_db = move_toward(_bird.volume_db,-38.0 if _inside else -14.0,delta*29.0)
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
		_inside = player.indoors
		var flat := Vector2(player.global_position.x, player.global_position.z)
		state = "village" if _inside or flat.length() < SAFE_RADIUS else "valley"
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not _inside and enemy.has_method("is_alive") and enemy.is_alive() and (enemy as Node3D).global_position.distance_to(player.global_position) < COMBAT_RANGE and flat.length() >= SAFE_RADIUS - 2.0:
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
	if _inside or World.hour() < 5.0 or World.hour() >= 20.0:
		_bird_timer.start(8.0)
		return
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


func _source(point: Vector3, sound: AudioStream, volume: float, reach: float) -> AudioStreamPlayer3D:
	var node := AudioStreamPlayer3D.new()
	node.bus = "Ambient"
	node.stream = sound
	node.position = point
	node.max_distance = reach
	node.unit_size = 1.7
	node.volume_db = volume
	add_child(node)
	return node


func _setup_village() -> void:
	for room in get_tree().get_nodes_in_group("village_rooms"):
		var point: Vector3 = room.to_global(Vector3(0,1.3,-1.1))
		if room.shop == "Inn":
			_hearth = _source(point,load(AMBIENT_DIR%"fire"),-10.0,5.5)
			_hearth.finished.connect(_hearth.play)
			_hearth.play()
		if room.shop == "Mill":
			_mill = _source(point,_timber_loop(),-14.0,10.0)
			_mill.play()
	var well := get_tree().get_first_node_in_group("village_well")
	if well != null:
		var water := _source(Terrain3D.WELL+Vector3.UP,_water(),-12.0,6.0)
		well.splash.connect(water.play)


## Die beiden Nocken der Mühle schlagen zeitversetzt auf Holz.
func _timber_loop() -> AudioStreamWAV:
	var sound := Sfx._thump(0.27,124,59,0.44,0.21)
	var data := sound.data
	data.resize(int(0.73*Sfx.RATE)*2)
	data.append_array(Sfx._thump(0.16,166,75,0.23,0.15).data)
	data.resize(int(1.71*Sfx.RATE)*2)
	sound.data = data
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = data.size()/2
	return sound


func _water() -> AudioStreamWAV:
	var sound := Sfx._noise(0.64,1950,0.19,0.28)
	var data := sound.data
	for j in 9:
		var tone := Sfx._thump(0.065,380+(j*317)%560,1100+(j*91)%420,0.07,0.04).data
		var offset := 2*int((0.065+j*j*0.0071)*Sfx.RATE)
		for i in range(0,tone.size(),2):
			if offset+i+1 < data.size():
				data.encode_s16(offset+i,data.decode_s16(offset+i)+tone.decode_s16(i))
	sound.data = data
	return sound
