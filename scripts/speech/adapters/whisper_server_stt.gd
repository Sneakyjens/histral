class_name WhisperServerStt
extends SpeechToText
## Adapter für whisper.cpp "whisper-server". Nur diese Datei kennt dessen Eigenheiten.
## Startet den Server selbst, falls er nicht läuft, und beendet ihn beim Schließen.

signal warm_up_finished

const BOUNDARY := "----histral-stt-boundary"

var server_exe := ""
var model_path := ""
var port := 8178
var timeout_sec := 15.0
var warmup_timeout_sec := 90.0  # erste Anfrage übersetzt die GPU-Kernel (12-30 s)
var use_hints := true

var _pid := -1
var _warming := false


func transcribe(request: SttRequest) -> SttResult:
	var problem := SpeechToText.check_audio(request)
	if problem != null:
		return problem
	if _warming:
		await warm_up_finished
	return await _infer(request, timeout_sec)


func is_available() -> bool:
	var response := await _http("/", HTTPClient.METHOD_GET, PackedStringArray(), PackedByteArray(), 2.0)
	return response["result"] == HTTPRequest.RESULT_SUCCESS


## Server starten und einmal rechnen lassen, damit die erste Eingabe schnell ist.
func warm_up() -> void:
	if _warming:
		return
	_warming = true
	if not await is_available() and _start_server():
		var deadline := Time.get_ticks_msec() + 30000
		while Time.get_ticks_msec() < deadline and not await is_available():
			await get_tree().create_timer(0.5).timeout
	if await is_available():
		var dummy := SttRequest.new()
		dummy.samples.resize(SttRequest.SAMPLE_RATE)
		await _infer(dummy, warmup_timeout_sec)
	_warming = false
	warm_up_finished.emit()


func _exit_tree() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1


func _start_server() -> bool:
	var exe := ProjectSettings.globalize_path(server_exe)
	var model := ProjectSettings.globalize_path(model_path)
	if not FileAccess.file_exists(exe) or not FileAccess.file_exists(model):
		push_warning("WhisperServerStt: server or model missing (%s, %s)" % [exe, model])
		return false
	_pid = OS.create_process(exe, ["-m", model, "--host", "127.0.0.1", "--port", str(port)])
	return _pid > 0


func _infer(request: SttRequest, timeout: float) -> SttResult:
	var started := Time.get_ticks_msec()
	var model_id := model_path.get_file()
	var fields := {"temperature": "0", "response_format": "json", "language": request.language}
	if use_hints and not request.hint_words.is_empty():
		fields["prompt"] = "Names: %s." % ", ".join(request.hint_words)
	var headers := PackedStringArray(["Content-Type: multipart/form-data; boundary=" + BOUNDARY])
	var body := build_multipart(fields, WavEncoder.encode(request.samples))
	var response := await _http("/inference", HTTPClient.METHOD_POST, headers, body, timeout)
	var net_result: int = response["result"]
	if net_result != HTTPRequest.RESULT_SUCCESS:
		var kind := SttResult.ErrorKind.TIMEOUT if net_result == HTTPRequest.RESULT_TIMEOUT else SttResult.ErrorKind.UNAVAILABLE
		return SttResult.failure(kind, "network result %d" % net_result, model_id)
	var code: int = response["code"]
	var text: String = response["text"]
	if code != 200:
		return SttResult.failure(SttResult.ErrorKind.HTTP, "status %d: %s" % [code, text.left(200)], model_id)
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary or not parsed.has("text"):
		return SttResult.failure(SttResult.ErrorKind.PARSE, "no text in response", model_id)
	var spoken := clean_transcript(str(parsed["text"]))
	if spoken.is_empty():
		return SttResult.failure(SttResult.ErrorKind.SILENT, "nothing recognized", model_id)
	return SttResult.success(spoken, model_id, Time.get_ticks_msec() - started)


## Whisper setzt Zeilenumbrüche und Marker wie [BLANK_AUDIO] oder (wind) ein.
static func clean_transcript(raw: String) -> String:
	var markers := RegEx.create_from_string("\\[[^\\]]*\\]|\\([^)]*\\)|\\*[^*]*\\*")
	var text := markers.sub(raw, " ", true)
	var spaces := RegEx.create_from_string("\\s+")
	return spaces.sub(text, " ", true).strip_edges()


static func build_multipart(fields: Dictionary, wav: PackedByteArray) -> PackedByteArray:
	var body := PackedByteArray()
	for key: String in fields:
		var part := "--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % [BOUNDARY, key, fields[key]]
		body.append_array(part.to_utf8_buffer())
	var head := "--%s\r\nContent-Disposition: form-data; name=\"file\"; filename=\"speech.wav\"\r\nContent-Type: audio/wav\r\n\r\n" % BOUNDARY
	body.append_array(head.to_utf8_buffer())
	body.append_array(wav)
	body.append_array(("\r\n--%s--\r\n" % BOUNDARY).to_utf8_buffer())
	return body


func _http(path: String, method: HTTPClient.Method, headers: PackedStringArray, body: PackedByteArray, timeout: float) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout
	add_child(http)
	var error := http.request_raw("http://127.0.0.1:%d%s" % [port, path], headers, method, body)
	if error != OK:
		http.queue_free()
		return {"result": HTTPRequest.RESULT_CANT_CONNECT, "code": 0, "text": ""}
	var completed: Array = await http.request_completed
	http.queue_free()
	var bytes: PackedByteArray = completed[3]
	return {"result": completed[0], "code": completed[1], "text": bytes.get_string_from_utf8()}
