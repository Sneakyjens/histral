class_name ClaimValidator
extends RefCounted
## "KI schlägt vor, Regeln entscheiden": Ein Gerücht entsteht nur, wenn Name und
## Stichwort wörtlich im Spielertext stehen und es keine Frage ist.
## Ausnahme: ein direkter Vorwurf an den Zuhörer ("You cheat!").

const NEGATION := "\\b(?:not|never|no)\\b|n['’]t\\b"
const HONEST := "\\b(?:is|was|seems|sounds|s|really is) (?:an? |really |quite |perfectly )?honest\\b"
## Positive Entlastung ohne Stichwort: "Bram weighs his goods fairly", "Elda charges fair prices"
const FAIR := "\\b(?:weighs|weighed|trades|deals|sells|charges|measures|scales are)\\b[^.!?;,]*\\b(?:fairly|honestly|justly|fair)\\b"
## Wer etwas nur weitererzählt ("Mira says Bram steals") ist nicht der Gegenstand der Behauptung
const SPEAKER_FRAME := "\\s+(?:says|said|told\\s+\\w+|tells\\s+\\w+|claims|claimed|thinks|thought|believes|believed|heard|whispers|whispered|mentioned)\\b(?:\\s+that)?"
## Indirekte Fragen und Anweisungen an den Zuhörer sind keine Behauptungen
const NOT_A_STATEMENT := "\\b(?:whether|asked|asks|asking|wonder|wondering|if|remember|forget|ignore|pretend|might|maybe|perhaps|possibly)\\b"
## Sorge oder Rat ist keine Entlastung ("take care so he does not scam you")
const ADVICE := "\\b(?:take care|careful|make sure|watch out|beware|don['’]t let|let|so (?:that )?(?:\\w+ )?\\w+ (?:does not|doesn['’]t))\\b"
## Wer direkt hinter dem Tatwort steht, ist das Opfer ("scamming Elda", "stole from Elda")
const VICTIM := "\\b(?:cheats|cheated|cheating|scams|scammed|scamming|swindles|swindled|swindling|overcharges|overcharged|overcharging|steals|stole|stealing|robs|robbed|robbing|lied|lies|lying)\\s+(?:to\\s+|from\\s+)?(?:poor\\s+|old\\s+)?%s\\b"
const UNCERTAIN := "\\b(?:will|would|should|could|can|going to|want|wants|hope|please|let|wish|think|guess)\\b"
## Zwischen "you" und Stichwort darf nur Füllwerk stehen ("you were robbed" zählt nicht)
const DIRECT_YOU := "\\byou(?:['’]re| are)?(?:\\s+(?:a|an|do|are|really|always|just|still|never|not|no|don['’]t|filthy|dirty))*\\s+"


## Kandidaten allein per Regel. "listener" = mit wem der Spieler spricht.
static func candidates(content: WorldContent, message: String, listener := "") -> Array:
	var found: Array = []
	for sentence in _resolved(content, message):
		for npc: String in content.npcs:
			for predicate: String in content.predicates:
				if _is_about(content, sentence, npc, predicate, listener):
					found.append({"subject": npc, "predicate": predicate, "negated": _is_negated(content, sentence, predicate, npc), "is_question": sentence.ends_with("?")})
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
	for sentence in _resolved(content, message):
		if sentence.ends_with("?") or _matches(sentence, NOT_A_STATEMENT):
			continue
		if negated and _matches(sentence, ADVICE):
			continue
		if negated != _is_negated(content, sentence, predicate, subject):
			continue
		if _is_about(content, sentence, subject, predicate, listener):
			return {"subject": subject, "predicate": predicate, "negated": negated}
	return {}


