class_name Economy
extends RefCounted
## Endliche Wirtschaft: Jeder Laden hat Vorrat (stocks) und Kasse (purses), nur ganze Zahlen.
## Der Vorrat wird je Takt nachproduziert ("every" Takte, optional aus anderen Waren "needs"),
## solange der NPC nicht krank ist. Belohnungen und Ankäufe zahlt die Kasse, nie "die Luft".


static func _shop(content: WorldContent, npc: String) -> Dictionary:
	return content.items["shops"].get(npc, {})


static func stock(state: WorldState, content: WorldContent, npc: String, item: String) -> int:
	_ensure(state, content, npc)
	return int(state.stocks.get(npc, {}).get(item, 0))


static func stock_max(content: WorldContent, npc: String, item: String) -> int:
	return int(_shop(content, npc).get("stock", {}).get(item, {}).get("max", 0))


static func purse(state: WorldState, content: WorldContent, npc: String) -> int:
	_ensure(state, content, npc)
	return int(state.purses.get(npc, 0))


## Ware aus dem Vorrat nehmen; false, wenn nicht genug da ist
static func take(state: WorldState, content: WorldContent, npc: String, item: String, quantity: int) -> bool:
	if stock(state, content, npc, item) < quantity:
		return false
	state.stocks[npc][item] = int(state.stocks[npc][item]) - quantity
	return true


## Ware in den Vorrat legen (bis zum Höchstwert); gibt zurück, wie viel hineinpasst
static func room_for(state: WorldState, content: WorldContent, npc: String, item: String) -> int:
	return maxi(0, stock_max(content, npc, item) - stock(state, content, npc, item))


static func put(state: WorldState, content: WorldContent, npc: String, item: String, quantity: int) -> void:
	var room := room_for(state, content, npc, item)
	state.stocks[npc][item] = stock(state, content, npc, item) + mini(room, quantity)


static func earn(state: WorldState, content: WorldContent, npc: String, amount: int) -> void:
	_ensure(state, content, npc)
	state.purses[npc] = mini(int(state.purses[npc]) + amount, int(_shop(content, npc).get("purse", {}).get("max", 999)) * 2)


## Zahlt aus der Kasse des NPCs (höchstens, was drin ist); gibt den gezahlten Betrag zurück
static func pay(state: WorldState, content: WorldContent, npc: String, amount: int) -> int:
	var paid := mini(maxi(amount, 0), purse(state, content, npc))
	if paid > 0:
		state.purses[npc] = int(state.purses[npc]) - paid
	return paid


static func is_ill(state: WorldState, npc: String) -> bool:
	return bool(state.facts.get("%s:is_ill" % npc, false))


## Wann zuletzt etwas hergestellt wurde, für die Auskunft im Gespräch (Daybook)
static func note_made(state: WorldState, npc: String, item: String) -> void:
	state.facts.get_or_add("made", {}).get_or_add(npc, {})[item] = state.tick


## Ein Takt: Nachproduktion und Kasse füllen
static func tick(state: WorldState, content: WorldContent) -> void:
	var ids: Array = content.items["shops"].keys()
	ids.sort()
	for npc: String in ids:
		_ensure(state, content, npc)
		if is_ill(state, npc):
			continue
		var shop := _shop(content, npc)
		var every := int(shop.get("purse", {}).get("every", 0))
		if every > 0 and state.tick % every == 0 and int(state.purses[npc]) < int(shop["purse"]["max"]):
			state.purses[npc] = int(state.purses[npc]) + 1
		for item: String in shop.get("stock", {}):
			var rule: Dictionary = shop["stock"][item]
			var used := int(rule.get("used_every", 0))  # wird gegessen oder nutzt sich ab, sonst wäre der Markt bald satt
			if used > 0 and state.tick % used == 0:
				state.stocks[npc][item] = maxi(0, int(state.stocks[npc].get(item, 0)) - 1)
			var step := int(rule.get("every", 0))
			if step <= 0 or state.tick % step != 0 or int(state.stocks[npc].get(item, 0)) >= int(rule["max"]):
				continue
			if _consume(state, npc, rule.get("needs", {})):
				state.stocks[npc][item] = int(state.stocks[npc].get(item, 0)) + 1
				note_made(state, npc, item)


static func _consume(state: WorldState, npc: String, needs: Dictionary) -> bool:
	for input: String in needs:
		if int(state.stocks[npc].get(input, 0)) < int(needs[input]):
			return false
	for input: String in needs:
		state.stocks[npc][input] = int(state.stocks[npc][input]) - int(needs[input])
	return true


static func _ensure(state: WorldState, content: WorldContent, npc: String) -> void:
	if state.stocks.has(npc):
		# Ältere Spielstände haben noch keine Kräuter im Gasthaus.
		if npc == "mira" and not state.stocks[npc].has("herbs"):
			state.stocks[npc]["herbs"] = int(_shop(content, npc)["stock"]["herbs"]["start"])
		return
	var shop := _shop(content, npc)
	var items := {}
	for item: String in shop.get("stock", {}):
		items[item] = int(shop["stock"][item].get("start", 0))
	state.stocks[npc] = items
	state.purses[npc] = int(shop.get("purse", {}).get("start", 0))
