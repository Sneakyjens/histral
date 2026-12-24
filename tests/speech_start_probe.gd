extends Node
## Live-Messung, braucht models/tts: Wie schnell ist die Stimme zu hören, und reicht der Vorlauf?


func _ready() -> void:
	AI.set_tts_adapter("pocket_tts")
	await AI.voice.warm_up()
	var starts := []
	var before := []
	var gaps := 0
	for line in [["elda", "The bread came out well this morning, so there is a loaf left for you."], ["mira", "Two travellers came in late last night and asked about the old road over the hills."],
		["bram", "Not today."], ["bram", "The wolves have been quiet since the pack lost its leader, and I sleep better for it."], ["elda", "Good morning to you."], ["hazel", "Tess took the cheese down to the village, she will be back before dark."]]:
		for turn in 2:
			var begun := Time.get_ticks_msec()
			var marks := []  # [ms, Sekunden Ton bis dahin]
			var request := TtsRequest.new()
			request.voice = line[0]
			request.text = line[1]
			request.on_piece = func(piece: PackedByteArray) -> void:
				marks.append([Time.get_ticks_msec() - begun, (marks[-1][1] if marks else 0.0) + WavStream.from_bytes(piece).get_length()])
			var result: TtsResult = await AI.voice.synthesize(request)
			if not result.ok:
				print("SKIP ", result.error_message)
				get_tree().quit(1)
				return
			var whole := Time.get_ticks_msec() - begun
			# Losgehen wie SpeechPlayer: genug Vorlauf oder kurz gewartet
			var from: int = whole
			for mark: Array in marks:
				if mark[1] >= SpeechPlayer.LEAD_SECONDS or mark[0] - marks[0][0] >= SpeechPlayer.LEAD_WAIT_MSEC:
					from = mark[0]
					break
			for i in range(1, marks.size()):
				if marks[i][0] > from + marks[i - 1][1] * 1000.0:
					gaps += 1
			starts.append(from)
			before.append(whole)
	starts.sort()
	before.sort()
	print("MEASURED sentences=%d first_sound median_ms=%d longest_ms=%d, whole sentence median_ms=%d longest_ms=%d, gaps=%d" % [starts.size(), starts[starts.size() / 2], starts[-1], before[before.size() / 2], before[-1], gaps])
	# Und nun wirklich abspielen
	var speaker := SpeechPlayer.new()
	add_child(speaker)
	speaker.say("The bread came out well this morning, so there is a loaf left for you. Come by again before dark and tell me what you saw.", "elda")
	var begun := Time.get_ticks_msec()
	while Time.get_ticks_msec() - begun < 1500 or (speaker.is_speaking() and Time.get_ticks_msec() - begun < 20000):
		await get_tree().process_frame
	var output := speaker._player
	print("MEASURED played for %d ms, playing now %s" % [Time.get_ticks_msec() - begun, output.playing])
	get_tree().quit()
