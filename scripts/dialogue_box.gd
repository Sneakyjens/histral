class_name DialogueBox
extends CanvasLayer
## Dialogfeld am unteren Bildrand. Zeigt nur Text an – woher der Text kommt
## (feste Datei, später KI), ist ihm egal.

signal closed

var is_open := false

var _lines: Array[String] = []
var _index := 0

@onready var _speaker: Label = $Panel/Margin/VBox/Speaker
@onready var _text: Label = $Panel/Margin/VBox/Text


func _ready() -> void:
	add_to_group("dialogue_box")
	visible = false


func open(speaker: String, lines: Array[String]) -> void:
	if lines.is_empty():
		return
	_lines = lines
	_index = 0
	is_open = true
	visible = true
	_speaker.text = speaker
	_text.text = _lines[_index]


func close() -> void:
	is_open = false
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("interact"):
		_advance()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _advance() -> void:
	_index += 1
	if _index >= _lines.size():
		close()
	else:
		_text.text = _lines[_index]
