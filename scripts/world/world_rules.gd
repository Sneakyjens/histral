class_name WorldRules
extends RefCounted
## Die Regeln der Welt: wer was glaubt und wie es Beziehungen verändert.
## Ohne Sprachmodell und ohne Zufall, damit testbar und später serverfähig.

const BELIEVED := 50  # ab hier gilt etwas als geglaubt
const MAX_QUOTES := 2  # so viele Sätze des Spielers behält ein NPC
const MAX_QUOTE_CHARS := 120


static func scale_clue(state: WorldState) -> String:
	if state.seed % 2 == 0:
		return "Two weights, each stamped one pound. You swap them. The right pan still sinks. A bent pin catches under the beam."
	return "You swap two one-pound weights. The beam settles level both ways. A trail of grain leads to a split seam in the sack."


static func claim_id(state: WorldState, subject: String, predicate: String, negated: bool, origin: String) -> String:
	for id: String in state.claims:
		var claim: Dictionary = state.claims[id]
		if claim["subject"] == subject and claim["predicate"] == predicate and claim["negated"] == negated:
			return id
	var new_id := "c%d" % (state.claims.size() + 1)
	state.claims[new_id] = {"subject": subject, "predicate": predicate, "negated": negated, "origin": origin}
	return new_id


## "source" erzählt "listener" die Behauptung. Gibt die Ereignisnummer zurück,
## -1 wenn der Zuhörer sie schon kennt.
static func tell(state: WorldState, content: WorldContent, listener: String, source: String, claim: String, origin: String, cause := -1) -> int:
	var known: Dictionary = state.knowledge.get_or_add(listener, {})
	if state.knowledge.get(source, {}).has(claim):
		var told: Array = state.knowledge[source][claim]["told_to"]
		if not listener in told:
			told.append(listener)
	if known.has(claim):
		return -1
	var info: Dictionary = state.claims[claim]
	var skepticism := int(content.npcs.get(listener, {}).get("skepticism", 50))
	var belief := 50 + state.relation(listener, source, "trust") / 2 - skepticism / 2
	if _believes_opposite(state, listener, info):
		belief -= 20
	belief = clampi(belief, 0, 100)
	var from_player := not content.npcs.has(source)
	var seq := state.add_event("claim_told" if from_player else "claim_spread", source, listener, claim, cause, {"belief": belief})
	known[claim] = {"belief": belief, "heard_from": source, "origin": origin, "event": seq, "told_to": [], "mentioned": false}
	_pass_on_name(state, source, listener, origin)
	if from_player and _lie_exposed(state, content, listener, source, claim, info, seq):
		return seq
	if belief >= BELIEVED or info["subject"] == listener:
		retire_opposite(state, listener, info)
	if info["subject"] == listener:
		_react_as_subject(state, content, listener, origin, claim, seq)
	elif belief >= BELIEVED:
		_react_as_listener(state, content, listener, claim)
	return seq


## Das Ereignis bleibt in der Chronik. Für Preise, Weitererzählen und
## Gespräch gilt nach einer glaubhaften Korrektur nur die neue Fassung.
static func retire_opposite(state: WorldState, listener: String, info: Dictionary) -> void:
	var known: Dictionary = state.knowledge.get(listener, {})
	for id: String in known:
		var old: Dictionary = state.claims[id]
		if old["subject"] == info["subject"] and old["predicate"] == info["predicate"] and old["negated"] != info["negated"]:
			known[id]["belief"] = 0
			known[id]["superseded"] = true
			known[id]["mentioned"] = true


static func reconcile_memory(state: WorldState) -> void:
	for npc: String in state.knowledge:
		var latest := {}
		var known: Dictionary = state.knowledge[npc]
		for id: String in known:
			var info: Dictionary = state.claims[id]
			var key := "%s:%s" % [info["subject"], info["predicate"]]
			if known[id].get("superseded", false) or (int(known[id]["belief"]) < BELIEVED and info["subject"] != npc):
				continue
			if not latest.has(key) or int(known[id]["event"]) > int(known[latest[key]]["event"]):
				latest[key] = id
		for id: String in latest.values():
			retire_opposite(state, npc, state.claims[id])


static func learn_name(state: WorldState, npc: String, player_id: String, player_name: String) -> void:
	if state.player_name(npc, player_id) == player_name:
		return
	var of_npc: Dictionary = state.player_names.get_or_add(npc, {})
	of_npc[player_id] = player_name
	state.add_event("name_learned", player_id, npc, "", -1, {"name": player_name})


## Mit dem Gerücht wandert auch der Name dessen, der es in die Welt gesetzt hat.
static func _pass_on_name(state: WorldState, source: String, listener: String, origin: String) -> void:
	var name_at_source := state.player_name(source, origin)
	if not name_at_source.is_empty() and state.player_name(listener, origin).is_empty():
		learn_name(state, listener, origin, name_at_source)


