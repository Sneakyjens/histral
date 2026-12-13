extends Node
## Kurzer Hörtest ohne Mikrofon. Nur erzeugte Antworten als WAV im Testordner.
func _ready() -> void:
	await get_tree().process_frame
	World.set_in_menu(true)
	AI.set_adapter("ollama")
	AI.set_tts_adapter("pocket_tts")
	await AI.voice.warm_up()
	var failures := 0
	var folder := "res://build/qa/voices"
	DirAccess.make_dir_recursive_absolute(folder)
	for npc in ["mira","elda","bram"]:
		var talk := NpcSession.new(NpcProfile.load_file("res://data/npcs/%s.json"%npc),"p1")
		talk.begin()
		var prompt: String = {"mira":"What did you actually see?", "bram":"Why did you weigh it twice?", "elda":"What makes you think that?"}[npc]
		var first := await talk.reply_to(NpcSession.GREETING)
		var second := await talk.reply_to(prompt)
		print(npc,"  ",first.say,"  /  ",prompt,"  /  ",second.say)
		if first.fallback or second.fallback:
			failures += 1
		var units := TextToSpeech.speech_units(second.say)
		for i in units.size():
			var req := TtsRequest.new()
			req.text = units[i]
			req.voice = npc
			var audio := await AI.voice.synthesize(req)
			var stream := WavStream.speech(audio.wav) if audio.ok else null
			if stream == null or stream.save_to_wav(folder+"/%s-%d.wav"%[npc,i]) != OK:
				failures += 1
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
