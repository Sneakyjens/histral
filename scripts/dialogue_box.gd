class_name DialogueBox
extends CanvasLayer
## Dialogfeld am unteren Bildrand. Zeigt nur Text an – woher der Text kommt
## (feste Datei, KI), ist ihm egal.
##
## Zwei Arten:
## - open(): feste Zeilen, E blättert weiter
## - open_thinking() + show_reply(): "..." anzeigen, bis die Antwort da ist

signal closed

const THINKING_TEXT := "..."

var is_open := false

var _lines: Array[String] = []
var _index := 0
var _waiting := false  # wartet auf eine Antwort, E blättert dann nicht
var _conversation_id := 0  # erkennt veraltete Antworten

@onready var _speaker: Label = $Panel/Margin/VBox/Speaker
@onready var _text: Label = $Panel/Margin/VBox/Text


func _ready() -> void:
	add_to_group("dialogue_box")
	visible = false


func open(speaker: String, lines: Array[String]) -> void:
	if lines.is_empty():
		return
	_start(speaker)
	_lines = lines
	_text.text = _lines[_index]


## Öffnet das Feld im Wartezustand. Gibt eine Gesprächs-ID zurück, die
## show_reply() später braucht.
func open_thinking(speaker: String) -> int:
	_start(speaker)
	_waiting = true
	_text.text = THINKING_TEXT
	return _conversation_id


## Zeigt die Antwort – aber nur, wenn das Gespräch noch dasselbe ist.
func show_reply(conversation_id: int, text: String) -> void:
	if not is_open or conversation_id != _conversation_id:
		return
	_waiting = false
	_lines = [text]
	_index = 0
	_text.text = text


func close() -> void:
	is_open = false
	visible = false
	_waiting = false
	closed.emit()


func _start(speaker: String) -> void:
	_conversation_id += 1
	_lines = []
	_index = 0
	_waiting = false
	is_open = true
	visible = true
	_speaker.text = speaker


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("interact"):
		if not _waiting:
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
