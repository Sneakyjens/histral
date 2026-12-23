class_name MockTextGen
extends TextGen
## Adapter mit festen Antworten: Spiel und Tests laufen ohne Ollama.

const REPLIES: Array[String] = [
	"[mock] The wind carries news, stranger.",
	"[mock] Mind the path. It remembers every step.",
	"[mock] Hm. You ask a lot for someone so new.",
]
const NAME_PATTERN := "(?i)\\b(?:i'm|i am|my name is|call me)\\s+([a-z][a-z\\-]{0,19})\\b"

var delay_sec := 0.6
var simulate_failure := false  # Tests: Ausfall der KI nachstellen

var _counter := 0


func generate(request: TextGenRequest) -> TextGenResult:
	var started := Time.get_ticks_msec()
	if delay_sec > 0.0:
		await get_tree().create_timer(delay_sec).timeout
	var latency := Time.get_ticks_msec() - started
	if simulate_failure:
		return TextGenResult.failure(TextGenResult.ErrorKind.UNAVAILABLE, "simulated failure", "mock", latency)

	# Gerüchte-Extraktion: der Mock erkennt nichts (Tests nutzen die Regeln)
	if request.schema.get("properties", {}).has("claims"):
		return TextGenResult.success({"claims": []}, "mock", latency)

	if request.schema.get("properties", {}).has("intent"):
		return TextGenResult.success({"intent": "none", "item": "none", "quantity": 1}, "mock", latency)

	var say: String = REPLIES[_counter % REPLIES.size()]
	_counter += 1
	var actions: Array = []
	var found_name := _find_name(_last_user_message(request))
	if not found_name.is_empty():
		actions.append({"type": "remember_player_name", "value": found_name})
		say = "[mock] Pleased to meet you, %s." % found_name
	return TextGenResult.success({"say": say, "actions": actions}, "mock", latency)


func is_available() -> bool:
	return true


func _last_user_message(request: TextGenRequest) -> String:
	for i in range(request.messages.size() - 1, -1, -1):
		var message: Dictionary = request.messages[i]
		if message.get("role", "") == "user":
			return str(message.get("content", ""))
	return ""


func _find_name(text: String) -> String:
	var regex := RegEx.new()
	regex.compile(NAME_PATTERN)
	var found := regex.search(text)
	return found.get_string(1) if found else ""
