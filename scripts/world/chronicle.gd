class_name Chronicle
extends RefCounted
## Erzählt aus dem Ereignis-Protokoll, was passiert ist: je Behauptung eine Kette.


static func render(state: WorldState, content: WorldContent, player_id := "p1") -> Array[String]:
	var lines: Array[String] = []
	for claim: String in state.claims:
		var chain: Array[String] = []
		for event: Dictionary in state.events:
			if event["claim"] == claim:
				chain.append("   → " + _line(content, state.claims[claim], event))
		if chain.is_empty():
			continue
		if not lines.is_empty():
			lines.append("")
		lines.append(content.text("chronicle_claim", {"claim": content.claim_text(state.claims[claim])}))
		lines.append_array(chain)
	var news := SituationRules.news_lines(state, content)
	var quest_lines := QuestRules.chronicle_lines(state, content, player_id)
	var nature: Array = state.nature_log.slice(maxi(0, state.nature_log.size() - 6))
	if lines.is_empty() and quest_lines.is_empty() and news.is_empty() and nature.is_empty():
		lines.append(content.text("chronicle_empty"))
	if not news.is_empty():
		lines.append("Valley news")
		for text in news.slice(0, 8):
			lines.append("   · " + text)
		lines.append("")
	if not nature.is_empty():
		lines.append("The wild")
		for entry: Dictionary in nature:
			lines.append("   · " + str(entry["text"]))
		lines.append("")
	if not quest_lines.is_empty():
		if not lines.is_empty():
			lines.append("")
		lines.append("Tasks")
		lines.append_array(quest_lines)
	return lines


static func _line(content: WorldContent, claim: Dictionary, event: Dictionary) -> String:
	if event["type"] == "world_event":
		return content.text("chronicle_illness" if event["data"]["kind"] == "illness" else "chronicle_recovery", {"subject": content.npc_name(event["actor"])})
	if event["type"] == "relation_changed":
		var key := "chronicle_grateful"
		if int(event["data"]["change"]) < 0:
			key = "chronicle_angry" if int(event["data"]["regard"]) <= int(content.rules["hostile_regard"]) else "chronicle_hurt"
		return content.text(key, {"subject": content.npc_name(event["actor"])})
	var listener: String = event["target"]
	if event["type"] == "lie_exposed":
		return content.text("chronicle_exposed", {"listener": content.npc_name(listener)})
	var verdict := "chronicle_believes" if int(event["data"]["belief"]) >= WorldRules.BELIEVED else "chronicle_doubts"
	if claim["subject"] == listener:
		verdict = "chronicle_is_subject"
	var values := {"source": content.npc_name(event["actor"]), "listener": content.npc_name(listener), "verdict": content.text(verdict)}
	return content.text("chronicle_told" if event["type"] == "claim_told" else "chronicle_spread", values)
