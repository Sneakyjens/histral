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


## Sicherung neben dem Spielstand. Behält die neuesten "keep" Stück.
static func backup(path: String, keep := 48) -> void:
	if not FileAccess.file_exists(path):
		return
	var folder := path.get_base_dir().path_join("backups")
	DirAccess.make_dir_recursive_absolute(folder)
	var stem := path.get_file().get_basename() + "-"
	var stamp := Time.get_datetime_string_from_system(true).replace(":", "-")
	DirAccess.copy_absolute(path, folder.path_join(stem + stamp + ".json"))
	var mine: Array = Array(DirAccess.get_files_at(folder)).filter(func(file: String) -> bool: return file.begins_with(stem) and file.ends_with(".json"))
	mine.sort()
	for old: String in mine.slice(0, maxi(0, mine.size() - keep)):
		DirAccess.remove_absolute(folder.path_join(old))


static func delete(path := DEFAULT_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
