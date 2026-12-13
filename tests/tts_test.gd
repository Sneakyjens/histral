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
	# Stimmen: nur erlaubte
	var pocket := PocketTts.new()
	pocket.voices = {"default": "alba", "elda": "caro_davy", "bad": "cosette"}
	_check("logical voice is mapped", pocket.resolve_voice("elda") == "caro_davy")
	_check("unknown voice uses default", pocket.resolve_voice("nobody") == "alba")
	_check("non-commercial voice is blocked", pocket.resolve_voice("bad") == "alba")
	pocket.free()

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
