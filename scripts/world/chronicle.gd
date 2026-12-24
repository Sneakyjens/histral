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
	if state.facts.get(player_id + ":ledger", false):
		news.push_front("Bram’s ledger · " + World.LEDGER)
	if state.facts.get(player_id + ":scales", false):
		news.push_front("At the mill · " + WorldRules.scale_clue(state))
	for site in state.landforms:
		if state.facts.has(player_id+":survey:"+site):
			var outcome := "Bring your survey to the mill."
			if state.facts.has("report:"+site):
				outcome = "Bram paid you for the report." if state.facts["report:"+site] == player_id else "Another traveller filed the report."
			news.push_front("%s site explored · %s"%[site.capitalize(),outcome])
	for promise: Dictionary in state.promises:
		if promise["player"] == player_id and promise["status"] == PromiseRules.OPEN:
			var left := int(promise["quantity"]) - PromiseRules._delivered(state, promise)
			if left <= 0:
				continue
			var seconds := (int(promise["due"]) - state.tick) * int(content.rules["tick_seconds"])
			news.push_front("Promised to %s · %d × %s · about %d min left" % [content.npc_name(promise["npc"]), left, content.items["items"][promise["item"]]["name"], maxi(1, ceili(float(seconds) / 60.0))])
	var quest_lines := QuestRules.chronicle_lines(state, content, player_id)
	var nature: Array = state.nature_log.slice(maxi(0, state.nature_log.size() - 6))
	var nothing_new := lines.is_empty() and quest_lines.is_empty() and news.is_empty() and nature.is_empty() and state.projects.is_empty()
	if nothing_new:
		lines.append(content.text("chronicle_empty"))
	if not news.is_empty():
		lines.append("Valley news")
		for text in news.slice(0, 8):
			lines.append("   · " + text)
		lines.append("")
	if not nothing_new:
		lines.append("Shared work")
		for text in Projects.journal_lines(state, content, player_id):
			lines.append("   · " + text)
		lines.append("")
	if not nothing_new:
		lines.append("The road")
		lines.append("   · " + Road.journal_line(state))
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


## Weg jedes Gerüchts als Kette von Personen, für die Schilder in der Chronik
static func chains(state: WorldState, content: WorldContent, player_id: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for claim: String in state.claims:
		var people: Array[Dictionary] = []
		var mine := false
		var told := false
		var extra := PackedStringArray()
		for event: Dictionary in state.events:
			if event["claim"] != claim:
				continue
			match event["type"]:
				"claim_told", "claim_spread":
					told = told or event["type"] == "claim_told"
					mine = mine or (event["type"] == "claim_told" and event["actor"] == player_id)
					var believes := int(event["data"]["belief"]) >= WorldRules.BELIEVED
					var about: bool = state.claims[claim]["subject"] == event["target"]
					_note(people, event["target"], "was told" if about else ("believes it" if believes else "doubts it"), believes and not about, false)
				"relation_changed":
					if event["target"] == player_id:
						var change := int(event["data"]["change"])
						var angry := int(event["data"]["regard"]) <= int(content.rules["hostile_regard"])
						_note(people, event["actor"], "grateful to you" if change > 0 else ("angry with you" if angry else "thinks less of you"), false, change < 0)
				"lie_exposed":
					_note(people, event["target"], "caught the lie", false, true)
				_:
					extra.append(_line(content, state.claims[claim], event))
		if people.is_empty() and extra.is_empty():
			continue
		var source := "You started this talk." if mine else ("Another traveller started this talk." if told else "")
		found.append({"text": content.claim_text(state.claims[claim]), "source": " ".join([source] + Array(extra)).strip_edges(), "people": people})
	return found


static func _note(people: Array[Dictionary], id: String, verdict: String, passes: bool, bad: bool) -> void:
	for person in people:
		if person["id"] == id:
			person.merge({"verdict": verdict, "bad": bad}, true)
			return
	people.append({"id": id, "verdict": verdict, "passes": passes, "bad": bad})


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
