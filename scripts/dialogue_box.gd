class_name DialogueBox
extends CanvasLayer
## Dialogfeld am unteren Bildrand. Zeigt nur Text an – woher der Text kommt
## (feste Datei, KI), ist ihm egal.
##
## Zwei Arten:
## - open(): feste Zeilen, E blättert weiter
## - open_thinking() + show_reply(): "..." anzeigen, bis die Antwort da ist;
##   mit expect_input=true erscheint danach ein Eingabefeld (Gespräch)

signal closed
## Der Spieler hat im Eingabefeld Enter gedrückt.
signal message_submitted(conversation_id: int, text: String)
## Sprechtaste (Ctrl) gedrückt/losgelassen, während das Eingabefeld offen ist.
signal talk_pressed
signal talk_released

const THINKING_TEXT := "..."
const HINT_STATIC := "E: continue   Esc: close"
const HINT_CHAT := "Enter: send   Hold Ctrl: speak   Esc: close"

var is_open := false
var _talking := false

var _lines: Array[String] = []
var _index := 0
var _waiting := false  # wartet auf eine Antwort, E blättert dann nicht
var _expect_input := false  # Eingabefeld ist offen
var _conversation_id := 0  # erkennt veraltete Antworten

@onready var _speaker: Label = $Panel/Margin/VBox/Speaker
@onready var _echo: Label = $Panel/Margin/VBox/Echo
@onready var _text: Label = $Panel/Margin/VBox/Text
@onready var _field: LineEdit = $Panel/Margin/VBox/Input
@onready var _hint: Label = $Panel/Margin/VBox/Hint


func _ready() -> void:
	add_to_group("dialogue_box")
	$Panel.add_theme_stylebox_override("panel", HudLabel.panel_style())
	_speaker.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	_speaker.add_theme_font_size_override("font_size", 20)
	_text.add_theme_font_size_override("font_size", 19)
	_echo.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	_hint.add_theme_color_override("font_color", Color(0.65, 0.62, 0.55))
	_hint.add_theme_font_size_override("font_size", 13)
	visible = false
	_field.text_submitted.connect(_on_typed)
	_field.gui_input.connect(_on_input_gui_input)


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
## expect_input=true: danach kann der Spieler antworten.
func show_reply(conversation_id: int, text: String, expect_input := false) -> void:
	if not is_open or conversation_id != _conversation_id:
		return
	_waiting = false
	_lines = [text]
	_index = 0
	_text.text = text
	if expect_input:
		_expect_input = true
		_field.clear()
		_field.visible = true
		_field.grab_focus()
		_hint.text = HINT_CHAT


func conversation_id() -> int:
	return _conversation_id


func accepting_input() -> bool:
	return is_open and _expect_input


## Schickt einen Text ab, als hätte der Spieler ihn getippt (Spracheingabe).
func submit_text(text: String) -> void:
	_on_text_submitted(text.left(300))


## Name rot, wenn der Gesprächspartner wütend ist.
func set_speaker_hostile(hostile: bool) -> void:
	_speaker.modulate = Color(1.0, 0.45, 0.4) if hostile else Color.WHITE


## Statuszeile unten; leer = normaler Hinweis.
func set_status(status: String) -> void:
	_hint.text = HINT_CHAT if status.is_empty() else status


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or key.keycode != KEY_CTRL or key.echo:
		return
	if key.pressed and accepting_input():
		_talking = true
		talk_pressed.emit()
	elif not key.pressed and _talking:
		_talking = false
		talk_released.emit()


func close() -> void:
	_talking = false
	is_open = false
	visible = false
	_waiting = false
	_expect_input = false
	_field.visible = false
	_field.release_focus()
	closed.emit()


func _start(speaker: String) -> void:
	_conversation_id += 1
	_lines = []
	_index = 0
	_waiting = false
	_expect_input = false
	_field.visible = false
	_field.release_focus()
	_echo.visible = false
	_hint.text = HINT_STATIC
	is_open = true
	visible = true
	_speaker.text = speaker


func _on_typed(submitted: String) -> void:
	if _expect_input and not submitted.strip_edges().is_empty():
		World.play_log.write(PlayLog.INPUT + "typed")
	_on_text_submitted(submitted)


func _on_text_submitted(submitted: String) -> void:
	var message := submitted.strip_edges()
	if message.is_empty() or not _expect_input:
		return
	_expect_input = false
	_field.visible = false
	_field.release_focus()
	_echo.text = "You: " + message
	_echo.visible = true
	_waiting = true
	_text.text = THINKING_TEXT
	message_submitted.emit(_conversation_id, message)


## Esc im Eingabefeld soll das Gespräch beenden (nicht nur den Fokus lösen).
func _on_input_gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_field.accept_event()
		close()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("interact"):
		if not _waiting and not _expect_input:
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


var _hud_hidden := false


## Während eines Gesprächs liegt das Dialogfeld unten; Balken, Beutel und Tastenleiste (Gruppe hud_bottom) weichen aus
func _process(delta: float) -> void:
	_animate_waiting(delta)
	if _hud_hidden == is_open:
		return
	_hud_hidden = is_open
	get_tree().call_group("hud_bottom", "set_visible", not is_open)


var _wait_time := 0.0


## Wartezustand lebendig halten: Punkte laufen, nach ein paar Sekunden ein Füllsatz, beim ersten Start ein Hinweis
func _animate_waiting(delta: float) -> void:
	if not _waiting or not is_open:
		_wait_time = 0.0
		return
	_wait_time += delta
	var name_text := _speaker.text
	if _wait_time > 9.0 and AI.loading > 0:
		_text.text = "The valley is still waking up. The first answer takes a while..."
	elif _wait_time > 3.5:
		_text.text = "%s takes a moment to think it over%s" % [name_text, ".".repeat(int(_wait_time * 2.0) % 3 + 1)]
	else:
		_text.text = ".".repeat((int(_wait_time * 3.0) + 2) % 3 + 1)  # beginnt mit "..."
