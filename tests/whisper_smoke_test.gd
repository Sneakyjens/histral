extends Node
## Live-Test der Spracherkennung (braucht models/whisper/, startet den Server selbst):
##   godot --headless --path . res://tests/whisper_smoke_test.tscn
## Läuft NICHT automatisch. Nutzt die Testaufnahme models/whisper/test_tom.wav.

const WAV_PATH := "res://models/whisper/test_tom.wav"

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	var path := ProjectSettings.globalize_path(WAV_PATH)
	if not FileAccess.file_exists(path):
		print("SKIP  no test recording at %s" % path)
		get_tree().quit(0)
		return
	AI.set_stt_adapter("whisper_server")
	var stt := AI.speech as WhisperServerStt

	var started := Time.get_ticks_msec()
	await stt.warm_up()
	print("INFO  warm-up took %d ms" % (Time.get_ticks_msec() - started))
	_check("server available after warm-up", await stt.is_available())

	var request := SttRequest.new()
	request.samples = _read_samples(path)
	for use_hints: bool in [false, true]:
		stt.use_hints = use_hints
		request.hint_words = ["Elda"]
		var result: SttResult = await stt.transcribe(request)
		print("INFO  hints=%s: '%s' (%d ms) %s" % [use_hints, result.text, result.latency_ms, result.error_message])
		_check("recognized Tom (hints=%s)" % use_hints, result.ok and result.text.contains("Tom"))

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Samples aus einer 16-kHz-Mono-WAV lesen (sucht den "data"-Block).
func _read_samples(path: String) -> PackedInt32Array:
	var bytes := FileAccess.get_file_as_bytes(path)
	var offset := 12
	while offset + 8 <= bytes.size():
		var chunk := bytes.slice(offset, offset + 4).get_string_from_ascii()
		var size := bytes.decode_u32(offset + 4)
		if chunk == "data":
			var samples := PackedInt32Array()
			samples.resize(mini(size, bytes.size() - offset - 8) / 2)
			for i in samples.size():
				samples[i] = bytes.decode_s16(offset + 8 + i * 2)
			return samples
		offset += 8 + size + (size % 2)
	return PackedInt32Array()
