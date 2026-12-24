extends Node
## Test der Sprachausgabe-Schnittstelle (ohne Modell, ohne Fenster):
##   godot --headless --path . res://tests/tts_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	var split := TextToSpeech.split_sentences("Tom. A new face in our valley! What brings you here?")
	_check("splits into three sentences", split.size() == 3 and split[0] == "Tom." and split[2] == "What brings you here?")
	_check("text without punctuation stays whole", Array(TextToSpeech.split_sentences("hello there")) == ["hello there"])
	_check("ellipsis stays with its sentence", TextToSpeech.split_sentences("Well... go.").size() == 2)
	_check("empty text gives nothing", TextToSpeech.split_sentences("  ").is_empty())

	_check("a short reaction keeps its intonation", Array(TextToSpeech.speech_units("No. I didn’t see him.")) == ["No. I didn't see him."])
	_check("long answers can still stream", TextToSpeech.speech_units("I carried that sack home from the mill this morning. It felt much lighter than the last one.").size() == 2)
	var tts := MockTts.new()
	add_child(tts)
	var request := TtsRequest.new()
	request.text = "The wind is cold."
	request.voice = "elda"
	var result: TtsResult = await tts.synthesize(request)
	_check("mock returns a wav", result.ok and result.wav.slice(0, 4).get_string_from_ascii() == "RIFF")
	_check("mock records voice and text", Array(tts.spoken) == ["elda: The wind is cold."])
	request.text = " "
	result = await tts.synthesize(request)
	_check("empty text rejected", result.error == TtsResult.ErrorKind.EMPTY_TEXT)
	request.text = "Hi."
	tts.simulate_failure = true
	result = await tts.synthesize(request)
	_check("failure reported, no crash", not result.ok and result.error == TtsResult.ErrorKind.UNAVAILABLE)

	# WAV lesen, auch mit falscher Länge im Kopf (streamender Server)
	var samples := PackedInt32Array()
	samples.resize(2400)
	var wav := WavEncoder.encode(samples, 24000)
	wav.encode_u32(4, 2000000036)
	wav.encode_u32(40, 2000000000)
	var stream := WavStream.from_bytes(wav)
	_check("wav with wrong length is readable", stream != null and stream.mix_rate == 24000 and stream.data.size() == 4800)
	_check("garbage is rejected", WavStream.from_bytes("not a wav".to_utf8_buffer()) == null)

	samples.resize(24000)
	samples[1000] = 10000
	samples[22800] = 10000
	var shorter := WavStream.speech(WavEncoder.encode(samples,24000))
	_check("speech keeps both peaks but trims a long silence",shorter.data.size() < 28000 and shorter.data.decode_s16(2000) == 10000 and shorter.data.decode_s16(shorter.data.size()-2400) == 10000)
	_pieces()
	await _player()
	await _service()
	# Stimmen: nur erlaubte
	var pocket := PocketTts.new()
	pocket.voices = {"default": "alba", "elda": "caro_davy", "bad": "cosette"}
	_check("logical voice is mapped", pocket.resolve_voice("elda") == "caro_davy")
	_check("unknown voice uses default", pocket.resolve_voice("nobody") == "alba")
	_check("non-commercial voice is blocked", pocket.resolve_voice("bad") == "alba")
	pocket.free()

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Geräusch mit Pausen, wie Sprache: [laut?, Millisekunden]
func _sound(parts: Array, rate := 24000) -> PackedByteArray:
	var samples := PackedInt32Array()
	for part: Array in parts:
		for i in int(part[1]) * rate / 1000:
			samples.append(int(sin(samples.size() * 0.3) * 9000.0) + 200 if part[0] else 20)
	return WavEncoder.encode(samples, rate)


## Stückweise angenommen klingt es genau wie im Ganzen
func _pieces() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for parts: Array in [[[false, 300], [true, 400], [false, 900], [true, 200], [false, 500]], [[true, 100], [false, 120], [true, 90]], [[false, 60], [true, 300], [false, 470], [true, 50], [false, 210]], [[false, 700]], [[false, 50], [true, 20], [false, 460], [true, 20], [false, 220]]]:
		var wav := _sound(parts)
		wav.encode_u32(40, 2000000000)
		var whole := WavStream.speech(wav).data
		var same := true
		for turn in 6:
			var pieces := SpeechPieces.new()
			var joined := PackedByteArray()
			var at := 0
			while at < wav.size():
				var next := mini(wav.size(), at + rng.randi_range(1, [30, 700, 3841, 9000, 50000, 44][turn]))
				var piece := pieces.feed(wav.slice(at, next))
				if not piece.is_empty():
					joined.append_array(WavStream.from_bytes(piece).data)
				at = next
			var last := pieces.finish()
			if not last.is_empty():
				joined.append_array(WavStream.from_bytes(last).data)
			same = same and joined == whole
		_check("pieces add up to the same sound (%d ms)" % (whole.size() / 48), same)
	var early := SpeechPieces.new()
	_check("the first word does not wait for the sentence", not early.feed(_sound([[true, 3000]]).slice(0, 44 + 3840)).is_empty())
	var bad := SpeechPieces.new()
	_check("garbage gives no sound", bad.feed("not a wav, sorry".to_utf8_buffer()).is_empty() and bad.broken and bad.finish().is_empty())


