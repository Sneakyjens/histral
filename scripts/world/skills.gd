class_name Skills
extends RefCounted
## Fertigkeiten wachsen durch Tun. Sie werden nicht gespeichert, sondern aus den Ereignissen
## der Welt gezählt: Alte Spielstände und neue Zahlen in skills.json gelten dadurch sofort.
## Je Fertigkeit und Spieltag zählt nur begrenzt viel, damit stures Wiederholen wenig bringt.

const ORDER: Array[String] = ["baking", "weaving", "fighting", "healing", "exploring"]


static func _entry(state: WorldState, content: WorldContent, who: String, skill: String) -> Dictionary:
	var cache := state.skill_cache
	if int(cache.get("next", 0)) > state.events.size():
		cache.clear()
	var people: Dictionary = cache.get_or_add("people", {})
	var cap := int(content.skills["daily_cap"])
	var day_ticks := int(content.rules.get("day_ticks", 36))
	for i in range(int(cache.get("next", 0)), state.events.size()):
		var event: Dictionary = state.events[i]
		var rule := _rule(content, event)
		if rule.is_empty():
			continue
		var of_person: Dictionary = people.get_or_add(event["actor"], {})
		var entry: Dictionary = of_person.get_or_add(rule["skill"], {"xp": 0, "level": 0, "day": -1, "today": 0, "deeds": {}})
		var day := int(event["tick"]) / day_ticks
		if day != entry["day"]:
			entry["day"] = day
			entry["today"] = 0
		var gain := mini(int(rule["xp"]), cap - int(entry["today"]))
		entry["today"] += gain
		entry["xp"] += gain
		entry["deeds"][event["type"]] = int(entry["deeds"].get(event["type"], 0)) + 1
		while entry["level"] < content.skills["levels"].size() and entry["xp"] >= int(content.skills["levels"][entry["level"]]):
			entry["level"] += 1
	cache["next"] = state.events.size()
	return people.get(who, {}).get(skill, {})


static func _rule(content: WorldContent, event: Dictionary) -> Dictionary:
	for rule: Dictionary in content.skills["deeds"]:
		if rule["type"] != event["type"] or (rule.has("target") and rule["target"] != event["target"]):
			continue
		var wanted: Dictionary = rule.get("data", {})
		if wanted.keys().all(func(key: String) -> bool: return event["data"].get(key) == wanted[key]):
			return rule
	return {}


static func level(state: WorldState, content: WorldContent, who: String, skill: String) -> int:
	return int(_entry(state, content, who, skill).get("level", 0))


static func xp(state: WorldState, content: WorldContent, who: String, skill: String) -> int:
	return int(_entry(state, content, who, skill).get("xp", 0))


## Fortschritt zur nächsten Stufe, 0..1 (Höchststufe = 1)
static func progress(state: WorldState, content: WorldContent, who: String, skill: String) -> float:
	var steps: Array = content.skills["levels"]
	var now := level(state, content, who, skill)
	if now >= steps.size():
		return 1.0
	var from := 0 if now == 0 else int(steps[now - 1])
	return float(xp(state, content, who, skill) - from) / (int(steps[now]) - from)


static func title(content: WorldContent, at_level: int) -> String:
	return content.skills["titles"][at_level]


## Wirkung aus skills.json in der jetzigen Stufe
static func effect(state: WorldState, content: WorldContent, who: String, skill: String, key: String) -> int:
	return int(content.skills["skills"][skill]["effect"][key][level(state, content, who, skill)])


## Ohne Würfel: Jede n-te Tat dieser Art bringt etwas extra. Vor dem Eintragen der Tat fragen.
static func extra(state: WorldState, content: WorldContent, who: String, skill: String, deed: String) -> int:
	var every := effect(state, content, who, skill, "extra_every")
	var done := int(_entry(state, content, who, skill).get("deeds", {}).get(deed, 0))
	return 1 if every > 0 and (done + 1) % every == 0 else 0


static func describe(state: WorldState, content: WorldContent, who: String, skill: String) -> String:
	var info: Dictionary = content.skills["skills"][skill]
	var now := level(state, content, who, skill)
	if now == 0:
		return info["start"]
	var values := {}
	for key: String in info["effect"]:
		values[key] = int(info["effect"][key][now])
	if values.get("extra_every", 1) == 0:
		return "Practise more to earn an extra loaf now and then."
	return str(info["text"]).format(values)


## Neues Gebiet betreten: jedes Feld des Tals zählt je Person einmal.
static func explore(state: WorldState, content: WorldContent, who: String, pos: Vector3) -> void:
	var flat := Vector2(pos.x, pos.z)
	if not pos.is_finite() or flat.length() < float(content.skills["trail_from"]):
		return
	var cell := Vector2i((flat / float(content.skills["trail_cell"])).floor())
	var key := "%s:trail:%d:%d" % [who, cell.x, cell.y]
	if not state.facts.has(key):
		state.facts[key] = state.tick
		state.add_event("explore", who, "", "", -1, {"cell": [cell.x, cell.y]})


## Was "npc" über das Können weiß: selbst gesehen, oder weil es das ganze Dorf weiß.
static func known_to(state: WorldState, content: WorldContent, npc: String, who: String) -> Array[String]:
	var known: Array[String] = []
	for skill in ORDER:
		var now := level(state, content, who, skill)
		var witness: bool = content.skills["skills"][skill]["witness"] == npc
		if now >= int(content.skills["known_level" if witness else "famous_level"]):
			known.append(skill)
	known.sort_custom(func(a: String, b: String) -> bool: return xp(state, content, who, a) > xp(state, content, who, b))
	return known.slice(0, 2)


# --- Ruf im Dorf: was die Bewohner im Schnitt von jemandem halten, -100..100 ---

static func standing(state: WorldState, content: WorldContent, who: String, without := "", village := WorldContent.HOME) -> int:
	var sum := 0
	var count := 0
	for npc: String in content.people_of(village):
		if npc != without:
			sum += (state.relation(npc, who, "trust") + state.relation(npc, who, "regard")) / 2
			count += 1
	return sum / maxi(count, 1)


static func standing_name(content: WorldContent, value: int) -> String:
	var name := ""
	for step: Dictionary in content.skills["standing"]:
		if value >= int(step["from"]):
			name = step["name"]
	return name


## Halten die Nachbarn von "npc" viel von dieser Person?
static func is_recommended(state: WorldState, content: WorldContent, npc: String, who: String) -> bool:
	return standing(state, content, who, npc, content.village_of(npc)) >= int(content.skills["trusted_from"])


## Können und Ruf als Sätze für den Prompt, nie als Zahlen
static func prompt_text(state: WorldState, content: WorldContent, npc: String, who: String) -> String:
	var lines := PackedStringArray()
	var praise := PackedStringArray()
	for skill in known_to(state, content, npc, who):
		praise.append(content.skills["skills"][skill]["praise"])
	if not praise.is_empty():
		lines.append("You know that this traveller %s. Mention it only if it fits." % " and ".join(praise))
	if is_recommended(state, content, npc, who):
		lines.append("Your neighbours speak well of this traveller.")
	elif standing(state, content, who, npc, content.village_of(npc)) < int(content.skills["distrusted_below"]):
		lines.append("Your neighbours are wary of this traveller.")
	return " ".join(lines)