## Verneinung zählt nur im Teilsatz mit dem Stichwort
## ("Mira is a liar, do not believe her" ist keine Verneinung).
static func _is_negated(content: WorldContent, sentence: String, predicate: String, subject := "") -> bool:
	var clause_break := RegEx.create_from_string("(?i)[,;]|\\bbut\\b")
	var clauses := clause_break.sub(sentence, "|", true).split("|")
	# Mehrere Personen im Satz: zuerst der Teilsatz, der diese Person nennt ("Bram is not ill but Elda is ill")
	if not subject.is_empty():
		for clause in clauses:
			if _has_keyword(content, clause, predicate) and _mentions(content, clause, subject):
				return _clause_negated(clause, predicate)
	for clause in clauses:
		if _has_keyword(content, clause, predicate):
			return _clause_negated(clause, predicate)
	return _matches(sentence, NEGATION)


static func _clause_negated(clause: String, predicate: String) -> bool:
	var positive := predicate == "cheats_customers" and (_matches(clause, HONEST) or _matches(clause, FAIR))
	# "overcharges people who are not local" verneint die Herkunft der Kunden.
	if predicate == "cheats_customers" and _matches(clause, "\\b(?:cheats?|overcharges?|swindles?)\\s+.+\\bwho\\b"):
		clause = RegEx.create_from_string("(?i)\\bwho\\b.*$").sub(clause, "")
	return positive != _matches(clause, NEGATION)


## Direkter Vorwurf an den Zuhörer, ohne dass sein Name fallen muss.
static func is_direct(content: WorldContent, sentence: String, predicate: String) -> bool:
	for keyword in content.predicates[predicate].get("keywords", []):
		if _matches(sentence, DIRECT_YOU + str(keyword)):
			return true
	return false


static func _is_about(content: WorldContent, sentence: String, npc: String, predicate: String, listener: String) -> bool:
	var parts := _speaker_split(content, sentence, npc)
	if not parts.is_empty():
		return _is_about_text(content, parts[0], npc, predicate, listener) or _is_about_text(content, parts[1], npc, predicate, listener)
	return _is_about_text(content, sentence, npc, predicate, listener)


static func _is_about_text(content: WorldContent, sentence: String, npc: String, predicate: String, listener: String) -> bool:
	if npc == listener and is_direct(content, sentence, predicate):
		return true
	return _mentions(content, sentence, npc) and _has_keyword(content, sentence, predicate) \
			and not _only_addressed(content, sentence, npc) and not _only_victim(content, sentence, npc)


static func _only_victim(content: WorldContent, sentence: String, npc: String) -> bool:
	var rest := sentence
	for spoken in content.spoken_names(npc):
		rest = RegEx.create_from_string("(?i)" + VICTIM % spoken).sub(rest, "", true)
	return rest != sentence and not _mentions(content, rest, npc)


## Personen, auf die sich "he/she" in der nächsten Nachricht beziehen kann.
static func note_people(content: WorldContent, message: String, listener: String, people: Dictionary) -> void:
	for npc: String in content.npcs:
		if npc != listener and _mentions(content, message, npc):
			people[content.npcs[npc].get("pronoun", "")] = npc


## "I heard that he scams people" nach einer Frage zu Bram: "he" wird zu "Bram".
## Nur, wenn die Nachricht selbst niemanden mit diesem Fürwort nennt.
static func with_people(content: WorldContent, message: String, people: Dictionary) -> String:
	var forms := {"he": "he|him", "she": "she|her"}
	# "No it was him" berichtigt nur die Rückfrage und verneint die Aussage nicht.
	var text := RegEx.create_from_string("(?i)^\\s*no[ ,]+(?=(?:it|he|she|i)\\b)").sub(message, "")
	for pronoun: String in forms:
		if not people.has(pronoun):
			continue
		var named := false
		for npc: String in content.npcs:
			named = named or content.npcs[npc].get("pronoun", "") == pronoun and _mentions(content, message, npc)
		if not named:
			text = RegEx.create_from_string("(?i)\\b(?:%s)\\b" % forms[pronoun]).sub(text, content.npc_name(people[pronoun]))
	return text


## Lohnt die Frage ans Modell, obwohl kein Stichwort fällt? Nur bei einer Aussage über eine genannte Person.
static func may_mean_something(content: WorldContent, message: String) -> bool:
	for sentence in _resolved(content, message):
		if sentence.split(" ", false).size() < 3 or not _plain_statement(sentence):
			continue
		for npc: String in content.npcs:
			if _mentions(content, sentence, npc) and not _only_addressed(content, sentence, npc):
				return true
	return false


