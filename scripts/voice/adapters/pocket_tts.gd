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
	return await _generate(request.text, resolve_voice(request.voice), timeout_sec)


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
	var exe := ProjectSettings.globalize_path(server_exe)
	if not FileAccess.file_exists(exe):
		push_warning("PocketTts: server missing (%s)" % exe)
		return false
	if not cache_dir.is_empty():
		OS.set_environment("HF_HOME", ProjectSettings.globalize_path(cache_dir))
	_pid = OS.create_process(exe, ["serve", "--host", "127.0.0.1", "--port", str(port)])
	return _pid > 0


func _generate(text: String, voice: String, timeout: float) -> TtsResult:
	var started := Time.get_ticks_msec()
	var body := ""
	var fields := {"text": text, "voice_url": voice}
	for key: String in fields:
		body += "--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % [BOUNDARY, key, fields[key]]
	body += "--%s--\r\n" % BOUNDARY
	var headers := PackedStringArray(["Content-Type: multipart/form-data; boundary=" + BOUNDARY])
	var response := await _http("/tts", HTTPClient.METHOD_POST, headers, body.to_utf8_buffer(), timeout)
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
