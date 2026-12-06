extends StaticBody2D
## NPC mit festem Text aus einer JSON-Datei. Später liefert die KI den Text.

@export_file("*.json") var data_path: String = ""

var _display_name := "???"
var _lines: Array[String] = []
var _player_in_range := false

@onready var _prompt: Label = $Prompt
@onready var _zone: Area2D = $InteractZone


func _ready() -> void:
	_load_data()
	_prompt.hide()
	_zone.body_entered.connect(_on_body_entered)
	_zone.body_exited.connect(_on_body_exited)


func _process(_delta: float) -> void:
	var box := _get_box()
	_prompt.visible = _player_in_range and box != null and not box.is_open


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or not event.is_action_pressed("interact"):
		return
	var box := _get_box()
	if box == null or box.is_open:
		return
	box.open(_display_name, _lines)
	get_viewport().set_input_as_handled()


func _load_data() -> void:
	if data_path.is_empty():
		return
	var file := FileAccess.open(data_path, FileAccess.READ)
	if file == null:
		push_error("NPC data not found: " + data_path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		_display_name = str(parsed.get("name", "???"))
		for line in parsed.get("lines", []):
			_lines.append(str(line))


func _get_box() -> DialogueBox:
	return get_tree().get_first_node_in_group("dialogue_box") as DialogueBox


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
