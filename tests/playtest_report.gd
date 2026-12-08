extends Node
## Zusammenfassung eines Spielprotokolls für den Spaß-Test:
##   godot --headless --path . --quit-after 600 res://tests/playtest_report.tscn
##   ... -- log=<Pfad>   (sonst das neueste Protokoll in user://playtest/)


func _ready() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("log="):
			path = arg.trim_prefix("log=")
	if path.is_empty():
		path = _newest_log()
	if path.is_empty() or not FileAccess.file_exists(path):
		print("No play log found.")
		get_tree().quit(1)
		return
	_report(path, PlaytestAnalysis.analyze(FileAccess.get_file_as_string(path)))
	get_tree().quit(0)


func _newest_log() -> String:
	if not DirAccess.dir_exists_absolute(PlayLog.DIR):
		return ""
	var files := Array(DirAccess.get_files_at(PlayLog.DIR)).filter(func(name: String) -> bool: return name.ends_with(".log"))
	files.sort()  # Dateiname ist der Zeitstempel
	return "" if files.is_empty() else "%s/%s" % [PlayLog.DIR, files[-1]]


func _report(path: String, data: Dictionary) -> void:
	print("Play log: ", path)
	print("Duration: %.1f min" % data["duration_min"])
	print("First message after: %s" % _minute(data["first_message_min"]))
	print("First rumor after: %s" % _minute(data["first_rumor_min"]))
	print("Messages: %d (typed %d, spoken %d), fallback replies: %d" % [data["messages"], data["typed"], data["voice"], data["fallbacks"]])
	_list("Rumors the valley picked up", data["rumors"])
	_list("Sentences not taken as rumor", data["missed"])
	_list("Relations changed", data["relations"])
	_list("Barks", data["barks"])
	_list("Chronicle opened at minute", data["chronicle_min"])


func _minute(value: float) -> String:
	return "never" if value < 0 else "%.1f min" % value


func _list(title: String, entries: Array) -> void:
	print("\n%s (%d)" % [title, entries.size()])
	for entry in entries:
		print("  - ", entry)
