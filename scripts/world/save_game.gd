class_name SaveGame
extends RefCounted
## Spielstand als JSON-Datei. Schreibt erst daneben und benennt dann um,
## damit ein Absturz den alten Stand nicht zerstört.

const DEFAULT_PATH := "user://savegame.json"


static func save(state: WorldState, path := DEFAULT_PATH) -> bool:
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_warning("SaveGame: cannot write " + temp)
		return false
	file.store_string(JSON.stringify(state.to_dict()))
	file.close()
	return DirAccess.rename_absolute(temp, path) == OK


## Null, wenn es keinen brauchbaren Spielstand gibt.
static func load_state(path := DEFAULT_PATH) -> WorldState:
	if not FileAccess.file_exists(path):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or not parsed.get("format", "") in WorldState.LOADABLE:
		push_warning("SaveGame: unreadable save, starting fresh")
		return null
	return WorldState.from_dict(parsed)


static func delete(path := DEFAULT_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
