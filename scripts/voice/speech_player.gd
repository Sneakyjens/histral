class_name SpeechPlayer
extends Node
## Spricht NPC-Antworten, sobald die ersten Tonstücke da sind. Der Rest entsteht, während die Stimme schon läuft.
## Verstummt, wenn das Gespräch endet oder der Spieler selbst spricht/sendet.

const LEAD_SECONDS := 0.2  # so viel Ton muss da sein, bevor es losgeht, damit keine Lücke entsteht
const LEAD_WAIT_MSEC := 200  # bei sehr kurzen Antworten nicht länger warten
const BUFFER_SECONDS := 1.0  # überbrückt Ruckler des Spiels

var _player := AudioStreamPlayer.new()
var _queue: Array[Dictionary] = []  # {rate, frames}, noch nicht im Ausgabepuffer
var _capacity := 0
var _first_at := 0  # wann das erste wartende Stück kam
var _empty_at := 0
var _late_talk := false  # Reste einer abgebrochenen Antwort vom Host überhören
var _generation := 0  # erkennt abgebrochene Ausgaben


func _ready() -> void:
	add_to_group("speech_player")
	if AudioServer.get_bus_index("Speech") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Speech")
	Settings.apply()
	_player.bus = "Speech"
	add_child(_player)
	_connect_box.call_deferred()
	Net.voice_chunk.connect(play_piece)


func say(text: String, voice: String) -> void:
	stop()
	var generation := _generation
	var started := Time.get_ticks_msec()
	var heard := [false]
	for sentence in TextToSpeech.speech_units(text):
		var request := TtsRequest.new()
		request.text = sentence
		request.voice = voice
		request.on_piece = func(piece: PackedByteArray) -> void:
			if generation != _generation or not _append(piece):
				return
			if not heard[0]:
				heard[0] = true
				print("SpeechPlayer: first sound after %d ms" % (Time.get_ticks_msec() - started))
		var result: TtsResult = await AI.voice.synthesize(request)
		if generation != _generation:
			return
		if not result.ok:
			print("SpeechPlayer: %s" % result.error_message)  # Text steht trotzdem da
			return


func stop() -> void:
	_generation += 1
	_late_talk = true
	_queue.clear()
	_player.stop()


func _connect_box() -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box == null:
		return
	box.closed.connect(stop)
	box.talk_pressed.connect(stop)
	box.message_submitted.connect(func(_id: int, _text: String) -> void: stop())


## Koop-Client: Der Host schickt fertige Tonstücke (WAV), hier wird nur abgespielt.
func play_piece(wav: PackedByteArray, first: bool) -> void:
	if first:
		_late_talk = false
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if _late_talk or (box != null and not box.is_open):
		return  # abgebrochen oder Gespräch schon zu
	_append(wav)


func _append(wav: PackedByteArray) -> bool:
	var stream := WavStream.from_bytes(wav)
	if stream == null:
		return false
	var step := 4 if stream.stereo else 2
	var frames := PackedVector2Array()
	frames.resize(stream.data.size() / step)
	for i in frames.size():
		var left := stream.data.decode_s16(i * step) / 32768.0
		frames[i] = Vector2(left, stream.data.decode_s16(i * step + 2) / 32768.0 if stream.stereo else left)
	if _queue.is_empty():
		_first_at = Time.get_ticks_msec()
	_queue.append({"rate": stream.mix_rate, "frames": frames})
	_feed()
	return true


func _process(_delta: float) -> void:
	_feed()


func _feed() -> void:
	if not _player.playing:
		if _queue.is_empty() or (_waiting_seconds() < LEAD_SECONDS and Time.get_ticks_msec() - _first_at < LEAD_WAIT_MSEC):
			return
		var output := AudioStreamGenerator.new()
		output.mix_rate = _queue[0]["rate"]
		output.buffer_length = BUFFER_SECONDS
		_player.stream = output
		_player.play()
		_capacity = _output().get_frames_available()
		_empty_at = 0
	var output := _output()
	if output == null:
		return
	while not _queue.is_empty() and float(_queue[0]["rate"]) == (_player.stream as AudioStreamGenerator).mix_rate:
		var frames: PackedVector2Array = _queue[0]["frames"]
		var room := mini(output.get_frames_available(), frames.size())
		if room <= 0:
			return
		output.push_buffer(frames.slice(0, room))
		_empty_at = 0
		if room < frames.size():
			_queue[0]["frames"] = frames.slice(room)
			return
		_queue.pop_front()
	# Alles übergeben: noch ausklingen lassen, dann ist die Stimme fertig
	if output.get_frames_available() >= _capacity:
		if _empty_at == 0:
			_empty_at = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - _empty_at > 150:
			_player.stop()


func _output() -> AudioStreamGeneratorPlayback:
	return _player.get_stream_playback() as AudioStreamGeneratorPlayback if _player.playing else null


func _waiting_seconds() -> float:
	var seconds := 0.0
	for piece in _queue:
		seconds += float(piece["frames"].size()) / float(piece["rate"])
	return seconds


## Läuft gerade Sprache (oder wartet ein Stück)?
func is_speaking() -> bool:
	return _player.playing or not _queue.is_empty()