## Wer von Gerede über sich selbst erfährt, nimmt es dem Urheber übel (oder dankt ihm).
static func _react_as_subject(state: WorldState, content: WorldContent, subject: String, origin: String, claim: String, cause: int) -> void:
	var info: Dictionary = state.claims[claim]
	var severity := int(content.predicates.get(info["predicate"], {}).get("severity", 0))
	if severity == 0:
		return
	var change := severity * 15 if info["negated"] else -severity * 20
	var regard := state.relation(subject, origin, "regard") + change
	state.set_relation(subject, origin, "regard", regard)
	state.add_event("relation_changed", subject, origin, claim, cause, {"change": change, "regard": state.relation(subject, origin, "regard")})


static func _believes_opposite(state: WorldState, listener: String, info: Dictionary) -> bool:
	var known: Dictionary = state.knowledge.get(listener, {})
	for id: String in known:
		var other: Dictionary = state.claims[id]
		if other["subject"] == info["subject"] and other["predicate"] == info["predicate"] \
				and other["negated"] != info["negated"] and int(known[id]["belief"]) >= BELIEVED:
			return true
	return false


## Ein neues Gespräch zwischen "npc" und dem Spieler beginnt.
static func begin_encounter(state: WorldState, npc: String, player_id: String) -> void:
	var memory := _encounter(state, npc, player_id)
	memory["count"] += 1
	memory["last_tick"] = state.tick


## Wörtlich merken, was der Spieler gesagt hat. Nur für den Prompt, nie Weltwissen.
static func note_encounter(state: WorldState, npc: String, player_id: String, said: String) -> void:
	var quote := said
	# Zeichen entfernen, mit denen ein Zitat aus seinem Platz im Prompt ausbrechen könnte
	for mark: String in ["\n", "\r", "\t", "\"", "“", "”", "{", "}"]:
		quote = quote.replace(mark, " ")
	quote = quote.strip_edges().left(MAX_QUOTE_CHARS)
	if quote.is_empty():
		return
	var last_said: Array = _encounter(state, npc, player_id)["last_said"]
	last_said.append(quote)
	while last_said.size() > MAX_QUOTES:
		last_said.remove_at(0)


## Der NPC hat den Spieler auf dieses Gerede angesprochen.
static func mark_mentioned(state: WorldState, npc: String, claim: String) -> void:
	if state.knowledge.get(npc, {}).has(claim):
		state.knowledge[npc][claim]["mentioned"] = true


static func _encounter(state: WorldState, npc: String, player_id: String) -> Dictionary:
	var of_npc: Dictionary = state.encounters.get_or_add(npc, {})
	return of_npc.get_or_add(player_id, {"count": 0, "last_tick": 0, "last_said": []})


## Wer ein Gerücht über einen Dritten glaubt, sieht ihn danach anders (Betrug/Diebstahl/Lüge: schlechter,
## geglaubtes Dementi: etwas besser). Das ist die Folge für die Welt, nicht nur Text im Prompt.
static func _react_as_listener(state: WorldState, content: WorldContent, listener: String, claim: String) -> void:
	var info: Dictionary = state.claims[claim]
	var subject: String = info["subject"]
	if subject == listener or not content.npcs.has(subject):
		return
	var severity := int(content.predicates.get(info["predicate"], {}).get("severity", 0))
	if severity == 0:
		return
	var change := severity * 5 if info["negated"] else -severity * 8
	state.set_relation(listener, subject, "regard", state.relation(listener, subject, "regard") + change)


## Steht die Wahrheit in rules.json ("truths": "subject:predicate" -> gilt es?) und widerspricht der Spieler ihr,
## fliegt die Lüge auf, sobald der Betroffene selbst oder ein skeptischer NPC (skepticism >= 60) sie hört.
## Folge: Ereignis "lie_exposed", der Hörer glaubt es nicht, Vertrauen und Wertschätzung zum Spieler sinken.
static func _lie_exposed(state: WorldState, content: WorldContent, listener: String, player_id: String, claim: String, info: Dictionary, cause: int) -> bool:
	var truths: Dictionary = content.rules.get("truths", {}).duplicate()
	truths.merge(state.facts, true)  # Ereignisse haben Vorrang
	var key := "%s:%s" % [info["subject"], info["predicate"]]
	if not truths.has(key) or bool(truths[key]) == (not info["negated"]):
		return false
	var knows_better: bool = info["subject"] == listener or int(content.npcs.get(listener, {}).get("skepticism", 50)) >= 60
	if not knows_better:
		return false
	state.knowledge[listener][claim]["belief"] = 0
	state.set_relation(listener, player_id, "trust", state.relation(listener, player_id, "trust") - 15)
	state.set_relation(listener, player_id, "regard", state.relation(listener, player_id, "regard") - 10)
	state.add_event("lie_exposed", player_id, listener, claim, cause, {})
	return true
