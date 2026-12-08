class_name ClaimValidator
extends RefCounted
## "KI schlägt vor, Regeln entscheiden": Ein Gerücht entsteht nur, wenn Name und
## Stichwort wörtlich im Spielertext stehen und es keine Frage ist.
## Ausnahme: ein direkter Vorwurf an den Zuhörer ("You cheat!").

const NEGATION := "\\b(?:not|never|no)\\b|n['’]t\\b"
## Indirekte Fragen und Anweisungen an den Zuhörer sind keine Behauptungen
const NOT_A_STATEMENT := "\\b(?:whether|asked|asks|asking|wonder|wondering|if|remember|forget|ignore|pretend)\\b"
## Zwischen "you" und Stichwort darf nur Füllwerk stehen ("you were robbed" zählt nicht)
const DIRECT_YOU := "\\byou(?:['’]re| are)?(?:\\s+(?:a|an|do|are|really|always|just|still|never|not|no|don['’]t|filthy|dirty))*\\s+"


## Kandidaten allein per Regel. "listener" = mit wem der Spieler spricht.
static func candidates(content: WorldContent, message: String, listener := "") -> Array:
	var found: Array = []
	for sentence in _sentences(message):
		for npc: String in content.npcs:
			for predicate: String in content.predicates:
				if _is_about(content, sentence, npc, predicate, listener):
					found.append({"subject": npc, "predicate": predicate, "negated": _matches(sentence, NEGATION), "is_question": sentence.ends_with("?")})
	return found


## Prüft einen Vorschlag. Leeres Dictionary = abgelehnt.
static func validate(content: WorldContent, message: String, proposal: Dictionary, listener := "") -> Dictionary:
	var subject := str(proposal.get("subject", ""))
	var predicate := str(proposal.get("predicate", ""))
	var negated := bool(proposal.get("negated", false))
	if not content.npcs.has(subject) or not content.predicates.has(predicate):
		return {}
	if proposal.get("is_question", false):
		return {}
	for sentence in _sentences(message):
		if sentence.ends_with("?") or _matches(sentence, NOT_A_STATEMENT):
			continue
		if negated != _matches(sentence, NEGATION):
			continue
		if _is_about(content, sentence, subject, predicate, listener):
			return {"subject": subject, "predicate": predicate, "negated": negated}
	return {}


## Direkter Vorwurf an den Zuhörer, ohne dass sein Name fallen muss.
static func is_direct(content: WorldContent, sentence: String, predicate: String) -> bool:
	for keyword in content.predicates[predicate].get("keywords", []):
		if _matches(sentence, DIRECT_YOU + str(keyword)):
			return true
	return false


static func _is_about(content: WorldContent, sentence: String, npc: String, predicate: String, listener: String) -> bool:
	if npc == listener and is_direct(content, sentence, predicate):
		return true
	return _mentions(content, sentence, npc) and _has_keyword(content, sentence, predicate) \
			and not _only_addressed(content, sentence, npc)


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
