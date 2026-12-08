class_name NpcView
extends RefCounted
## Was ein NPC weiß und fühlt, als Text für seinen Prompt. Liest nur, ändert nichts.

const MAX_FACTS := 3


static func knowledge_text(state: WorldState, content: WorldContent, npc: String) -> String:
	var known: Dictionary = state.knowledge.get(npc, {})
	var ids: Array = known.keys()
	var sentences: Array[String] = []
	for claim: String in ids.slice(maxi(ids.size() - MAX_FACTS, 0)):
		var entry: Dictionary = known[claim]
		var info: Dictionary = state.claims[claim]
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
		if info["subject"] == npc and not info["negated"] and known[claim]["origin"] == player_id:
			values["accusation"] = content.claim_text(info, npc)
	return content.text("attitude_" + mood(state, content, npc, player_id), values)


static func _person(state: WorldState, content: WorldContent, viewer: String, id: String) -> String:
	if content.npcs.has(id):
		return content.npc_name(id)
	var known_name := state.player_name(viewer, id)
	return known_name if not known_name.is_empty() else content.text("stranger")


static func _capitalize(sentence: String) -> String:
	return sentence.left(1).to_upper() + sentence.substr(1)
