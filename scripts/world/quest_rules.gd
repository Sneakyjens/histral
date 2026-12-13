class_name QuestRules
extends RefCounted
## Aufträge: Daten in data/world/quests.json, Fortschritt je Spieler in WorldState.quests.
## Das Sprachmodell kennt Aufträge nur als Text im Prompt; ob einer gilt, entscheiden
## allein diese Regeln (Bedingungen "met", "told_claim", "quest_done", "gave", "kills", ohne Zufall).

const ACTIVE := "active"
const DONE := "done"


## Aufträge, die "npc" diesem Spieler jetzt anbieten kann.
static func offerable(state: WorldState, content: WorldContent, npc: String, player_id: String) -> Array[String]:
	var found: Array[String] = []
	for quest_id: String in content.quests:
		var quest: Dictionary = content.quests[quest_id]
		if quest["giver"] == npc and status(state, player_id, quest_id).is_empty() and _all(state, quest["requires"], player_id):
			if quest_id == "set_it_right" and _all(state, quest["goals"], player_id):
				continue
			found.append(quest_id)
	return found


static func status(state: WorldState, player_id: String, quest_id: String) -> String:
	return str(state.quests.get(player_id, {}).get(quest_id, {}).get("status", ""))


static func accept(state: WorldState, player_id: String, quest_id: String) -> void:
	var of_player: Dictionary = state.quests.get_or_add(player_id, {})
	of_player[quest_id] = {"status": ACTIVE, "since": state.tick, "since_seq": state.events.size(), "thanked": false}
	state.add_event("quest_started", player_id, "", "", -1, {"quest": quest_id})


## Prüft alle offenen Aufträge aller Spieler. Gibt [{"player", "quest"}] der neu erledigten zurück.
static func update_all(state: WorldState, content: WorldContent) -> Array[Dictionary]:
	var finished: Array[Dictionary] = []
	for player_id: String in state.quests:
		for quest_id: String in state.quests[player_id]:
			if state.quests[player_id][quest_id]["status"] != ACTIVE or not content.quests.has(quest_id):
				continue
			var quest: Dictionary = content.quests[quest_id]
			if not _all(state, quest["goals"], player_id, int(state.quests[player_id][quest_id].get("since_seq", 0))):
				continue
			state.quests[player_id][quest_id]["status"] = DONE
			state.quests[player_id][quest_id]["done_tick"] = state.tick
			TradeRules.add_coins(state, content, player_id, Economy.pay(state, content, str(quest["giver"]), int(quest.get("reward_coins", 0))))  # zahlt die Kasse des Auftraggebers
			for reward: Dictionary in quest["reward"]:
				var old := state.relation(reward["npc"], player_id, reward["key"])
				state.set_relation(reward["npc"], player_id, reward["key"], old + int(reward["delta"]))
			state.add_event("quest_done", player_id, "", "", -1, {"quest": quest_id})
			finished.append({"player": player_id, "quest": quest_id})
	return finished


## Satz für den Prompt von "npc" über Aufträge dieses Spielers; leer, wenn es nichts gibt.
## Verbraucht das einmalige "Bedanken" (thanked), darum nur beim Gesprächsbeginn aufrufen.
static func prompt_text(state: WorldState, content: WorldContent, npc: String, player_id: String) -> String:
	var parts := PackedStringArray()
	for quest_id: String in content.quests:
		var quest: Dictionary = content.quests[quest_id]
		if quest["giver"] != npc:
			continue
		var entry: Dictionary = state.quests.get(player_id, {}).get(quest_id, {})
		if entry.is_empty():
			continue
		if entry["status"] == ACTIVE:
			parts.append(str(quest["open"]))
		elif not entry["thanked"]:
			parts.append(str(quest["thanks"]))
			entry["thanked"] = true
	for quest_id in offerable(state, content, npc, player_id):
		parts.append(str(content.quests[quest_id]["offer"]))
		accept(state, player_id, quest_id)
	return " ".join(parts)


## Aufträge eines Spielers als Zeilen für die Chronik.
static func chronicle_lines(state: WorldState, content: WorldContent, player_id: String) -> Array[String]:
	var lines: Array[String] = []
	for quest_id: String in state.quests.get(player_id, {}):
		if not content.quests.has(quest_id):
			continue
		var quest: Dictionary = content.quests[quest_id]
		var done: bool = state.quests[player_id][quest_id]["status"] == DONE
		lines.append("%s %s: %s" % ["[x]" if done else "[ ]", quest["title"], quest["summary"]])
	return lines


static func _all(state: WorldState, conditions: Array, player_id: String, since_seq := 0) -> bool:
	for condition: Dictionary in conditions:
		if not _holds(state, condition, player_id, since_seq):
			return false
	return true


static func _holds(state: WorldState, condition: Dictionary, player_id: String, since_seq := 0) -> bool:
	match str(condition["type"]):
		"met":
			return int(state.encounters.get(condition["npc"], {}).get(player_id, {}).get("count", 0)) >= int(condition.get("times", 1))
		"quest_done":
			return status(state, player_id, str(condition["quest"])) == DONE
		"gave":
			var total := 0
			for event: Dictionary in state.events:
				if int(event["seq"]) >= since_seq and event["type"] == "gift" and event["actor"] == player_id and event["target"] == condition["npc"] and event["data"]["item"] == condition["item"]:
					total += int(event["data"]["quantity"])
			return total >= int(condition.get("quantity", 1))
		"kills":
			var killed := 0
			for event: Dictionary in state.events:
				if int(event["seq"]) >= since_seq and event["type"] == "loot" and event["actor"] == player_id and event["data"].get("reason", "") == "kill":
					killed += 1
			return killed >= int(condition["count"])
		"told_claim":
			for claim_id: String in state.claims:
				var claim: Dictionary = state.claims[claim_id]
				if claim["subject"] != condition["subject"] or claim["predicate"] != condition["predicate"] or claim["negated"] != condition["negated"]:
					continue
				for event: Dictionary in state.events:
					if int(event["seq"]) >= since_seq and event["type"] == "claim_told" and event["claim"] == claim_id and event["actor"] == player_id:
						var judge := str(condition.get("believed_by", ""))
						if judge.is_empty() or int(state.knowledge.get(judge, {}).get(claim_id, {}).get("belief", 0)) >= WorldRules.BELIEVED:
							return true
			return false
	return false