## Der Spieler hört Stücke, bis sie zu Ende sind, und nichts mehr nach einem Abbruch
func _player() -> void:
	var speaker := SpeechPlayer.new()
	add_child(speaker)
	var piece := _sound([[true, 160]])
	speaker.play_piece(piece, true)
	_check("a single short piece waits for more", speaker.is_speaking() and not speaker._player.playing)
	speaker.play_piece(piece, false)
	_check("then the voice begins", speaker._player.playing)
	speaker.play_piece(piece, false)
	var began := Time.get_ticks_msec()
	while speaker.is_speaking() and Time.get_ticks_msec() - began < 3000:
		await get_tree().process_frame
	var lasted := Time.get_ticks_msec() - began
	_check("and ends after the last piece (%d ms)" % lasted, lasted > 350 and lasted < 1500)
	speaker.play_piece(piece, true)
	speaker.play_piece(piece, false)
	speaker.stop()
	speaker.play_piece(piece, false)
	_check("the rest of a broken-off answer stays silent", not speaker.is_speaking())
	speaker.play_piece(piece, true)
	_check("the next answer is heard", speaker.is_speaking())
	await get_tree().create_timer(0.3).timeout
	_check("even a very short one", speaker._player.playing)
	speaker.stop()
	var long := _sound([[true, 2600]])
	speaker.play_piece(long, true)
	_check("a long piece does not overflow the output", speaker._queue.size() == 1 and speaker._player.playing)
	began = Time.get_ticks_msec()
	while speaker.is_speaking() and Time.get_ticks_msec() - began < 6000:
		await get_tree().process_frame
	lasted = Time.get_ticks_msec() - began
	_check("and is played to the end (%d ms)" % lasted, lasted > 2400 and lasted < 4000)
	speaker.queue_free()


## Nachgestellter Stimmdienst: erste Hälfte sofort, zweite nach 0,4 s
func _service() -> void:
	var door := TCPServer.new()
	var port := 7841
	while door.listen(port, "127.0.0.1") != OK and port < 7860:
		port += 1
	var pocket := PocketTts.new()
	pocket.port = port
	add_child(pocket)
	var wav := _sound([[true, 1000]])
	for way: String in ["good", "refused", "cut off", "silent"]:
		pocket.timeout_sec = 1.0 if way == "silent" else 5.0
		var arrived := []
		var began := Time.get_ticks_msec()
		var request := TtsRequest.new()
		request.text = "Hello."
		request.on_piece = func(_piece: PackedByteArray) -> void: arrived.append(Time.get_ticks_msec() - began)
		_answer(door, wav, way)
		var result: TtsResult = await pocket.synthesize(request)
		var took := Time.get_ticks_msec() - began
		match way:
			"good":
				_check("the voice is heard while it is being made (%s of %d ms)" % [arrived, took], result.ok and result.wav == wav and arrived.size() >= 2 and arrived[0] < 300 and took >= 380)
			"refused":
				_check("an error page is not played", not result.ok and result.error == TtsResult.ErrorKind.HTTP and arrived.is_empty())
			"cut off":
				_check("a broken line is reported", not result.ok and result.error == TtsResult.ErrorKind.UNAVAILABLE)
			"silent":
				_check("a silent service runs into the time limit", not result.ok and result.error == TtsResult.ErrorKind.TIMEOUT and took < 2000)
	door.stop()
	var nobody: TtsResult = await pocket._generate("Hello.", "alba", 1.0)
	_check("no service, no crash (%s)" % nobody.error_message, not nobody.ok and nobody.error in [TtsResult.ErrorKind.UNAVAILABLE, TtsResult.ErrorKind.TIMEOUT])  # Windows meldet die Ablehnung erst spät
	pocket.queue_free()


func _answer(door: TCPServer, wav: PackedByteArray, way: String) -> void:
	while not door.is_connection_available():
		await get_tree().process_frame
	var line := door.take_connection()
	await get_tree().create_timer(0.05).timeout
	if way == "silent":
		await get_tree().create_timer(1.5).timeout
		return
	if way == "refused":
		line.put_data("HTTP/1.1 500 Oops\r\nContent-Length: 4\r\n\r\nOops".to_ascii_buffer())
		await get_tree().create_timer(0.3).timeout
		return
	line.put_data("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n".to_ascii_buffer())
	var half := wav.size() / 2
	_put(line, wav.slice(0, half))
	await get_tree().create_timer(0.4).timeout
	if way == "good":
		_put(line, wav.slice(half))
		line.put_data("0\r\n\r\n".to_ascii_buffer())
		await get_tree().create_timer(0.2).timeout


func _put(line: StreamPeerTCP, bytes: PackedByteArray) -> void:
	line.put_data(("%x\r\n" % bytes.size()).to_ascii_buffer())
	line.put_data(bytes)
	line.put_data("\r\n".to_ascii_buffer())
