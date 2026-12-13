extends Node
## Live-Messung, braucht models/tts: passt ein Satz am Brunnen in seine vier Sekunden?


func _ready() -> void:
	AI.set_tts_adapter("pocket_tts")
	await AI.voice.warm_up()
	for line in [["elda","Someone left me a loaf from the shared oven."],["mira","Was it any good? You’re a hard judge."],
		["elda","A stranger dropped a sack of grain on my path."],["mira","You could have used that flour instead of baking nothing."],
		["mira","That’s kind of them, but who did you think left it?"],["elda","I walked to the mill, but a stranger dropped a sack of grain right there."],
		["mira","That’s kind of them, but who was brave enough to light our oven without asking me?"]]:
		# Wie SpeechPlayer.say: Ton beginnt nach dem ersten Abschnitt.
		var start := 0
		var length := 0.0
		for unit in TextToSpeech.speech_units(line[1]):
			var request := TtsRequest.new()
			request.text = unit
			request.voice = line[0]
			var spoken: TtsResult = await AI.voice.synthesize(request)
			if not spoken.ok:
				print("SKIP ",spoken.error_message)
				get_tree().quit(1)
				return
			if length==0.0:
				start = spoken.latency_ms
			length += WavStream.speech(spoken.wav).get_length()
		print("%d chars: starts %d ms, lasts %.1f s, ends %.1f s"%[line[1].length(),start,length,start/1000.0+length])
	get_tree().quit()
