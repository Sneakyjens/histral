extends Node
## Modellpfade werden im Projekt gefunden. godot --headless --path . --quit-after 300 res://tests/model_paths_test.tscn


func _ready() -> void:
	var exe := ModelPaths.resolve("res://models/whisper/bin-cuda/Release/whisper-server.exe")
	var ok := FileAccess.file_exists(exe)
	print(("PASS  " if ok else "FAIL  ") + "whisper server found: " + exe)
	var from_build := OS.get_executable_path().get_base_dir()
	print("exe dir: ", from_build)
	get_tree().quit(0 if ok else 1)
