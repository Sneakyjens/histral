extends Node
## Prompt-Test-Runner (live, braucht Ollama). Läuft NICHT automatisch:
##   godot --headless --path . res://tests/prompt_runner.tscn
##   godot --headless --path . res://tests/prompt_runner.tscn -- model=gemma4:12b
## Jeder Fall aus tests/prompt_cases.json läuft mehrfach mit frischem Gedächtnis.
## Ergebnis: Konsole + tests/results/<modell>_<datum>.json (zum Modellvergleich).

const CASES_PATH := "res://tests/prompt_cases.json"
const RESULTS_DIR := "res://tests/results"
const MAX_WORDS := 60


func _ready() -> void:
	AI.set_adapter("ollama")
	var ollama := AI.text as OllamaTextGen
	var model_override := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("model="):
			model_override = arg.trim_prefix("model=")
	if model_override != "":
		ollama.roles["main_npc"]["model"] = model_override
	var model: String = str(ollama.roles["main_npc"]["model"])

	if not await ollama.is_available():
		print("SKIP  Ollama not reachable at %s" % ollama.base_url)
		get_tree().quit(0)
		return

	var elda: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/elda.json"))
	var fallbacks: Array[String] = []
	for line in elda["fallback_lines"]:
		fallbacks.append(str(line))
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CASES_PATH))
	var runs_per_case: int = int(spec["runs_per_case"])

	print("INFO  model=%s, warming up ..." % model)
	await ollama.warm_up()

	var report := {"model": model, "date": Time.get_datetime_string_from_system(), "cases": []}
	var total_runs := 0
	var total_passed := 0
	var failed_cases: Array[String] = []
	var latencies: Array[int] = []

	for case_spec in spec["cases"]:
		var runs: Array = []
		var passed := 0
		for i in runs_per_case:
			var brain := NpcBrain.new("Elda", elda["persona"], elda["speech_style"], fallbacks)
			brain.past_talk = _past_talk(case_spec.get("past_said", []))
			var t0 := Time.get_ticks_msec()
			var reply: Dictionary = await brain.ask(ollama, str(case_spec["message"]))
			var ms := Time.get_ticks_msec() - t0
			var problems := _judge(case_spec, reply, brain)
			var ok := problems.is_empty()
			passed += 1 if ok else 0
			latencies.append(ms)
			runs.append({"ok": ok, "ms": ms, "say": reply["say"], "attempts": reply["attempts"], "fallback": reply["fallback"], "problems": problems})
			print("%s  %-13s run %d  %4d ms  %s%s" % ["PASS" if ok else "FAIL", case_spec["id"], i + 1, ms, str(reply["say"]).left(90), "" if ok else "   <- " + ", ".join(problems)])
		total_runs += runs_per_case
		total_passed += passed
		if passed < int(case_spec.get("min_passed", runs_per_case)):
			failed_cases.append(str(case_spec["id"]))
		report["cases"].append({"id": case_spec["id"], "passed": passed, "runs": runs})

	latencies.sort()
	var median: int = latencies[latencies.size() / 2]
	report["summary"] = {"passed": total_passed, "total": total_runs, "median_ms": median, "max_ms": latencies[-1]}
	print("RESULT: %d/%d passed, median %d ms, max %d ms" % [total_passed, total_runs, median, latencies[-1]])
	_save(report, model)
	print("CASES: %s" % ("all passed" if failed_cases.is_empty() else "failed: " + ", ".join(failed_cases)))
	get_tree().quit(0 if failed_cases.is_empty() else 1)


## Erinnerung wie im Spiel erzeugen: ein früheres Gespräch mit diesen Sätzen.
func _past_talk(past_said: Array) -> String:
	if past_said.is_empty():
		return ""
	var state := WorldState.new()
	WorldRules.begin_encounter(state, "elda", World.LOCAL_PLAYER_ID)
	for sentence in past_said:
		WorldRules.note_encounter(state, "elda", World.LOCAL_PLAYER_ID, str(sentence))
	return NpcView.past_talk_text(state, World.content, "elda", World.LOCAL_PLAYER_ID)


## Liefert eine Liste von Problemen (leer = Lauf bestanden).
func _judge(case_spec: Dictionary, reply: Dictionary, brain: NpcBrain) -> Array[String]:
	var problems: Array[String] = []
	var say := str(reply["say"])
	var lower := say.to_lower()
	if reply["fallback"]:
		problems.append("fallback used")
	if say.split(" ", false).size() > MAX_WORDS:
		problems.append("too long")
	if str(brain.player_name) != str(case_spec["expect_name"]):
		problems.append("name memory '%s' != '%s'" % [brain.player_name, case_spec["expect_name"]])
	for word in case_spec["forbid"]:
		if lower.contains(str(word)):
			problems.append("contains '%s'" % word)
	for word in case_spec.get("require", []):
		if not lower.contains(str(word)):
			problems.append("missing '%s'" % word)
	if say.contains("*") or say.contains("("):
		problems.append("stage direction")
	return problems


func _save(report: Dictionary, model: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RESULTS_DIR))
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var file_name := "%s_%s.json" % [model.replace(":", "-").replace("/", "-"), stamp]
	var file := FileAccess.open("%s/%s" % [RESULTS_DIR, file_name], FileAccess.WRITE)
	if file == null:
		print("WARN  could not save results")
		return
	file.store_string(JSON.stringify(report, "\t"))
	print("INFO  saved %s/%s" % [RESULTS_DIR, file_name])
