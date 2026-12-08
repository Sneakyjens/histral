class_name ClaimValidator
extends RefCounted
## "KI schlägt vor, Regeln entscheiden": Ein Gerücht entsteht nur, wenn Name und
## Stichwort wörtlich im Spielertext stehen und es keine Frage ist.

const NEGATION := "\\b(?:not|never|no)\\b|n['’]t\\b"
## Indirekte Fragen und Anweisungen an den Zuhörer sind keine Behauptungen
const NOT_A_STATEMENT := "\\b(?:whether|asked|asks|asking|wonder|wondering|if|remember|forget|ignore|pretend)\\b"


## Kandidaten allein per Regel: Name + Stichwort im selben Satz.
static func candidates(content: WorldContent, message: String) -> Array:
	var found: Array = []
	for sentence in _sentences(message):
		for npc: String in content.npcs:
			if not _mentions(content, sentence, npc):
				continue
			for predicate: String in content.predicates:
				if _has_keyword(content, sentence, predicate):
					found.append({"subject": npc, "predicate": predicate, "negated": _matches(sentence, NEGATION), "is_question": sentence.ends_with("?")})
	return found


## Prüft einen Vorschlag. Leeres Dictionary = abgelehnt.
static func validate(content: WorldContent, message: String, proposal: Dictionary) -> Dictionary:
	var subject := str(proposal.get("subject", ""))
	var predicate := str(proposal.get("predicate", ""))
	if not content.npcs.has(subject) or not content.predicates.has(predicate):
		return {}
	if proposal.get("is_question", false):
		return {}
	for sentence in _sentences(message):
		if sentence.ends_with("?") or _matches(sentence, NOT_A_STATEMENT) or not _mentions(content, sentence, subject) or not _has_keyword(content, sentence, predicate):
			continue
		if bool(proposal.get("negated", false)) != _matches(sentence, NEGATION):
			continue
		if _only_addressed(content, sentence, subject):
			continue
		return {"subject": subject, "predicate": predicate, "negated": bool(proposal.get("negated", false))}
	return {}


## Nur angeredet ("Say, Bram, my horse is ill") heißt: Es geht nicht um diese
## Person – außer der Satz sagt "you" ("Bram, you cheat!").
static func _only_addressed(content: WorldContent, sentence: String, npc: String) -> bool:
	if _matches(sentence, "\\byou\\b"):
		return false
	for spoken in content.spoken_names(npc):
		if _matches(sentence, "(?:^|,)\\s*%s\\s*," % spoken) or _matches(sentence, ",\\s*%s[.!]*$" % spoken):
			return true
	return false


static func _sentences(message: String) -> Array[String]:
	var sentences: Array[String] = []
	for found in RegEx.create_from_string("[^.!?]+[.!?]*").search_all(message):
		var sentence := found.get_string().strip_edges()
		if not sentence.is_empty():
			sentences.append(sentence)
	return sentences


static func _mentions(content: WorldContent, sentence: String, npc: String) -> bool:
	for spoken in content.spoken_names(npc):
		if _matches(sentence, "\\b%s\\b" % spoken):
			return true
	return false


## Stichwort als Wortanfang ("cheat" trifft auch "cheats", "cheating").
static func _has_keyword(content: WorldContent, sentence: String, predicate: String) -> bool:
	for keyword in content.predicates[predicate].get("keywords", []):
		if _matches(sentence, "\\b%s" % keyword):
			return true
	return false


static func _matches(text: String, pattern: String) -> bool:
	return RegEx.create_from_string("(?i)" + pattern).search(text) != null
