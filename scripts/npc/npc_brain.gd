class_name NpcBrain
extends RefCounted
## "Gehirn" eines NPCs: baut aus Profil + Prompt-Datei die Anfrage ans
## Sprachmodell und liefert bei Ausfall einen Ersatzsatz. Kennt kein Modell.

const PROMPT_PATH := "res://data/prompts/npc_dialogue.v1.txt"
const SCHEMA_PATH := "res://data/schemas/npc_reply.v1.json"

var npc_name: String
var persona: String
var speech_style: String
var fallback_lines: Array[String]
var memory_text := "You have not met this player before."


func _init(p_name: String, p_persona: String, p_style: String, p_fallbacks: Array[String]) -> void:
	npc_name = p_name
	persona = p_persona
	speech_style = p_style
	fallback_lines = p_fallbacks


func build_request(player_message: String) -> TextGenRequest:
	var request := TextGenRequest.new()
	request.system_prompt = _fill_template()
	request.messages = [{"role": "user", "content": player_message}]
	request.schema = _load_schema()
	return request


## Coroutine (mit await aufrufen). Liefert immer {"say", "actions", "fallback"}.
func ask(text_gen: TextGen, player_message: String) -> Dictionary:
	var result: TextGenResult = await text_gen.generate(build_request(player_message))
	var say := ""
	if result.ok:
		say = str(result.data.get("say", "")).strip_edges()
	if say.is_empty():
		print("NpcBrain: fallback for %s (error=%s %s)" % [npc_name, result.error, result.error_message])
		return {"say": _fallback_line(), "actions": [], "fallback": true}
	return {"say": say, "actions": result.data.get("actions", []), "fallback": false}


func _fill_template() -> String:
	var template := FileAccess.get_file_as_string(PROMPT_PATH)
	return (
		template
		. replace("{npc_name}", npc_name)
		. replace("{persona}", persona)
		. replace("{style}", speech_style)
		. replace("{memory}", memory_text)
	)


func _load_schema() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCHEMA_PATH))
	return parsed if parsed is Dictionary else {}


func _fallback_line() -> String:
	if fallback_lines.is_empty():
		return "..."
	return fallback_lines.pick_random()
