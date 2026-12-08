class_name ClaimExtractor
extends RefCounted
## Holt höchstens eine Behauptung aus dem Spielertext. Ablauf:
## Regel-Vorfilter -> Sprachmodell wählt aus festen Listen -> ClaimValidator.

const PROMPT_PATH := "res://data/prompts/claim_extract.v1.txt"


## Coroutine. Leeres Dictionary = nichts Weitererzählenswertes.
## "listener" = der NPC, mit dem der Spieler spricht.
static func extract(text_gen: TextGen, content: WorldContent, message: String, mode: String, listener := "") -> Dictionary:
	var candidates := ClaimValidator.candidates(content, message, listener)
	if candidates.is_empty():
		return {}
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


static func build_request(content: WorldContent, message: String) -> TextGenRequest:
	var people: Array[String] = []
	for npc: String in content.npcs:
		people.append("- %s = %s" % [npc, content.npc_name(npc)])
	var kinds: Array[String] = []
	for predicate: String in content.predicates:
		var info: Dictionary = content.predicates[predicate]
		kinds.append("- %s = %s" % [predicate, info.get("hint", str(info["text"]).format({"subject": "someone"}))])
	var request := TextGenRequest.new()
	request.role = "extractor"
	request.max_tokens = 120
	request.system_prompt = FileAccess.get_file_as_string(PROMPT_PATH) \
		.replace("{people}", "\n".join(people)).replace("{predicates}", "\n".join(kinds))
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
