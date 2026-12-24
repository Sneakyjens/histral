class_name NpcBrain
extends RefCounted
## "Gehirn" eines NPCs: baut die Anfrage ans Sprachmodell, prüft jede Antwort
## in drei Stufen (Adapter -> SchemaCheck -> NpcReplyValidator), wiederholt
## einmal bei Formfehlern und fällt sonst auf einen Ersatzsatz zurück.
## Merkt sich den Spielernamen und die letzten Sätze. Kennt kein Modell.

const PROMPT_PATH := "res://data/prompts/npc_dialogue.v4.txt"
const SCHEMA_PATH := "res://data/schemas/npc_reply.v1.json"
const MAX_ATTEMPTS := 2
const MAX_HISTORY_MESSAGES := 8

var npc_name: String
var persona: String
var speech_style: String
var fallback_lines: Array[String]
var player_name := ""  # Gedächtnis: gesetzt nur über die Aktion remember_player_name
var knowledge := "Nothing new."  # Gerede, das der NPC gehört hat
var attitude := "You have no strong feelings about the player yet."
var today := "Nothing special."  # Daybook: gilt für alle Spieler gleich
var past_talk := ""  # frühere Gespräche (NpcView.past_talk_text)

var topic := ""
var review := Callable()  # zusätzliche Prüfung des Satzes: "" = gut, sonst Hinweis für den zweiten Versuch
var _history: Array = []  # [{"role": "user"|"assistant", "content": "..."}]
var _schema: Dictionary = {}


func _init(p_name: String, p_persona: String, p_style: String, p_fallbacks: Array[String]) -> void:
	npc_name = p_name
	persona = p_persona
	speech_style = p_style
	fallback_lines = p_fallbacks


## Neues Gespräch: Satzverlauf leeren, Gedächtnis (Name) bleibt.
func begin_conversation() -> void:
	_history.clear()


func build_request(player_message: String) -> TextGenRequest:
	var request := TextGenRequest.new()
	request.system_prompt = _fill_template()
	request.schema = _get_schema()
	if RegEx.create_from_string("(?i)\\b"+NpcReplyValidator.INTRO+"\\s+").search(player_message) == null:
		request.system_prompt = request.system_prompt.get_slice("ACTION: remember_player_name",0).strip_edges()
		request.schema = request.schema.duplicate(true)
		request.schema.properties.actions.maxItems = 0
	if not topic.is_empty():
		request.system_prompt += "\nCURRENT CONVERSATION\n"+topic
	if player_name.is_empty():
		request.system_prompt += "\nYou are %s. The person talking to you is an unnamed visitor. Address them as you. No names in greetings or direct address." % npc_name
	if Net.dedicated and Net.players.size() > 1:
		request.system_prompt += "\nAnswer naturally in one short sentence, about eight words. Keep any essential details."
	request.messages = _history.duplicate()
	request.messages.append({"role": "user", "content": player_message})
	return request


## Coroutine (mit await aufrufen). Liefert immer {"say", "actions", "fallback", "attempts"}.
func ask(text_gen: TextGen, player_message: String) -> Dictionary:
	var request := build_request(player_message)
	var attempts := 0
	for attempt in MAX_ATTEMPTS:
		attempts += 1
		var result: TextGenResult = await text_gen.generate(request)
		if result.error == TextGenResult.ErrorKind.BUSY:
			return {"say":"Give me a moment. Ask me again shortly.", "actions":[], "fallback":true, "busy":true, "attempts":attempts}
		if result.error == TextGenResult.ErrorKind.STALE:
			return {"say":"", "actions":[], "fallback":true, "discard":true, "attempts":attempts}
		if not result.ok:
			print("NpcBrain[%s]: attempt %d failed (%s: %s)" % [npc_name, attempts, result.error, result.error_message])
			# Nur kaputte Antworten lohnen eine Wiederholung, nicht Ausfall oder Zeitlimit
			if result.error != TextGenResult.ErrorKind.PARSE:
				break
			continue
		var schema_problem := SchemaCheck.validate(result.data, request.schema)
		if not schema_problem.is_empty():
			print("NpcBrain[%s]: attempt %d schema problem: %s" % [npc_name, attempts, schema_problem])
			continue
		var verdict := NpcReplyValidator.validate(result.data, player_message)
		if not verdict["ok"]:
			print("NpcBrain[%s]: attempt %d rejected: %s" % [npc_name, attempts, verdict["problems"]])
			continue
		if player_name.is_empty() and _mistaken_identity(verdict.say):
			request.system_prompt += "\nTry again without addressing the visitor by a villager's name."
			continue
		var objection: String = str(review.call(verdict["say"])) if review.is_valid() else ""
		if not objection.is_empty():
			print("NpcBrain[%s]: attempt %d rejected: %s" % [npc_name, attempts, objection])
			request.system_prompt += "\nTry again. " + objection
			continue
		for problem in verdict["problems"]:
			print("NpcBrain[%s]: dropped action: %s" % [npc_name, problem])
		_apply_actions(verdict["actions"])
		_remember(player_message, verdict["say"])
		return {"say": verdict["say"], "actions": verdict["actions"], "fallback": false, "attempts": attempts}
	return {"say": _fallback_line(), "actions": [], "fallback": true, "attempts": attempts}


func _apply_actions(actions: Array) -> void:
	for action in actions:
		if action["type"] == "remember_player_name":
			player_name = str(action["value"])


func _remember(player_message: String, say: String) -> void:
	_history.append({"role": "user", "content": player_message})
	_history.append({"role": "assistant", "content": say})
	while _history.size() > MAX_HISTORY_MESSAGES:
		_history.remove_at(0)


func _memory_text() -> String:
	var text := "You have not met this player before."
	if not player_name.is_empty():
		# Der Name kann auch über Gerede gekommen sein, nicht nur vom Spieler selbst
		text = "You know this player's name: %s. Use it now and then, not in every reply. Never ask for their name." % player_name
	elif not past_talk.is_empty():
		text = "You do not know this player's name."
	return text if past_talk.is_empty() else text + " " + past_talk


func _fill_template() -> String:
	var template := FileAccess.get_file_as_string(PROMPT_PATH)
	return (
		template
		. replace("{npc_name}", npc_name)
		. replace("{persona}", persona)
		. replace("{style}", speech_style)
		. replace("{today}", today)
		. replace("{knowledge}", knowledge)
		. replace("{attitude}", attitude)
		. replace("{memory}", _memory_text())  # zuletzt: enthält Worte des Spielers
	)


func _get_schema() -> Dictionary:
	if _schema.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCHEMA_PATH))
		_schema = parsed if parsed is Dictionary else {}
	return _schema


func _fallback_line() -> String:
	if fallback_lines.is_empty():
		return "..."
	return fallback_lines.pick_random()


static func _mistaken_identity(line: String) -> bool:
	return RegEx.create_from_string("(?i)(?:^(?:hey|hello|hi|welcome|you are|you're|are you)[, ]+|,\\s+)(?:Mira|Elda|Bram)(?:[.!?]|,|$)").search(line) != null
