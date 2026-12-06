extends StaticBody2D
## NPC. Mit Persönlichkeit im Profil spricht er über die KI (NpcBrain),
## sonst zeigt er feste Zeilen aus der JSON-Datei.

@export_file("*.json") var data_path: String = ""

const GREETING := "Hello."  # Platzhalter, bis es ein Eingabefeld gibt (Schritt 4)

var _display_name := "???"
var _lines: Array[String] = []
var _brain: NpcBrain = null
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
	get_viewport().set_input_as_handled()
	if _brain != null:
		_talk_with_ai(box)
	else:
		box.open(_display_name, _lines)


func _talk_with_ai(box: DialogueBox) -> void:
	var conversation_id := box.open_thinking(_display_name)
	var reply: Dictionary = await _brain.ask(AI.text, GREETING)
	box.show_reply(conversation_id, str(reply["say"]))


func _load_data() -> void:
	if data_path.is_empty():
		return
	var file := FileAccess.open(data_path, FileAccess.READ)
	if file == null:
		push_error("NPC data not found: " + data_path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	_display_name = str(parsed.get("name", "???"))
	for line in parsed.get("lines", []):
		_lines.append(str(line))
	var persona := str(parsed.get("persona", ""))
	if not persona.is_empty():
		var fallbacks: Array[String] = []
		for line in parsed.get("fallback_lines", []):
			fallbacks.append(str(line))
		_brain = NpcBrain.new(_display_name, persona, str(parsed.get("speech_style", "")), fallbacks)


func _get_box() -> DialogueBox:
	return get_tree().get_first_node_in_group("dialogue_box") as DialogueBox


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
