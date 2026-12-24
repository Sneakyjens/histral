class_name Projects
extends RefCounted
## Gemeinsame Vorhaben: Alle tragen Stück für Stück Material bei, das Bauwerk bleibt und wirkt weiter.
## Der Kornspeicher sammelt Überschuss der Mühle und hilft dem Gasthaus in der Not.
## Das Wachfeuer hält Wölfe vom Hof fern, solange jemand Holz nachlegt.
## Daten: data/world/projects.json. Zustand: WorldState.projects[id] = {have, by, done, store}


static func ids(content: WorldContent) -> Array:
	return content.projects.get("order", [])


static func info(content: WorldContent, id: String) -> Dictionary:
	return content.projects["projects"][id]


static func entry(state: WorldState, id: String) -> Dictionary:
	return state.projects.get(id, {"have": {}, "by": {}, "done": -1, "store": 0})


static func is_done(state: WorldState, id: String) -> bool:
	return int(entry(state, id)["done"]) >= 0


static func is_lit(state: WorldState) -> bool:
	return is_done(state, "watchfire") and int(entry(state, "watchfire")["store"]) > 0


static func place(content: WorldContent, id: String) -> Vector2:
	var at: Array = info(content, id)["place"]
	return Vector2(at[0], at[1])


static func in_reach(content: WorldContent, id: String, pos: Vector3) -> bool:
	return pos.is_finite() and absf(pos.y) < 3.0 and Vector2(pos.x, pos.z).distance_to(place(content, id)) <= float(content.projects["reach"])


## Was noch fehlt: Ware -> Anzahl
static func missing(state: WorldState, content: WorldContent, id: String) -> Dictionary:
	var open := {}
	var now := entry(state, id)
	if is_done(state, id):
		var store: Dictionary = info(content, id)["store"]
		if int(now["store"]) < int(store["max"]):
			open[store["item"]] = int(store["max"]) - int(now["store"])
		return open
	var needs: Dictionary = info(content, id)["needs"]
	for item: String in needs:
		var left := int(needs[item]) - int(now["have"].get(item, 0))
		if left > 0:
			open[item] = left
	return open


## Was diese Person als Nächstes beitragen kann; leer = nichts Passendes dabei
static func next_item(state: WorldState, content: WorldContent, id: String, who: String) -> String:
	for item: String in missing(state, content, id):
		if TradeRules.count(state, content, who, item) > 0:
			return item
	return ""


## Ein Stück beitragen. Erst prüfen, dann ändern.
static func give(state: WorldState, content: WorldContent, who: String, id: String, pos: Vector3) -> bool:
	if not id in ids(content) or not in_reach(content, id, pos):
		return false
	var item := next_item(state, content, id, who)
	if item.is_empty():
		return false
	var bag: Dictionary = TradeRules.wallet(state, content, who)["items"]
	bag[item] = int(bag[item]) - 1
	if bag[item] == 0:
		bag.erase(item)
	if not state.projects.has(id):
		state.projects[id] = entry(state, id)
	var now: Dictionary = state.projects[id]
	var was_done := is_done(state, id)
	if was_done:
		now["store"] = int(now["store"]) + 1
	else:
		now["have"][item] = int(now["have"].get(item, 0)) + 1
	var gifts := int(now["by"].get(who, 0)) + 1
	now["by"][who] = gifts
	if gifts <= int(content.projects["regard_gifts"]) and gifts % int(content.projects["regard_every"]) == 0:
		_please(state, info(content, id)["keeper"], who, 1)
	state.add_event("build", who, id, "", -1, {"item": item, "quantity": 1})
	if not was_done and missing(state, content, id).is_empty():
		_finish(state, content, id)
	return true


static func _finish(state: WorldState, content: WorldContent, id: String) -> void:
	var now: Dictionary = state.projects[id]
	now["done"] = state.tick
	now["store"] = int(info(content, id)["store"]["first"])
	for who: String in now["by"]:
		if int(now["by"][who]) >= int(content.projects["thanks_from"]):
			for npc: String in content.people_of(WorldContent.HOME):
				_please(state, npc, who, int(content.projects["thanks"]))
	_news(state, id, str(info(content, id)["done_text"]).format({"who": helpers_text(state, id)}))


static func _please(state: WorldState, npc: String, who: String, amount: int) -> void:
	state.set_relation(npc, who, "regard", state.relation(npc, who, "regard") + amount)


static func _news(state: WorldState, id: String, text: String) -> void:
	state.add_event("project", "", id, "", -1, {"text": text})


## Namen, die das Dorf kennt, größte Beiträge zuerst. Andere bleiben Reisende.
static func helpers_text(state: WorldState, id: String) -> String:
	var by: Dictionary = entry(state, id)["by"]
	var people: Array = by.keys()
	people.sort_custom(func(a: String, b: String) -> bool: return a < b if by[a] == by[b] else by[a] > by[b])
	var names := PackedStringArray()
	var strangers := 0
	for who: String in people:
		var known := ""
		for npc: String in state.player_names:
			if known.is_empty():
				known = state.player_name(npc, who)
		if known.is_empty() or names.size() >= 4:
			strangers += 1
		else:
			names.append(known)
	if strangers > 0:
		names.append(("a traveller" if strangers == 1 else "%d travellers" % strangers) if names.is_empty() else ("another traveller" if strangers == 1 else "%d others" % strangers))
	var line := names[0] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " and " + names[-1] if names.size() > 1 else "The village"
	return line.left(1).to_upper() + line.substr(1)


