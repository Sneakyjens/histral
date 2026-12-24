class_name Road
extends RefCounted
## Der Weg zwischen Dorf und Stonefold. Tess geht einmal am Tag hinunter und wieder heim.
## Gerüchte und Waren kommen nur mit ihr über den Berg. Die Wege selbst läuft der ResidentDirector.
## Zustand: facts["road:trip"] = {phase: out|there|back, since, step, day}, solange sie unterwegs ist.

const TRIP := "road:trip"
const DAY := "road:day"
const LAST := "road:last"  # Nummer des letzten Ereignisses im Dorf
const OUT := "out"
const THERE := "there"
const BACK := "back"


static func trip(state: WorldState) -> Dictionary:
	return state.facts.get(TRIP, {})


static func day(state: WorldState, content: WorldContent) -> int:
	var day_ticks := int(content.rules["day_ticks"])
	return (state.tick + day_ticks * 9 / 24) / day_ticks  # der erste Tag beginnt um neun


static func may_leave(state: WorldState, content: WorldContent, hour: float) -> bool:
	var plan := content.road
	return trip(state).is_empty() and hour >= float(plan["leave_hour"]) and hour < float(plan["latest_hour"]) \
			and int(state.facts.get(DAY, -1)) < day(state, content) and not Economy.is_ill(state, plan["traveller"])


## Aufbruch in Stonefold: so viel Käse mitnehmen, wie Hazel entbehren kann
static func leave(state: WorldState, content: WorldContent) -> void:
	var who: String = content.road["traveller"]
	state.facts[DAY] = day(state, content)
	state.facts[TRIP] = {"phase": OUT, "since": state.tick, "step": 0}
	_move(state, content, content.road["home"], who, "cheese", int(content.road["cheese"]["max"]))


## Ankunft: am Marktplatz im Dorf oder wieder daheim
static func arrive(state: WorldState, content: WorldContent) -> void:
	var now := trip(state)
	if now.is_empty():
		return
	if now["phase"] == OUT:
		now["phase"] = THERE
		now["since"] = state.tick
	elif now["phase"] == BACK:
		var who: String = content.road["traveller"]
		_move(state, content, who, content.road["home"], "grain", 99)
		_move(state, content, who, content.road["home"], "cheese", 99)
		state.facts.erase(TRIP)
		var tale := "Tess is back in Stonefold."
		if state.facts.has(LAST):
			var last: Dictionary = state.events[int(state.facts[LAST])]["data"]
			tale = "Tess came home to Stonefold " + ("with grain for Hazel." if int(last["grain"]) > 0 else "without grain.")
		state.add_event("road", who, "", "", -1, {"text": tale})


## Ein Takt, nach den Gerüchten: ist die Zeit im Dorf um, wird gehandelt und aufgebrochen
static func tick(state: WorldState, content: WorldContent) -> void:
	var now := trip(state)
	if now.is_empty() or now["phase"] != THERE or state.tick - int(now["since"]) < int(content.road["stay_ticks"]):
		return
	_market(state, content)
	now["phase"] = BACK
	now["since"] = state.tick


## Mit wem diese Person gerade reden kann
static func neighbours(state: WorldState, content: WorldContent, npc: String) -> Array:
	var near: Array = content.npcs[npc].get("talks_to", [])
	var who := str(content.road.get("traveller", ""))
	if not content.npcs.has(who):
		return near
	var now := trip(state)
	var phase := str(now.get("phase", ""))
	var visits: Array = content.npcs[who].get("visits", [])
	if npc == who:
		return near if phase.is_empty() else (visits if phase == THERE else [])
	if phase == THERE and npc in visits:
		return near + [who]
	return near if phase.is_empty() else near.filter(func(other: String) -> bool: return other != who)


## Schlechtes, das "npc" über "other" glaubt; leer, wenn nichts dagegen spricht
static func grudge(state: WorldState, content: WorldContent, npc: String, other: String) -> String:
	var known: Dictionary = state.knowledge.get(npc, {})
	for id: String in known:
		var info: Dictionary = state.claims[id]
		if info["subject"] == other and not info["negated"] and not known[id].get("superseded", false) \
				and int(known[id]["belief"]) >= WorldRules.BELIEVED and int(content.predicates[info["predicate"]]["severity"]) > 0:
			return id
	return ""


