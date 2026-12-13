extends Node
## Live-Messung der ganzen Kette (braucht Ollama und models/):
##   godot --headless --path . --quit-after 36000 res://tests/voice_chain_test.tscn
## Aufnahme -> Spracherkennung -> Elda (Sprachmodell) -> erster gesprochener Satz.

const WAV_PATH := "res://models/whisper/test_tom.wav"


func _ready() -> void:
	AI.set_adapter("ollama")
	AI.set_stt_adapter("whisper_server")
	AI.set_tts_adapter("pocket_tts")
	await AI.text.warm_up()
	await AI.speech.warm_up()
	await AI.voice.warm_up()

	var elda: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/elda.json"))
	var fallbacks: Array[String] = ["..."]
	var brain := NpcBrain.new("Elda", elda["persona"], elda["speech_style"], fallbacks)
	var recording := SttRequest.new()
	var wav := WavStream.from_bytes(FileAccess.get_file_as_bytes(ProjectSettings.globalize_path(WAV_PATH)))
	if wav == null:
		print("SKIP  no test recording")
		get_tree().quit(0)
		return
	for i in wav.data.size() / 2:
		recording.samples.append(wav.data.decode_s16(i * 2))

	var failures := 0
	var totals: Array[int] = []
	for run in 3:
		brain.begin_conversation()
		var t0 := Time.get_ticks_msec()
		var heard: SttResult = await AI.speech.transcribe(recording)
		var t1 := Time.get_ticks_msec()
		var reply: Dictionary = await brain.ask(AI.text, heard.text)
		var t2 := Time.get_ticks_msec()
		var request := TtsRequest.new()
		var sentences := TextToSpeech.speech_units(str(reply["say"]))
		if sentences.is_empty() or reply["fallback"] or not heard.ok:
			print("FAIL  run %d: STT ok=%s, fallback=%s, sentences=%d" % [run + 1, heard.ok, reply["fallback"], sentences.size()])
			failures += 1
			continue
		request.text = sentences[0]
		request.voice = str(elda["voice"])
		var spoken: TtsResult = await AI.voice.synthesize(request)
		var t3 := Time.get_ticks_msec()
		var ok: bool = heard.ok and not reply["fallback"] and spoken.ok and WavStream.from_bytes(spoken.wav) != null
		failures += 0 if ok else 1
		totals.append(t3 - t0)
		print("%s  run %d: hear %d ms + think %d ms + speak %d ms = %d ms  \"%s\" %s" % ["PASS" if ok else "FAIL", run + 1, t1 - t0, t2 - t1, t3 - t2, t3 - t0, request.text, spoken.error_message])
	totals.sort()
	print("RESULT: %d failure(s), completed %d/3" % [failures, totals.size()])
	if totals.size() == 3:
		print("Median %d ms until first sound" % totals[1])
	get_tree().quit(1 if failures > 0 else 0)
