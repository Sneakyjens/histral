class_name NpcView
extends RefCounted
## Was ein NPC weiß und fühlt, für Prompt und Zurufe. Liest nur, ändert nichts.

const MAX_FACTS := 3


static func knowledge_text(state: WorldState, content: WorldContent, npc: String, player_id := "p1") -> String:
	var known: Dictionary = state.knowledge.get(npc, {})
	var ids: Array = known.keys().filter(func(id: String) -> bool: return not known[id].get("superseded", false))
	ids.sort_custom(func(a: String, b: String) -> bool: return int(known[a]["event"]) < int(known[b]["event"]))
	var sentences: Array[String] = []
	for claim: String in ids.slice(maxi(ids.size() - MAX_FACTS, 0)):
		var entry: Dictionary = known[claim]
		var info: Dictionary = state.claims[claim]
		if entry["origin"] == "world":
			if info["subject"] == npc:
				sentences.append("You have recovered and are well again." if info["negated"] else "You are ill. You know this yourself.")
			else:
				sentences.append("%s told you that %s." % [content.npc_name(entry["heard_from"]), content.claim_text(info)])
			continue
		var verdict := "verdict_believed" if int(entry["belief"]) >= WorldRules.BELIEVED else "verdict_doubted"
		if info["subject"] == npc:
			verdict = "verdict_self_defended" if info["negated"] else "verdict_self_accused"
		var source: String = entry["heard_from"]
		var from_player := not content.npcs.has(source)
		var values := {
			"source": _person(state, content, npc, source),
			"origin": _person(state, content, npc, entry["origin"]),
			"claim": content.claim_text(info, npc),
			"verdict": content.text(verdict),
		}
		if from_player and source != player_id:
			sentences.append("Another traveller told you that %s. %s" % [values["claim"], values["verdict"]])
		else:
			sentences.append(_capitalize(content.text("knowledge_from_player" if from_player else "knowledge_from_npc", values)))
	return "\n".join(sentences) if not sentences.is_empty() else "Nothing new."


## "hostile", "warm" oder "neutral"
static func mood(state: WorldState, content: WorldContent, npc: String, player_id: String) -> String:
	var regard := state.relation(npc, player_id, "regard")
	if regard <= int(content.rules["hostile_regard"]):
		return "hostile"
	return "warm" if regard >= int(content.rules["warm_regard"]) else "neutral"


static func attitude_text(state: WorldState, content: WorldContent, npc: String, player_id: String) -> String:
	var values := {"player": _person(state, content, npc, player_id), "accusation": "something bad about you"}
	var known: Dictionary = state.knowledge.get(npc, {})
	for claim: String in known:
		var info: Dictionary = state.claims[claim]
		if not known[claim].get("superseded", false) and info["subject"] == npc and not info["negated"] and known[claim]["origin"] == player_id:
			values["accusation"] = content.claim_text(info, npc)
	var attitude := content.text("attitude_" + mood(state, content, npc, player_id), values)
	if state.tick-int(state.facts.get(player_id+":well:"+npc,-10000)) < int(content.rules.day_ticks):
		attitude += " You saw this traveller draw water while you were by the village well."
	if state.inventory.get(player_id,{}).get("items",{}).get("wool_wrap",0)>0:
		attitude += " The traveller wears a russet woollen shawl with a gold border. Mention it only if relevant."
	attitude = (attitude+" "+Skills.prompt_text(state,content,npc,player_id)).strip_edges()
	if npc=="elda" and state.facts.has(player_id+":shared_loaf"):
		attitude += " This traveller shared a loaf from the inn oven with you."
	if npc=="elda" and state.facts.has("bakery:last"):
		attitude += " Your last decision at the oven: "+str(state.events[state.facts["bakery:last"]].data.text)
	if npc == "bram":
		for site in state.landforms:
			if state.facts.get("report:"+site) == player_id:
				attitude += " You paid this traveller for the first survey of the %s site."%site
	var index := int(state.facts.get(player_id+":delay:"+npc,-1))
	if index >= 0 and index < state.events.size():
		var memory: Dictionary = state.events[index]
		if memory.type == "pact_delay":
			attitude += " Once, after this traveller bought %s from you, you had to postpone a delivery to %s. Mention it only if relevant. They owed you nothing." % [memory.data.item,content.npc_name(memory.target)]
	return attitude


## Frühere Gespräche als Text für den Prompt; leer, wenn es noch keines gab.
static func past_talk_text(state: WorldState, content: WorldContent, npc: String, player_id: String) -> String:
	var memory: Dictionary = state.encounters.get(npc, {}).get(player_id, {})
	var count := int(memory.get("count", 0))
	if count == 0:
		return ""
	var sentence := content.text("past_talked_once" if count == 1 else "past_talked_often", {"count": count})
	var quotes := PackedStringArray()
	for quote: String in memory.get("last_said", []):
		quotes.append("\"%s\"" % quote)
	if not quotes.is_empty():
		sentence += " " + content.text("past_said", {"quotes": " and ".join(quotes)})
	return sentence


## Was der NPC im Vorbeigehen ruft: {key, values, claim?} oder {} (er schweigt).
static func bark(state: WorldState, content: WorldContent, npc: String, player_id: String) -> Dictionary:
	var known: Dictionary = state.knowledge.get(npc, {})
	var feeling := mood(state, content, npc, player_id)
	if feeling == "hostile":
		var angry := {}
		for claim: String in known:
			var info: Dictionary = state.claims[claim]
			if not known[claim].get("superseded", false) and info["subject"] == npc and not info["negated"] and known[claim]["origin"] == player_id:
				var accusation := str(content.predicates[info["predicate"]].get("first_person", ""))
				angry = {"key": "bark_hostile", "values": {"accusation": accusation}, "claim": claim}
		return angry
	for claim: String in known:
		var entry: Dictionary = known[claim]
		var source: String = entry["heard_from"]
		if entry["origin"] == player_id and content.npcs.has(source) and not entry.get("mentioned", false):
			var subject: String = state.claims[claim]["subject"]
			var values := {"source": content.npc_name(source), "subject": "me" if subject == npc else content.npc_name(subject)}
			return {"key": "bark_heard", "values": values, "claim": claim}
	var talents := Skills.known_to(state, content, npc, player_id)
	if not talents.is_empty() and state.tick % 3 == 0:
		return {"key": "bark_" + talents[0], "values": {}}
	if feeling == "warm":
		return {"key": "bark_warm", "values": {}}
	var known_name := state.player_name(npc, player_id)
	return {"key": "bark_name", "values": {"player": known_name}} if not known_name.is_empty() else {}


static func _person(state: WorldState, content: WorldContent, viewer: String, id: String) -> String:
	if content.npcs.has(id):
		return content.npc_name(id)
	var known_name := state.player_name(viewer, id)
	return known_name if not known_name.is_empty() else content.text("stranger")


static func _capitalize(sentence: String) -> String:
	return sentence.left(1).to_upper() + sentence.substr(1)