static func _market(state: WorldState, content: WorldContent) -> void:
	var who: String = content.road["traveller"]
	var buyer: String = content.road["cheese"]["buyer"]
	var seller: String = content.road["grain"]["seller"]
	var data := {"cheese": 0, "grain": 0}
	var parts := PackedStringArray()
	var claim := ""
	var barrier := _barrier(state, content, who, buyer)
	if barrier.is_empty():
		var price := TradeRules.sell_price(content, "cheese")
		for i in int(content.road["cheese"]["max"]):
			if Economy.room_for(state, content, buyer, "cheese") < 1 or Economy.purse(state, content, buyer) < price or not Economy.take(state, content, who, "cheese", 1):
				break
			Economy.put(state, content, buyer, "cheese", 1)
			Economy.earn(state, content, who, Economy.pay(state, content, buyer, price))
			data["cheese"] += 1
		if data["cheese"] > 0:
			parts.append("sold %d cheese to %s" % [data["cheese"], content.npc_name(buyer)])
	else:
		parts.append(barrier["text"])
		claim = barrier["claim"]
	barrier = _barrier(state, content, who, seller)
	if barrier.is_empty():
		var price := TradeRules.shop_price(state, content, seller, "grain")
		for i in int(content.road["grain"]["max"]):
			# Der letzte Sack bleibt für das Dorf
			if Economy.room_for(state, content, who, "grain") < 1 or Economy.purse(state, content, who) < price or Economy.stock(state, content, seller, "grain") < 2:
				break
			Economy.take(state, content, seller, "grain", 1)
			Economy.put(state, content, who, "grain", 1)
			Economy.earn(state, content, seller, Economy.pay(state, content, who, price))
			data["grain"] += 1
		parts.append("bought %d grain from %s" % [data["grain"], content.npc_name(seller)] if data["grain"] > 0 else "found no grain to buy at the mill")
	else:
		parts.append(barrier["text"])
		data["refused"] = seller
		claim = barrier["claim"]
	data["text"] = "Tess %s." % " and ".join(parts)
	var cause := -1
	if not claim.is_empty():
		var holder: String = who if state.knowledge.get(who, {}).has(claim) else (buyer if state.knowledge.get(buyer, {}).has(claim) else seller)
		cause = int(state.knowledge[holder][claim]["event"])
	state.facts[LAST] = state.add_event("road", who, seller, "", cause, data)


## Warum zwei nicht miteinander handeln; {} = es spricht nichts dagegen
static func _barrier(state: WorldState, content: WorldContent, who: String, other: String) -> Dictionary:
	var name_ := content.npc_name(other)
	var id := grudge(state, content, who, other)
	if not id.is_empty():
		return {"claim": id, "text": "would not deal with %s after hearing that %s" % [name_, content.claim_text(state.claims[id])]}
	id = grudge(state, content, other, who)
	if not id.is_empty():
		return {"claim": id, "text": "was turned away by %s, who has heard that %s" % [name_, content.claim_text(state.claims[id])]}
	if Economy.is_ill(state, other):
		return {"claim": "", "text": "found %s ill in bed" % name_}
	return {}


static func _move(state: WorldState, content: WorldContent, from: String, to: String, item: String, most: int) -> int:
	var amount := mini(most, mini(Economy.stock(state, content, from, item), Economy.room_for(state, content, to, item)))
	if amount > 0:
		Economy.take(state, content, from, item, amount)
		Economy.put(state, content, to, item, amount)
	return amount


# --- Text ---

## Sätze für den Prompt. Die beiden aus Stonefold wissen es immer, andere auf Nachfrage.
static func prompt_text(state: WorldState, content: WorldContent, npc: String, said: String) -> String:
	var local: bool = content.village_of(npc) == "stonefold"
	var asked := RegEx.create_from_string("(?i)\\b(%s)\\b" % content.road["topic"]).search(said) != null
	if not local and not asked:
		return ""
	var parts := PackedStringArray()
	if not local:
		parts.append(content.road["about"])
	var phase := str(trip(state).get("phase", ""))
	if npc == content.road["traveller"]:
		parts.append({"": "You are at home in Stonefold.", OUT: "You are walking down to the village with cheese.", THERE: "You are standing in the village square right now.", BACK: "You are on your way home to Stonefold."}[phase])
	elif not phase.is_empty():
		parts.append("Tess is in the village today." if phase == THERE else "Tess is out on the road at the moment.")
	if state.facts.has(LAST):
		parts.append("Last trip: " + _for(npc, content, str(state.events[int(state.facts[LAST])]["data"]["text"])))
	if npc == content.road["home"] and Economy.stock(state, content, npc, "grain") == 0:
		parts.append("Your grain is gone, so you cannot feed the ewes well or make new cheese. You are worried about it.")
	return " ".join(parts)


## Der Satz über Tess, von Tess selbst erzählt
static func _for(npc: String, content: WorldContent, line: String) -> String:
	return line.replace("Tess ", "You ").replace("was turned", "were turned") if npc == content.road["traveller"] else line


## Kerbtafel in der Käserei
static func board(state: WorldState, content: WorldContent) -> String:
	var home: String = content.road["home"]
	var lines := PackedStringArray(["Grain %d, cheese %d." % [Economy.stock(state, content, home, "grain"), Economy.stock(state, content, home, "cheese")]])
	lines.append(str(state.events[int(state.facts[LAST])]["data"]["text"]) if state.facts.has(LAST) else "No trip marked yet.")
	return " ".join(lines)


## Was die Chronik über den Weg sagt
static func journal_line(state: WorldState) -> String:
	match str(trip(state).get("phase", "")):
		OUT:
			return "Tess is on her way down from Stonefold."
		THERE:
			return "Tess is in the village. What she hears here, she takes home."
		BACK:
			return "Tess is walking home to Stonefold with the news."
	return "Tess is at home in Stonefold, up the south-west road."
