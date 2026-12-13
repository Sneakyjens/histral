class_name OllamaTextGen
extends TextGen
## Adapter für Ollama (lokaler Server). Nur diese Datei kennt Ollama-Eigenheiten.
## Wirft nie: Fehler stehen im TextGenResult.

signal warm_up_finished

var base_url := "http://127.0.0.1:11434"
var timeout_sec := 30.0
var warmup_timeout_sec := 180.0
var keep_alive := "30m"
var roles: Dictionary = {}  # Rolle -> Einstellungen (Modell, Sampling), kommt aus der Config

var _warming := false


func generate(request: TextGenRequest) -> TextGenResult:
	var started := Time.get_ticks_msec()
	var settings: Dictionary = roles.get(request.role, {})
	if settings.is_empty():
		return TextGenResult.failure(TextGenResult.ErrorKind.UNAVAILABLE, "no config for role '%s'" % request.role)
	var model := str(settings.get("model", ""))

	# Läuft gerade das Aufwärmen, darauf warten statt ins Zeitlimit zu laufen
	if _warming:
		await warm_up_finished

	var messages: Array = [{"role": "system", "content": request.system_prompt}]
	messages.append_array(request.messages)
	var options := {"num_predict": request.max_tokens}
	for key: String in ["temperature", "top_p", "top_k", "presence_penalty", "num_ctx"]:
		if settings.has(key):
			options[key] = settings[key]
	if request.seed_value >= 0:
		options["seed"] = request.seed_value
	var body := {
		"model": model,
		"messages": messages,
		"think": false,
		"stream": false,
		"keep_alive": keep_alive,
		"options": options,
	}
	if not request.schema.is_empty():
		body["format"] = _whole_floats_to_ints(request.schema)

	var response := await _http("/api/chat", HTTPClient.METHOD_POST, body, timeout_sec)
	var latency := Time.get_ticks_msec() - started
	var net_result: int = response["result"]
	if net_result != HTTPRequest.RESULT_SUCCESS:
		var kind := TextGenResult.ErrorKind.TIMEOUT if net_result == HTTPRequest.RESULT_TIMEOUT else TextGenResult.ErrorKind.UNAVAILABLE
		return TextGenResult.failure(kind, "network result %d" % net_result, model, latency)
	var code: int = response["code"]
	var text: String = response["text"]
	if code != 200:
		return TextGenResult.failure(TextGenResult.ErrorKind.HTTP, "status %d: %s" % [code, text.left(200)], model, latency)

	var envelope: Variant = JSON.parse_string(text)
	var message: Variant = envelope.get("message") if envelope is Dictionary else null
	if not message is Dictionary:
		return TextGenResult.failure(TextGenResult.ErrorKind.PARSE, "no message in response", model, latency)
	var content := str(message.get("content", ""))
	var parsed: Variant = JSON.parse_string(content)
	if not parsed is Dictionary:
		var failed := TextGenResult.failure(TextGenResult.ErrorKind.PARSE, "reply is not a JSON object", model, latency)
		failed.raw_text = content
		return failed
	return TextGenResult.success(parsed, model, latency, content)


## Coroutine: true, wenn der Ollama-Server antwortet.
func is_available() -> bool:
	var response := await _http("/api/tags", HTTPClient.METHOD_GET, {}, 5.0)
	return response["result"] == HTTPRequest.RESULT_SUCCESS and response["code"] == 200


## Lädt das Modell vor (Kaltstart kann über eine Minute dauern).
func warm_up() -> void:
	if _warming:
		return
	var settings: Dictionary = roles.get("main_npc", {})
	if settings.is_empty():
		return
	_warming = true
	# Ohne "messages" lädt Ollama das Modell nur
	var body := {"model": str(settings.get("model", "")), "keep_alive": keep_alive, "stream": false}
	# Mit demselben Kontext wie im Gespräch laden, sonst muss das Modell erneut starten.
	if settings.has("num_ctx"):
		body["options"] = {"num_ctx": int(settings["num_ctx"])}
	await _http("/api/chat", HTTPClient.METHOD_POST, body, warmup_timeout_sec)
	_warming = false
	warm_up_finished.emit()


## Godot liest JSON-Zahlen als Float (300 -> 300.0). Ollama lehnt im Schema
## z. B. "maxLength": 300.0 ab, deshalb ganze Zahlen zurück zu int machen.
func _whole_floats_to_ints(value: Variant) -> Variant:
	if value is Dictionary:
		var fixed := {}
		for key in value:
			fixed[key] = _whole_floats_to_ints(value[key])
		return fixed
	if value is Array:
		var fixed_array := []
		for item in value:
			fixed_array.append(_whole_floats_to_ints(item))
		return fixed_array
	if value is float and is_equal_approx(value, round(value)):
		return int(value)
	return value


## Eine HTTP-Anfrage mit eigenem HTTPRequest-Knoten (einer schafft nur eine gleichzeitig).
func _http(path: String, method: HTTPClient.Method, body: Dictionary, timeout: float) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = timeout
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var payload := JSON.stringify(body) if method == HTTPClient.METHOD_POST else ""
	var error := http.request(base_url + path, headers, method, payload)
	if error != OK:
		http.queue_free()
		return {"result": HTTPRequest.RESULT_CANT_CONNECT, "code": 0, "text": ""}
	var completed: Array = await http.request_completed
	http.queue_free()
	var bytes: PackedByteArray = completed[3]
	return {"result": completed[0], "code": completed[1], "text": bytes.get_string_from_utf8()}
