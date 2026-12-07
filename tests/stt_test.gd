extends Node
## Test der Spracherkennungs-Schnittstelle (ohne Modell, ohne Fenster):
##   godot --headless --path . res://tests/stt_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _tone(seconds: float, amplitude: int) -> PackedInt32Array:
	var samples := PackedInt32Array()
	samples.resize(int(seconds * SttRequest.SAMPLE_RATE))
	for i in samples.size():
		samples[i] = int(sin(i * 0.1) * amplitude)
	return samples


func _ready() -> void:
	var stt := MockStt.new()
	add_child(stt)
	var request := SttRequest.new()

	request.samples = _tone(1.0, 8000)
	_check("duration 1.0 s", is_equal_approx(request.duration_sec(), 1.0))
	var result: SttResult = await stt.transcribe(request)
	_check("normal recording recognized", result.ok and result.text == "Hi, I'm Tom.")

	request.samples = _tone(0.1, 8000)
	result = await stt.transcribe(request)
	_check("too short rejected", not result.ok and result.error == SttResult.ErrorKind.TOO_SHORT)

	request.samples = _tone(1.0, 100)
	result = await stt.transcribe(request)
	_check("silence rejected", not result.ok and result.error == SttResult.ErrorKind.SILENT)

	request.samples = PackedInt32Array()
	result = await stt.transcribe(request)
	_check("empty recording rejected", not result.ok)

	request.samples = _tone(1.0, 8000)
	stt.simulate_failure = true
	result = await stt.transcribe(request)
	_check("failure reported, no crash", not result.ok and result.error == SttResult.ErrorKind.UNAVAILABLE)

	# WAV-Verpackung
	var samples := PackedInt32Array([0, 1000, -1000, 32767, -32768])
	var wav := WavEncoder.encode(samples)
	_check("wav size = 44 + 2 per sample", wav.size() == 44 + samples.size() * 2)
	_check("wav header RIFF/WAVE", wav.slice(0, 4).get_string_from_ascii() == "RIFF" and wav.slice(8, 12).get_string_from_ascii() == "WAVE")
	_check("wav sample rate 16000", wav.decode_u32(24) == 16000)
	_check("wav mono, 16 bit", wav.decode_u16(22) == 1 and wav.decode_u16(34) == 16)
	_check("wav data size", wav.decode_u32(40) == samples.size() * 2)
	_check("wav samples round trip", wav.decode_s16(44 + 2) == 1000 and wav.decode_s16(44 + 4) == -1000 and wav.decode_s16(44 + 8) == -32768)

	# Umrechnen auf 16 kHz
	var mono := PackedFloat32Array()
	mono.resize(48000)
	mono.fill(0.5)
	var down := VoiceRecorder.resample_to_16k(mono, 48000.0)
	_check("48 kHz -> 16 kHz: one second stays one second", down.size() == 16000 and down[100] == 16384)
	_check("44.1 kHz -> 16 kHz", absi(VoiceRecorder.resample_to_16k(mono.slice(0, 44100), 44100.0).size() - 16000) <= 1)

	# Whisper-Adapter: Textbereinigung und Anfrage-Aufbau
	_check("transcript cleaned", WhisperServerStt.clean_transcript(" Hi, I'm Tom.\n Is Elda up there?\n") == "Hi, I'm Tom. Is Elda up there?")
	_check("noise markers removed", WhisperServerStt.clean_transcript(" [BLANK_AUDIO] (wind blowing) ") == "")
	var body := WhisperServerStt.build_multipart({"temperature": "0"}, wav).get_string_from_ascii()
	_check("multipart has field and file", body.contains("name=\"temperature\"") and body.contains("filename=\"speech.wav\""))

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
