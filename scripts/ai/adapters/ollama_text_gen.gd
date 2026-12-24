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


const Queue := preload("res://scripts/ai/service_queue.gd")
var queue := Queue.new()
var measurements: Array[Dictionary] = []
var _since := Time.get_ticks_msec()
var _tokens := 0
var _busy_ms := 0
var _requests := 0

func _process(_delta: float) -> void:
	queue.expire()

func _exit_tree() -> void:
	queue.close()

func _current(request: TextGenRequest, world: WorldState) -> bool:
	return is_inside_tree() and World.state == world and (request.current.is_null() or (request.current.is_valid() and request.current.call()))

func generate(request: TextGenRequest) -> TextGenResult:
	var lane := Queue.Lane.BACKGROUND if request.background and request.role != "main_npc" else Queue.Lane.REPLY
	var job := await queue.acquire(request.player, lane, _current.bind(request, World.state))
	var result: TextGenResult
	var tokens := 0
	if job.started < 0:
		var kind := TextGenResult.ErrorKind.STALE if job.reason == "stale" else TextGenResult.ErrorKind.BUSY
		result = TextGenResult.failure(kind, job.reason)
	else:
		if _warming:
			await warm_up_finished
		if job.current():
			result = await _infer(request)
			tokens = result.tokens
		if not job.current():
			result = TextGenResult.failure(TextGenResult.ErrorKind.STALE, "stale")
	var now := Time.get_ticks_msec()
	var work := now - job.started if job.started >= 0 else 0
	result.latency_ms = now - job.queued
	_busy_ms += work
	_tokens += tokens
	_requests += 1
	var sample := {"seq":_requests, "role":request.role, "lane":lane, "wait_ms":result.latency_ms-work, "work_ms":work, "tokens":tokens, "error":result.error}
	measurements.append(sample)
	if measurements.size() > 256:
		measurements.pop_front()
	if OS.get_cmdline_user_args().has("server"):
		print("AI_USAGE ", JSON.stringify(sample), " ", JSON.stringify(hourly()))
	if job.started >= 0:
		queue.release(job)
	return result

## Hochrechnung je realer Betriebsstunde seit Adapterstart. Lokaler Betrieb ohne API-Gebühr.
func hourly() -> Dictionary:
	var elapsed := maxi(1, Time.get_ticks_msec() - _since)
	return {"elapsed_ms":elapsed, "requests":_requests, "tokens":_tokens, "busy_ms":_busy_ms,
		"tokens_per_hour":roundi(_tokens * 3600000.0 / elapsed), "busy_seconds_per_hour":roundi(_busy_ms * 3600.0 / elapsed)}

func _infer(request: TextGenRequest) -> TextGenResult:
	var started := Time.get_ticks_msec()
	var settings: Dictionary = roles.get(request.role, {})
	if settings.is_empty():
		return TextGenResult.failure(TextGenResult.ErrorKind.UNAVAILABLE, "no config for role '%s'" % request.role)
	var model := str(settings.get("model", ""))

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
	var answer := TextGenResult.success(parsed, model, latency, content)
	answer.tokens = int(envelope.get("prompt_eval_count", 0)) + int(envelope.get("eval_count", 0))
	return answer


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
