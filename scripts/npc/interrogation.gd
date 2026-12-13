class_name Interrogation
extends RefCounted
## Verhör: Fragt der Spieler "Who told you that?", beantworten die Regeln, wer es erzählt hat und woher es stammt.
## Die Daten (heard_from, origin) gibt es seit den Gerüchten; hier wird nur der Satz für den Prompt gebaut.

const PHRASES := ["who told you", "who said", "who tells", "where did you hear", "where did you learn", "how do you know", "who spread", "who started", "who is saying", "who's saying"]


static func asks(text: String) -> bool:
	var lower := text.to_lower()
	for phrase: String in PHRASES:
		if lower.contains(phrase):
			return true
	return false


## Satz für den Prompt; leer, wenn der Spieler nicht fragt. Antwortet zum zuletzt gehörten Gerücht.
static func note(state: WorldState, content: WorldContent, npc: String, player_id: String, text: String) -> String:
	if not asks(text):
		return ""
	var known: Dictionary = state.knowledge.get(npc, {})
	var best := ""
	var best_event := -1
	for claim: String in known:
		var entry: Dictionary = known[claim]
		if int(entry.get("belief", 0)) > 0 and int(entry.get("event", 0)) >= best_event:
			best = claim
			best_event = int(entry.get("event", 0))
	if best.is_empty():
		return "The player asks who told you something, but you have heard no talk lately. Say so."
	var entry: Dictionary = known[best]
	var info: Dictionary = state.claims[best]
	var said := content.claim_text(info, npc)
	if entry["origin"] == "world":
		if info["subject"] == npc:
			return "You know your own health firsthand. Nobody told you."
		return "%s reported that %s. You heard it from %s." % [content.npc_name(info["subject"]), said, content.npc_name(entry["heard_from"])]
	var source := _who(state, content, npc, str(entry["heard_from"]), player_id)
	var origin := _who(state, content, npc, str(entry["origin"]), player_id)
	if str(entry["heard_from"]) == str(entry["origin"]):
		return "The player asks who told you that %s. Answer truthfully: %s told you." % [said, source]
	return "The player asks who told you that %s. Answer truthfully: %s told you, and %s heard it first from %s." % [said, source, "they" if source != "you" else "you yourself", origin]


static func _who(state: WorldState, content: WorldContent, npc: String, id: String, asker: String) -> String:
	if id == asker:
		return "you (the person you are talking to)"
	if content.npcs.has(id):
		return content.npc_name(id)
	var named := state.player_name(npc, id)
	return named if not named.is_empty() else "a traveller you do not know by name"
