class_name ModelPaths
extends RefCounted
## Findet Modell- und Programmdateien (models/...). Im Editor liegen sie im Projektordner; im exportierten Spiel
## ist "res://" nur das Paket, darum wird auch neben der exe, einen Ordner höher und im Projektordner gesucht
## (die exe liegt in build/, die Modelle im Projekt). Eigener Ort: Umgebungsvariable VALLEY_MODELS_DIR.


static func resolve(res_path: String) -> String:
	var relative := res_path.trim_prefix("res://")
	var candidates: Array[String] = [ProjectSettings.globalize_path(res_path)]
	var override := OS.get_environment("VALLEY_MODELS_DIR")
	if not override.is_empty():
		candidates.append(override.path_join(relative.trim_prefix("models/")))
	var exe_dir := OS.get_executable_path().get_base_dir()
	for up in ["", "..", "../..", "../../.."]:
		candidates.append(exe_dir.path_join(up).path_join(relative).simplify_path())
	for path in candidates:
		if FileAccess.file_exists(path) or DirAccess.dir_exists_absolute(path):
			return path
	return candidates[0]
