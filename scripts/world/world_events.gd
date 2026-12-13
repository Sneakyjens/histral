class_name WorldEvents
extends RefCounted
## Ereignisse, die die Welt von selbst auslöst (ohne Spieler): ein NPC wird krank und wird wieder gesund.
## Der Würfel hängt nur an Seed und Takt (reproduzierbar). Das Ereignis verändert eine Tatsache (state.facts),
## der Betroffene kennt es und erzählt es weiter wie jedes Gerücht. Wer Gegenteiliges erzählt, dessen Lüge kann auffliegen.

const PREDICATE := "is_ill"


## Ein Teil der neuen Welten beginnt mit leeren Kornsäcken.
## Erst die reguläre Wirtschaft entscheidet, ob der Engpass behoben wird.
static func opening(state: WorldState, content: WorldContent) -> void:
	if state.seed % 3 == 0:
		Economy.stock(state, content, "elda", "bread")
		state.stocks["elda"]["bread"] = 1
		state.stocks["elda"]["grain"] = 0


static func roll(state: WorldState, content: WorldContent) -> void:
	_recover(state, content)
	if state.tick <= int(content.rules.get("illness_grace_ticks", 0)) or state.tick < int(state.facts.get("next_illness", 0)):
		return
	var chance := int(content.rules.get("event_chance_percent", 0))
	if chance <= 0 or _ill_now(state, content) != "":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([state.seed, state.tick, "event"])
	if rng.randi_range(0, 99) >= chance:
		return
	var candidates: Array = content.npcs.keys()
	candidates.sort()
	var pick: String = candidates[rng.randi_range(0, candidates.size() - 1)]
	_happen(state, content, pick, true)


static func _ill_now(state: WorldState, content: WorldContent) -> String:
	for npc: String in content.npcs:
		if state.facts.get("%s:%s" % [npc, PREDICATE], false) and state.facts.has("%s:since" % npc):
			return npc
	return ""


static func _recover(state: WorldState, content: WorldContent) -> void:
	var npc := _ill_now(state, content)
	if npc.is_empty():
		return
	if state.tick - int(state.facts["%s:since" % npc]) >= int(content.rules.get("illness_ticks", 12)):
		_happen(state, content, npc, false)


## ill = true: NPC wird krank; false: wieder gesund. Der NPC selbst weiß es sofort.
static func _happen(state: WorldState, content: WorldContent, npc: String, ill: bool) -> void:
	state.facts["%s:%s" % [npc, PREDICATE]] = ill
	if ill:
		state.facts["%s:since" % npc] = state.tick
	else:
		state.facts.erase("%s:since" % npc)
		state.facts["next_illness"] = state.tick + int(content.rules.get("illness_rest_ticks", 0))
	var claim := WorldRules.claim_id(state, npc, PREDICATE, not ill, "world")
	# Bei erneuter Erkrankung muss die Nachricht wieder wandern können.
	# Geheilte Personen dürfen nicht gleichzeitig als krank gelten.
	for listener: String in state.knowledge:
		var memory: Dictionary = state.knowledge[listener]
		for id: String in memory.keys():
			var old: Dictionary = state.claims[id]
			if old["subject"] == npc and old["predicate"] == PREDICATE:
				memory.erase(id)
	var seq := state.add_event("world_event", npc, npc, claim, -1, {"kind": "illness" if ill else "recovery", "belief": 100})
	var known: Dictionary = state.knowledge.get_or_add(npc, {})
	known[claim] = {"belief": 100, "heard_from": npc, "origin": "world", "event": seq, "told_to": [], "mentioned": false}
