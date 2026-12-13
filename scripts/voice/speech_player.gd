class_name SpeechPlayer
extends Node
## Spricht NPC-Antworten Satz für Satz: Satz 1 läuft, während Satz 2 entsteht.
## Verstummt, wenn das Gespräch endet oder der Spieler selbst spricht/sendet.

var _player := AudioStreamPlayer.new()
var _queue: Array[AudioStreamWAV] = []
var _generation := 0  # erkennt abgebrochene Ausgaben


func _ready() -> void:
	add_to_group("speech_player")
	if AudioServer.get_bus_index("Speech") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Speech")
	Settings.apply()
	_player.bus = "Speech"
	add_child(_player)
	_player.finished.connect(_play_next)
	_connect_box.call_deferred()
	Net.voice_chunk.connect(play_wav)


func say(text: String, voice: String) -> void:
	stop()
	var generation := _generation
	var started := Time.get_ticks_msec()
	var first := true
	for sentence in TextToSpeech.speech_units(text):
		var request := TtsRequest.new()
		request.text = sentence
		request.voice = voice
		var result: TtsResult = await AI.voice.synthesize(request)
		if generation != _generation:
			return
		if not result.ok:
			print("SpeechPlayer: %s" % result.error_message)  # Text steht trotzdem da
			return
		var stream := WavStream.speech(result.wav)
		if stream == null:
			print("SpeechPlayer: unreadable audio")
			return
		if first:
			print("SpeechPlayer: first sound after %d ms" % (Time.get_ticks_msec() - started))
			first = false
		_queue.append(stream)
		if not _player.playing:
			_play_next()


func stop() -> void:
	_generation += 1
	_queue.clear()
	_player.stop()


func _play_next() -> void:
	if _queue.is_empty():
		return
	_player.stream = _queue.pop_front()
	_player.play()


func _connect_box() -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box == null:
		return
	box.closed.connect(stop)
	box.talk_pressed.connect(stop)
	box.message_submitted.connect(func(_id: int, _text: String) -> void: stop())


## Koop-Client: Der Host schickt fertige Sätze (WAV), hier wird nur abgespielt.
func play_wav(wav: PackedByteArray) -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box != null and not box.is_open:
		return  # Gespräch ist schon zu: späte Sätze verwerfen
	var stream := WavStream.speech(wav)
	if stream == null:
		return
	_queue.append(stream)
	if not _player.playing:
		_play_next()


## Läuft gerade Sprache (oder wartet ein Satz)?
func is_speaking() -> bool:
	return _player.playing or not _queue.is_empty()