## Ein Takt, direkt nach der Wirtschaft
static func tick(state: WorldState, content: WorldContent) -> void:
	if is_done(state, "granary"):
		_tick_granary(state, content)
	if is_lit(state):
		var fire: Dictionary = state.projects["watchfire"]
		if state.tick % int(info(content, "watchfire")["store"]["burn_every"]) == 0:
			fire["store"] = int(fire["store"]) - 1
			if fire["store"] == 0:
				_news(state, "watchfire", "The watch fire has burned out. It needs firewood.")


static func _tick_granary(state: WorldState, content: WorldContent) -> void:
	var barn: Dictionary = state.projects["granary"]
	var rule: Dictionary = info(content, "granary")["store"]
	# Ist Brams Lager voll, ginge die nächste Ernte sonst verloren
	if state.tick % int(rule["gather_every"]) == 0 and not Economy.is_ill(state, "bram") and int(barn["store"]) < int(rule["max"]) and Economy.room_for(state, content, "bram", "grain") == 0:
		barn["store"] = int(barn["store"]) + 1
	if state.tick % int(rule["help_every"]) == 0 and int(barn["store"]) > 0 and Economy.stock(state, content, "elda", "grain") == 0 and Economy.stock(state, content, "elda", "bread") < int(rule["bread_below"]):
		barn["store"] = int(barn["store"]) - 1
		Economy.put(state, content, "elda", "grain", 1)
		_news(state, "granary", "Elda was out of grain. The granary spared her a sack.")


## Wie viele Wölfe sich an den Hof trauen
static func scare(state: WorldState, threat: int) -> int:
	return threat / 2 if is_lit(state) else threat


# --- Text ---

static func _goods(content: WorldContent, items: Dictionary) -> String:
	var parts := PackedStringArray()
	for item: String in items:
		parts.append("%d %s" % [items[item], _short(item)])
	return " and ".join(parts)


static func _short(item: String) -> String:
	return "firewood" if item == "wood" else item


## Schild an der Baustelle
static func label(state: WorldState, content: WorldContent, id: String, who: String) -> String:
	var title := str(info(content, id)["name"])
	var open := missing(state, content, id)
	var line := "Full" if open.is_empty() else "Needs " + _goods(content, open)
	if is_done(state, id):
		var stored := int(entry(state, id)["store"])
		line = "%d of %d sacks" % [stored, info(content, id)["store"]["max"]]
		if id == "watchfire":
			line = "Burned out" if stored == 0 else "Firewood for %d of %d watches" % [stored, info(content, id)["store"]["max"]]
	return "%s\n%s" % [title, line]


static func action(state: WorldState, content: WorldContent, id: String, who: String) -> String:
	var item := next_item(state, content, id, who)
	return "" if item.is_empty() else "Add %s" % _short(item)


## Abschnitt in der Chronik
static func journal_lines(state: WorldState, content: WorldContent, who: String) -> Array[String]:
	var lines: Array[String] = []
	for id: String in ids(content):
		var spec := info(content, id)
		var line := "%s %s. " % [spec["name"], spec["where"]]
		if not is_done(state, id):
			line += "Needs %s. %s" % [_goods(content, missing(state, content, id)), spec["purpose"]]
		elif id == "watchfire":
			line += "It is burning." if is_lit(state) else "Burned out. Bring firewood."
		else:
			line += "%d sacks in store." % int(entry(state, id)["store"])
		var mine := int(entry(state, id)["by"].get(who, 0))
		if mine > 0:
			line += " You gave %d." % mine
		lines.append(line)
	return lines


## Fragt ein Helfer nach dem Bauwerk, gehört sein Anteil in die Antwort; sonst leer
static func thanks_text(state: WorldState, content: WorldContent, who: String, said: String) -> String:
	for id: String in ids(content):
		var spec := info(content, id)
		if said.to_lower().contains(str(spec["name"]).to_lower()) and int(entry(state, id)["by"].get(who, 0)) >= int(content.projects["thanks_from"]):
			return "The person asking helped build the %s. Your answer must thank them for that help." % str(spec["name"]).to_lower()
	return ""


## Sätze für den Prompt. Wer sich kümmert, weiß es immer, andere auf Nachfrage.
static func prompt_text(state: WorldState, content: WorldContent, npc: String, who: String, said: String) -> String:
	var parts := PackedStringArray()
	for id: String in ids(content):
		var spec := info(content, id)
		var asked := RegEx.create_from_string("(?i)\\b(%s)\\b" % spec["topic"]).search(said) != null
		var helped := int(entry(state, id)["by"].get(who, 0)) >= int(content.projects["thanks_from"])
		if npc == spec["keeper"] or asked:
			if is_done(state, id):
				parts.append(spec["finished"])
				if id == "watchfire" and not is_lit(state):
					parts.append("Right now it is out and needs firewood.")
			else:
				var goods := PackedStringArray()
				for item: String in missing(state, content, id):
					goods.append(_short(item))
				parts.append(str(spec["unfinished"]).format({"missing": " and ".join(goods)}))
		if helped:
			parts.append("The traveller you are talking to helped build the %s. You saw them carry firewood. Be grateful to them for it." % str(spec["name"]).to_lower())
	return " ".join(parts)
