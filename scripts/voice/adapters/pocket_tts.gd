class_name PocketTts
extends TextToSpeech
## Adapter für Kyutai "pocket-tts serve". Nur diese Datei kennt dessen Eigenheiten.
## Startet den Server selbst, falls er nicht läuft, und beendet ihn beim Schließen.

signal warm_up_finished

const BOUNDARY := "----histral-tts-boundary"
## Stimmen mit "nicht kommerziell"-Lizenz (Expresso, EARS) niemals benutzen
const FORBIDDEN_VOICES: Array[String] = ["cosette", "jean"]
const FALLBACK_VOICE := "alba"

var server_exe := ""
var cache_dir := ""  # hier liegen die heruntergeladenen Gewichte
var port := 8179
var timeout_sec := 20.0
var voices: Dictionary = {}  # logische Stimme -> Pocket-Stimme (aus der Config)

var _pid := -1
var _warming := false


func synthesize(request: TtsRequest) -> TtsResult:
	if request.text.strip_edges().is_empty():
		return TtsResult.failure(TtsResult.ErrorKind.EMPTY_TEXT, "nothing to say")
	if _warming:
		await warm_up_finished
	return await _generate(request.text, resolve_voice(request.voice), timeout_sec, request.on_piece)


func resolve_voice(voice: String) -> String:
	var name_in_config := str(voices.get(voice, voices.get("default", FALLBACK_VOICE)))
	return FALLBACK_VOICE if name_in_config in FORBIDDEN_VOICES else name_in_config


func is_available() -> bool:
	var response := await _http("/", HTTPClient.METHOD_GET, PackedStringArray(), PackedByteArray(), 2.0)
	return response["result"] == HTTPRequest.RESULT_SUCCESS


## Server starten und jede Stimme einmal benutzen (erster Aufruf kostet ca. 1 s).
func warm_up() -> void:
	if _warming:
		return
	_warming = true
	if not await is_available() and _start_server():
		var deadline := Time.get_ticks_msec() + 60000
		while Time.get_ticks_msec() < deadline and not await is_available():
			await get_tree().create_timer(0.5).timeout
	if await is_available():
		for voice: String in voices:
			await _generate("Hello.", resolve_voice(voice), timeout_sec)
	_warming = false
	warm_up_finished.emit()


func _exit_tree() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1


func _start_server() -> bool:
	var exe := ModelPaths.resolve(server_exe)
	if not FileAccess.file_exists(exe):
		push_warning("PocketTts: server missing (%s)" % exe)
		return false
	if not cache_dir.is_empty():
		OS.set_environment("HF_HOME", ModelPaths.resolve(cache_dir))
	_pid = OS.create_process(exe, ["serve", "--host", "127.0.0.1", "--port", str(port)])
	return _pid > 0


func _generate(text: String, voice: String, timeout: float, on_piece := Callable()) -> TtsResult:
	var started := Time.get_ticks_msec()
	var body := ""
	var fields := {"text": text, "voice_url": voice}
	for key: String in fields:
		body += "--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % [BOUNDARY, key, fields[key]]
	body += "--%s--\r\n" % BOUNDARY
	var headers := PackedStringArray(["Content-Type: multipart/form-data; boundary=" + BOUNDARY])
	var response := await _stream("/tts", headers, body.to_utf8_buffer(), timeout, on_piece)
	var net_result: int = response["result"]
	if net_result != HTTPRequest.RESULT_SUCCESS:
		var kind := TtsResult.ErrorKind.TIMEOUT if net_result == HTTPRequest.RESULT_TIMEOUT else TtsResult.ErrorKind.UNAVAILABLE
		return TtsResult.failure(kind, "network result %d" % net_result)
	if response["code"] != 200:
		return TtsResult.failure(TtsResult.ErrorKind.HTTP, "status %d" % response["code"])
	var wav: PackedByteArray = response["bytes"]
	if wav.size() < 44 or wav.slice(0, 4).get_string_from_ascii() != "RIFF":
		return TtsResult.failure(TtsResult.ErrorKind.BAD_AUDIO, "response is not a wav file")
	return TtsResult.success(wav, Time.get_ticks_msec() - started)


## Wie _http, reicht den Ton aber schon weiter, während er entsteht
func _stream(path: String, headers: PackedStringArray, body: PackedByteArray, timeout: float, on_piece: Callable) -> Dictionary:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	var http := HTTPClient.new()
	var out := {"result": HTTPRequest.RESULT_CANT_CONNECT, "code": 0, "bytes": PackedByteArray()}
	if http.connect_to_host("127.0.0.1", port) != OK:
		return out
	var pieces := SpeechPieces.new()
	var bytes := PackedByteArray()
	var asked := false
	while true:
		http.poll()
		match http.get_status():
			HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_REQUESTING:
				pass
			HTTPClient.STATUS_CONNECTED:
				if asked:
					break  # Antwort ist vollständig
				asked = true
				if http.request_raw(HTTPClient.METHOD_POST, path, headers, body) != OK:
					return out
			HTTPClient.STATUS_BODY:
				out["code"] = http.get_response_code()
				var chunk := http.read_response_body_chunk()
				while not chunk.is_empty():
					bytes.append_array(chunk)
					if on_piece.is_valid() and out["code"] == 200:
						_hand_over(pieces.feed(chunk), on_piece)
					http.poll()
					chunk = http.read_response_body_chunk() if http.get_status() == HTTPClient.STATUS_BODY else PackedByteArray()
			_:
				if bytes.is_empty() or http.get_status() != HTTPClient.STATUS_DISCONNECTED:
					out["result"] = HTTPRequest.RESULT_CONNECTION_ERROR if asked else HTTPRequest.RESULT_CANT_CONNECT
					return out
				break  # Dienst schließt die Verbindung am Ende selbst
		if Time.get_ticks_msec() > deadline:
			out["result"] = HTTPRequest.RESULT_TIMEOUT
			return out
		await get_tree().process_frame
	if out["code"] == 0:
		out["code"] = http.get_response_code()
	if on_piece.is_valid() and out["code"] == 200:
		_hand_over(pieces.finish(), on_piece)
	out["result"] = HTTPRequest.RESULT_SUCCESS
	out["bytes"] = bytes
	return out


static func _hand_over(piece: PackedByteArray, on_piece: Callable) -> void:
	if not piece.is_empty() and on_piece.is_valid():
		on_piece.call(piece)


func _http(path: String, method: HTTPClient.Method, headers: PackedStringArray, body: PackedByteArray, timeout: float) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout
	add_child(http)
	var error := http.request_raw("http://127.0.0.1:%d%s" % [port, path], headers, method, body)
	if error != OK:
		http.queue_free()
		return {"result": HTTPRequest.RESULT_CANT_CONNECT, "code": 0, "bytes": PackedByteArray()}
	var completed: Array = await http.request_completed
	http.queue_free()
	return {"result": completed[0], "code": completed[1], "bytes": completed[3]}