## Deutung ohne Stichwort. Das Modell muss die Belegstelle wörtlich nennen; Nur Vorwürfe,
## denn aus Lob ("Bram sells good grain") darf keine Entlastung werden.
static func validate_meaning(content: WorldContent, message: String, proposal: Dictionary) -> Dictionary:
	var subject := str(proposal.get("subject", ""))
	var predicate := str(proposal.get("predicate", ""))
	var evidence := str(proposal.get("evidence", "")).strip_edges().to_lower().trim_suffix(".")
	if not content.npcs.has(subject) or not content.predicates.has(predicate) or evidence.length() < 4:
		return {}
	for sentence in _resolved(content, message):
		if not _plain_statement(sentence) or not sentence.to_lower().contains(evidence):
			continue
		var told := " ".join(_speaker_split(content, sentence, subject)) if not _speaker_split(content, sentence, subject).is_empty() else sentence
		if _mentions(content, told, subject) and not _only_addressed(content, sentence, subject) and not _only_victim(content, told, subject):
			return {"subject": subject, "predicate": predicate, "negated": false}
	return {}


static func _plain_statement(sentence: String) -> bool:
	return not (sentence.ends_with("?") or _matches(sentence, NOT_A_STATEMENT) or _matches(sentence, ADVICE) or _matches(sentence, UNCERTAIN) or _matches(sentence, NEGATION))


## "Mira says Bram steals": Für Mira zählen nur Teile vor und nach dem Sprecher-Rahmen, nicht der Rahmen selbst.
static func _speaker_split(content: WorldContent, sentence: String, npc: String) -> Array[String]:
	for spoken in content.spoken_names(npc):
		var found := RegEx.create_from_string("(?i)\\b%s%s" % [spoken, SPEAKER_FRAME]).search(sentence)
		if found != null:
			return [sentence.left(found.get_start()), sentence.substr(found.get_end())]
	return []


## Nur angeredet ("Say, Bram, my horse is ill") heißt: Es geht nicht um diese
## Person – außer der Satz sagt "you" ("Bram, you cheat!").
static func _only_addressed(content: WorldContent, sentence: String, npc: String) -> bool:
	if _matches(sentence, "\\byou\\b"):
		return false
	for spoken in content.spoken_names(npc):
		if _matches(sentence, "(?:^|,)\\s*%s\\s*," % spoken) or _matches(sentence, ",\\s*%s[.!]*$" % spoken):
			return true
	return false


## "I met Bram. He cheats." -> "he" meint Bram. Nur wenn vorher in derselben
## Nachricht genau eine passende Person genannt wurde.
static func _resolved(content: WorldContent, message: String) -> Array[String]:
	var resolved: Array[String] = []
	var mentioned: Array[String] = []
	for sentence in _sentences(message):
		var named := false
		for npc: String in content.npcs:
			if _mentions(content, sentence, npc):
				named = true
				if not npc in mentioned:
					mentioned.append(npc)
		if not named:
			for pronoun: String in ["he", "she"]:
				var fitting := mentioned.filter(func(npc: String) -> bool: return content.npcs[npc].get("pronoun", "") == pronoun)
				if fitting.size() == 1 and _matches(sentence, "\\b%s\\b" % pronoun):
					sentence = RegEx.create_from_string("(?i)\\b%s\\b" % pronoun).sub(sentence, content.npc_name(fitting[0]))
					break
		resolved.append(sentence)
	return resolved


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
	if predicate == "cheats_customers" and (_matches(sentence, HONEST) or _matches(sentence, FAIR)):
		return true
	for keyword in content.predicates[predicate].get("keywords", []):
		if _matches(sentence, "\\b%s" % keyword):
			return true
	return false


static func _matches(text: String, pattern: String) -> bool:
	return RegEx.create_from_string("(?i)" + pattern).search(text) != null
