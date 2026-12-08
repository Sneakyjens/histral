class_name PlayLog
extends RefCounted
## Protokoll für den Spaß-Test: was gesagt wurde und was das Tal daraus machte.
## Bleibt lokal in user://playtest/, wird nirgends hingeschickt.

const DIR := "user://playtest"

# Zeilenmarken: geschrieben im Spiel, gelesen von PlaytestAnalysis
const SAID := " <- "
const REPLIED := " -> "
const FALLBACK := "  [fallback]"
const RUMOR := " rumor: "
const NO_RUMOR := "none"
const EVENT := "event "
const BARK := "bark "
const INPUT := "input "
const CHRONICLE := "chronicle opened"

var _file: FileAccess


## Ohne Aufruf von start() wird nichts geschrieben (Tests).
func start() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	_file = FileAccess.open("%s/%s.log" % [DIR, stamp], FileAccess.WRITE)


func write(line: String) -> void:
	if _file == null:
		return
	_file.store_line("%s  %s" % [Time.get_time_string_from_system(), line])
	_file.flush()
