class_name ClaimExtractor
extends RefCounted
## Holt höchstens eine Behauptung aus dem Spielertext. Ablauf:
## Regel-Vorfilter -> Sprachmodell wählt aus festen Listen -> ClaimValidator.

const PROMPT_PATH := "res://data/prompts/claim_extract.v1.txt"
const MEANING_PATH := "res://data/prompts/claim_meaning.v1.txt"


## Coroutine. Leeres Dictionary = nichts Weitererzählenswertes.
## "listener" = der NPC, mit dem der Spieler spricht.
## "people" = wer vorher im Gespräch genannt wurde (Fürwort -> NPC).
static func extract(text_gen: TextGen, content: WorldContent, message: String, mode: String, listener := "", people := {}) -> Dictionary:
	message = ClaimValidator.with_people(content, message, people)
	var candidates := ClaimValidator.candidates(content, message, listener)
	if candidates.is_empty():
		return await _by_meaning(text_gen, content, message) if mode == "llm" else {}
	# Ein ausdrücklicher Widerruf in derselben Äußerung unterdrückt den Vorwurf.
	if RegEx.create_from_string("(?i)[.!;,]\\s*(?:actually[ ,]+)?no[ ,]+(?:he|she|they) (?:did not|didn't|doesn't|does not)[.!]*\\s*$").search(message) != null:
		return {}
	# Die im Tagebuch vorgeschlagene Richtigstellung ist eindeutig.
	var clear_defence := "(?i)^\\s*[a-z'-]+(?: is|'s) (?:really )?honest[.!]*\\s*$|^[^.!?;]+,\\s*i never (?:get|got) short[ -]changed there[.!]*\\s*$"
	if candidates.size() == 1 and RegEx.create_from_string(clear_defence).search(message) != null and candidates[0]["negated"]:
		return ClaimValidator.validate(content, message, candidates[0], listener)
	# Direkter Vorwurf ("You cheat!"): eindeutig, braucht kein Modell
	for candidate: Dictionary in candidates:
		if candidate["subject"] == listener and ClaimValidator.is_direct(content, message, candidate["predicate"]):
			var direct := ClaimValidator.validate(content, message, candidate, listener)
			if not direct.is_empty():
				return direct
	if mode == "llm":
		var request := build_request(content, message)
		var result: TextGenResult = await text_gen.generate(request)
		if result.ok and SchemaCheck.validate(result.data, request.schema).is_empty():
			for proposal: Dictionary in result.data["claims"]:
				return ClaimValidator.validate(content, message, proposal, listener)
			return {}
		print("ClaimExtractor: model unusable (%s), using rules" % result.error_message)
	for candidate: Dictionary in candidates:
		var claim := ClaimValidator.validate(content, message, candidate, listener)
		if not claim.is_empty():
			return claim
	return {}


## Kein Stichwort, aber eine Aussage über jemanden ("Bram puts his thumb on the scale").
static func _by_meaning(text_gen: TextGen, content: WorldContent, message: String) -> Dictionary:
	if not ClaimValidator.may_mean_something(content, message):
		return {}
	var request := build_request(content, message)
	request.system_prompt = _fill(MEANING_PATH, content)
	var entry: Dictionary = request.schema["properties"]["claims"]["items"]
	entry["required"] = ["subject", "predicate", "evidence"]
	entry["properties"].erase("is_question")
	entry["properties"].erase("negated")
	entry["properties"]["evidence"] = {"type": "string", "maxLength": 200}
	var result: TextGenResult = await text_gen.generate(request)
	if not result.ok or not SchemaCheck.validate(result.data, request.schema).is_empty() or result.data["claims"].is_empty():
		return {}
	return ClaimValidator.validate_meaning(content, message, result.data["claims"][0])


static func _fill(path: String, content: WorldContent) -> String:
	var people: Array[String] = []
	for npc: String in content.npcs:
		people.append("- %s = %s" % [npc, content.npc_name(npc)])
	var kinds: Array[String] = []
	for predicate: String in content.predicates:
		var info: Dictionary = content.predicates[predicate]
		kinds.append("- %s = %s" % [predicate, info.get("hint", str(info["text"]).format({"subject": "someone"}))])
	return FileAccess.get_file_as_string(path).replace("{people}", "\n".join(people)).replace("{predicates}", "\n".join(kinds))


static func build_request(content: WorldContent, message: String) -> TextGenRequest:
	var request := TextGenRequest.new()
	request.role = "extractor"
	request.max_tokens = 120
	request.system_prompt = _fill(PROMPT_PATH, content)
	request.messages = [{"role": "user", "content": message}]
	request.schema = {
		"type": "object",
		"required": ["claims"],
		"properties": {"claims": {"type": "array", "maxItems": 1, "items": {
			"type": "object",
			"required": ["subject", "predicate", "negated", "is_question"],
			"properties": {
				"subject": {"type": "string", "enum": content.npcs.keys()},
				"predicate": {"type": "string", "enum": content.predicates.keys()},
				"negated": {"type": "boolean"},
				"is_question": {"type": "boolean"},
			},
		}}},
	}
	return request
