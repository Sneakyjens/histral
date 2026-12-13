class_name VoiceInput
extends Node
## Push-to-talk: verbindet Mikrofon, Spracherkennung und Dialogfeld.
## Erkannter Text geht denselben Weg wie getippter (submit_text).

const STATUS_LISTENING := "Listening... (release Ctrl)"
const STATUS_THINKING := "Understanding..."
const STATUS_NOT_HEARD := "I didn't catch that. Hold Ctrl and try again, or type."
const STATUS_UNAVAILABLE := "Voice input unavailable. Please type."
const LAST_RECORDING_PATH := "user://last_recording.wav"  # zum Anhören bei Problemen

var recorder: Node  # VoiceRecorder; Tests setzen eine Attrappe ein

var _box: DialogueBox
var _recording := false
var _busy := false
var _hint_words: Array[String] = []


func _ready() -> void:
	recorder = VoiceRecorder.new()
	add_child(recorder)
	_hint_words = _load_npc_names()
	_connect_box.call_deferred()


func _connect_box() -> void:
	_box = get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if _box == null:
		return
	_box.talk_pressed.connect(_on_talk_pressed)
	_box.talk_released.connect(_on_talk_released)
	_box.closed.connect(_on_box_closed)


func _on_talk_pressed() -> void:
	if _busy or _recording:
		return
	_recording = true
	recorder.start()
	_box.set_status(STATUS_LISTENING)


func _process(_delta: float) -> void:
	if _recording and recorder is VoiceRecorder:
		var bars := clampi(ceili(sqrt((recorder as VoiceRecorder).peak) * 16.0), 0, 10)
		_box.set_status("Listening   " + "▮".repeat(bars) + "·".repeat(10 - bars) + "   Release Ctrl to send")


func _on_talk_released() -> void:
	if not _recording:
		return
	_recording = false
	var request := SttRequest.new()
	request.samples = recorder.stop()
	request.hint_words = _hint_words
	if AI.get_setting("stt", "save_debug_recording", false):
		_save_for_debugging(request.samples)
	var conversation := _box.conversation_id()
	_busy = true
	_box.set_status(STATUS_THINKING)
	var result: SttResult
	if Net.role == Net.Role.CLIENT:
		Net.transcribe_remote(request.samples)
		var answer: Array = await Net.heard
		result = SttResult.success(str(answer[1]), "host", 0) if answer[0] else SttResult.failure(SttResult.ErrorKind.SILENT if answer[2] == "not_heard" else SttResult.ErrorKind.UNAVAILABLE, str(answer[2]))
	else:
		result = await AI.speech.transcribe(request)
	_busy = false
	# Gespräch inzwischen beendet oder schon getippt -> verwerfen
	if conversation != _box.conversation_id() or not _box.accepting_input():
		return
	if result.ok:
		print("VoiceInput: heard '%s' (%d ms)" % [result.text, result.latency_ms])
		World.play_log.write(PlayLog.INPUT + "voice")
		_box.submit_text(result.text)
		return
	print("VoiceInput: %s (%s)" % [result.error_message, result.error])
	var not_heard := result.error in [SttResult.ErrorKind.SILENT, SttResult.ErrorKind.TOO_SHORT]
	_box.set_status(STATUS_NOT_HEARD if not_heard else STATUS_UNAVAILABLE)


func _on_box_closed() -> void:
	if _recording:
		_recording = false
		recorder.stop()


func _save_for_debugging(samples: PackedInt32Array) -> void:
	if samples.is_empty():
		return
	var file := FileAccess.open(LAST_RECORDING_PATH, FileAccess.WRITE)
	if file != null:
		file.store_buffer(WavEncoder.encode(samples))


func _load_npc_names() -> Array[String]:
	var names: Array[String] = []
	for file_name in DirAccess.get_files_at("res://data/npcs"):
		if not file_name.ends_with(".json"):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs/" + file_name))
		if parsed is Dictionary and parsed.has("name"):
			names.append(str(parsed["name"]))
	return names
