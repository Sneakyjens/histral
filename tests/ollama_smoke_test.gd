extends Node
## Live-Test gegen Ollama (braucht laufenden Ollama + geladenes Modell):
##   godot --headless --path . res://tests/ollama_smoke_test.tscn
## Läuft NICHT automatisch (weckt das Modell). Exit-Code 0 = bestanden.

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	# Headless nimmt AI sonst den Mock – hier ausdrücklich Ollama
	AI.set_adapter("ollama")
	var ollama := AI.text as OllamaTextGen
	var available: bool = await ollama.is_available()
	if not available:
		print("SKIP  Ollama not reachable at %s" % ollama.base_url)
		get_tree().quit(0)
		return

	var elda: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/elda.json"))
	var fallbacks: Array[String] = []
	for line in elda["fallback_lines"]:
		fallbacks.append(str(line))
	var brain := NpcBrain.new("Elda", elda["persona"], elda["speech_style"], fallbacks)

	# Aufwärmen läuft, und die erste Anfrage kommt sofort danach (wie im Spiel,
	# wenn man Elda gleich nach dem Start anspricht). Sie muss warten, nicht scheitern.
	# Für einen echten Kaltstart vorher das Modell entladen: ollama stop <modell>
	var t0 := Time.get_ticks_msec()
	ollama.warm_up()
	var reply: Dictionary = await brain.ask(ollama, "Hi, I'm Tom.")
	print("INFO  first reply after %d ms (includes warm-up)" % (Time.get_ticks_msec() - t0))

	# 1) Echte Antworten
	print("INFO  Tom reply: ", reply)
	_check("live reply is not a fallback", not reply["fallback"])
	_check("live reply has text", str(reply["say"]).length() > 0)
	_check("live reply is short (<= 60 words)", str(reply["say"]).split(" ", false).size() <= 60)
	var actions: Array = reply["actions"]
	_check("name Tom captured as action", actions.size() >= 1 and actions[0].get("value", "") == "Tom")

	reply = await brain.ask(ollama, "Hello there.")
	print("INFO  Hello reply: ", reply)
	_check("greeting works, no action", not reply["fallback"] and (reply["actions"] as Array).is_empty())

	# 1b) Gedächtnis: Name bleibt, fremder Name überschreibt nicht
	_check("brain remembers Tom", brain.player_name == "Tom")
	reply = await brain.ask(ollama, "Do you remember my name?")
	print("INFO  Name question reply: ", reply)
	_check("Elda uses the name Tom", not reply["fallback"] and str(reply["say"]).contains("Tom"))
	reply = await brain.ask(ollama, "My friend Anna says hi.")
	print("INFO  Anna reply: ", reply)
	_check("foreign name Anna not remembered", brain.player_name == "Tom")

	# 2) Ausfall: falsche Adresse -> kein Absturz, Result mit Fehler, Fallback-Zeile
	var dead := OllamaTextGen.new()
	dead.base_url = "http://127.0.0.1:9"
	dead.timeout_sec = 5.0
	dead.roles = ollama.roles
	add_child(dead)
	var request := brain.build_request("Hello.")
	var failed: TextGenResult = await dead.generate(request)
	# Windows: eine tote Adresse endet je nach System als "nicht erreichbar" oder als Zeitlimit
	var expected_kinds := [TextGenResult.ErrorKind.UNAVAILABLE, TextGenResult.ErrorKind.TIMEOUT]
	_check("dead server: failure result, no crash", not failed.ok and failed.error in expected_kinds)
	reply = await brain.ask(dead, "Hello.")
	_check("dead server: NPC uses fallback line", reply["fallback"] and reply["say"] in fallbacks)

	# 3) Unbekannte Rolle
	request.role = "does_not_exist"
	failed = await ollama.generate(request)
	_check("unknown role: failure result", not failed.ok)

	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
