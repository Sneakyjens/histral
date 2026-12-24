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
const HINT_STATIC := "[E] Continue    [Esc] Close"
const HINT_CHAT := "[Ctrl] Hold to speak    [Enter] Send    [Esc] Leave"

var is_open := false
var focus_3d: Node3D
var _sign := RoundSign.new()
var _relation := Label.new()
var _talking := false

var _lines: Array[String] = []
var _index := 0
var _waiting := false  # wartet auf eine Antwort, E blättert dann nicht
var _expect_input := false  # Eingabefeld ist offen
var _conversation_id := 0  # erkennt veraltete Antworten

@onready var _speaker: Label = $Panel/Talk/Words/Name/Speaker
@onready var _echo: Label = $Panel/Talk/Words/Echo
@onready var _text: Label = $Panel/Talk/Words/Text
@onready var _field: LineEdit = $Panel/Bar/Row/Input
var _hint := KeyLine.new()


func _ready() -> void:
	add_to_group("dialogue_box")
	_build_look()
	visible = false
	_field.text_submitted.connect(_on_typed)
	_field.gui_input.connect(_on_input_gui_input)


## Schild der Person, Name und Haltung, darunter die Antwortzeile mit den Tasten
func _build_look() -> void:
	var wash := UiTheme.wash(UiTheme.CLEAR, UiTheme.BOARD, true)
	(wash.texture as GradientTexture2D).gradient.add_point(0.55, Color(UiTheme.BOARD, 0.88))
	add_child(wash)
	move_child(wash, 0)
	wash.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	$Panel.resized.connect(func() -> void: wash.offset_top = -$Panel.size.y - 150.0)
	_sign.custom_minimum_size = Vector2(84, 84)
	$Panel/Talk.add_child(_sign)
	$Panel/Talk.move_child(_sign, 0)
	UiTheme.style(_speaker, "HeadLabel")
	UiTheme.style(_relation, "", UiTheme.DIM)
	_relation.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_speaker.add_sibling(_relation)
	UiTheme.style(_text, "VoiceLabel", UiTheme.CHALK, UiTheme.LARGE)
	UiTheme.style(_echo, "", UiTheme.DIM)
	$Panel/Bar.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.RAISED, 14, 6))
	for state in ["normal", "focus"]:
		_field.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_hint.name = "Hint"
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	$Panel/Bar/Row.add_child(_hint)


func set_receipt(receipt: String) -> void:
	if not receipt.is_empty():
		_hint.text = receipt + "    [Esc] Leave"
		_hint.set_color(UiTheme.SUN)


## Kurzer Satz zur Haltung des NPCs (leer = nichts anzeigen)
func set_relation(text: String) -> void:
	_relation.text = text
	_relation.visible = not text.is_empty()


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
	_speaker.modulate = UiTheme.RED_SOFT if hostile else Color.WHITE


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
	focus_3d = null
	_talking = false
	is_open = false
	visible = false
	_waiting = false
	_expect_input = false
	_field.visible = false
	_field.release_focus()
	closed.emit()


func _start(speaker: String) -> void:
	set_speaker_hostile(false)
	_hint.set_color(UiTheme.CHALK)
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
	_sign.kind = RoundSign.mentioned(speaker)
	_sign.visible = not _sign.kind.is_empty()
	set_relation("")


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
	_hint.text = "[Esc] Leave"
	_hint.set_color(UiTheme.CHALK)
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


func _process(delta: float) -> void:
	_animate_waiting(delta)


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
