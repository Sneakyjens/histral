class_name TradeRules
extends RefCounted
## Gegenstände, Münzen und Handel. Nur ganze Zahlen, ohne Zufall, alles in einem Zug
## (erst prüfen, dann ändern), damit nichts verloren geht oder doppelt entsteht.
## Das Sprachmodell handelt nie selbst: Der Handel kommt aus TradeParser oder aus Befehlen.

const COINS := "coins"
const MAX_HAGGLE := 20  # höchster Rabatt durch Feilschen (Prozent)
const HERB_TICKS := 6  # so viele Takte spart ein Kräuterbündel bei Krankheit


static func wallet(state: WorldState, content: WorldContent, player_id: String) -> Dictionary:
	if not state.inventory.has(player_id):
		state.inventory[player_id] = {COINS: int(content.items["start_coins"]), "items": {}}
	return state.inventory[player_id]


static func count(state: WorldState, content: WorldContent, player_id: String, item: String) -> int:
	return int(wallet(state, content, player_id)["items"].get(item, 0))


static func coins(state: WorldState, content: WorldContent, player_id: String) -> int:
	return int(wallet(state, content, player_id)[COINS])


static func buy_price(content: WorldContent, item: String) -> int:
	return int(content.items["items"][item]["price"])


## Wer im Dorf als Betrüger/Dieb/Lügner gilt, verkauft billiger: 10 % je NPC, der das glaubt (höchstens 30 %).
static func reputation_discount(state: WorldState, content: WorldContent, npc: String) -> int:
	var doubters := 0
	for other: String in state.knowledge:
		if other == npc or not content.npcs.has(other):
			continue
		for claim: String in state.knowledge[other]:
			var info: Dictionary = state.claims.get(claim, {})
			if info.get("subject", "") == npc and not info.get("negated", false) and int(content.predicates.get(info.get("predicate", ""), {}).get("severity", 0)) > 0 and int(state.knowledge[other][claim]["belief"]) >= WorldRules.BELIEVED:
				doubters += 1
				break
	return mini(doubters * 10, 30)


static func shop_price(state: WorldState, content: WorldContent, npc: String, item: String) -> int:
	return maxi(1, buy_price(content, item) * (100 - reputation_discount(state, content, npc)) / 100)


static func purchase_cost(state: WorldState, content: WorldContent, npc: String, item: String, quantity: int, discount_percent := 0) -> int:
	return maxi(1, shop_price(state, content, npc, item) * (100 - clampi(discount_percent, 0, MAX_HAGGLE)) / 100) * quantity


## Was ein Laden zahlt: der halbe Preis. Brot von geübten Bäckern ist mehr wert.
static func sell_price(content: WorldContent, item: String, state: WorldState = null, player_id := "") -> int:
	var price := maxi(1, buy_price(content, item) * int(content.items["sell_factor_percent"]) / 100)
	if item == "bread" and state != null and not player_id.is_empty():
		price += Skills.effect(state, content, player_id, "baking", "bread_coins")
	return price


## Spieler isst/benutzt einen Gegenstand mit "heal". Gibt {"ok", "reason", "heal"} zurück.
static func use(state: WorldState, content: WorldContent, player_id: String, item: String) -> Dictionary:
	var info: Dictionary = content.items["items"].get(item, {})
	if info.is_empty() or int(info.get("heal", 0)) <= 0:
		return {"ok": false, "reason": "not_usable"}
	var mine := wallet(state, content, player_id)
	if int(mine["items"].get(item, 0)) < 1:
		return {"ok": false, "reason": "no_items"}
	mine["items"][item] = int(mine["items"][item]) - 1
	if int(mine["items"][item]) == 0:
		mine["items"].erase(item)
	state.add_event("use", player_id, "", "", -1, {"item": item, "heal": int(info["heal"])})
	return {"ok": true, "reason": "", "heal": int(info["heal"])}

static func can_offer(state: WorldState, content: WorldContent, player_id: String, npc: String, item: String, quantity: int) -> bool:
	return _check_shop(state, content, player_id, npc, item, quantity, "sells").is_empty() and Economy.stock(state, content, npc, item) >= quantity


static func can_sell(state: WorldState, content: WorldContent, player_id: String, npc: String, item: String, quantity: int) -> bool:
	return _check_shop(state, content, player_id, npc, item, quantity, "buys").is_empty() and count(state, content, player_id, item) >= quantity \
			and Economy.room_for(state, content, npc, item) >= quantity and Economy.purse(state, content, npc) >= sell_price(content, item, state, player_id) * quantity


## Spieler kauft von einem NPC. Gibt {"ok", "reason", "cost"} zurück.
static func buy(state: WorldState, content: WorldContent, player_id: String, npc: String, item: String, quantity: int, discount_percent := 0) -> Dictionary:
	var problem := _check_shop(state, content, player_id, npc, item, quantity, "sells")
	if not problem.is_empty():
		return {"ok": false, "reason": problem}
	if Economy.stock(state, content, npc, item) < quantity:
		return {"ok": false, "reason": "sold_out"}
	var cost := purchase_cost(state, content, npc, item, quantity, discount_percent)
	var mine := wallet(state, content, player_id)
	if int(mine[COINS]) < cost:
		return {"ok": false, "reason": "no_coins"}
	mine[COINS] = int(mine[COINS]) - cost
	Economy.take(state, content, npc, item, quantity)
	Economy.earn(state, content, npc, cost)
	mine["items"][item] = int(mine["items"].get(item, 0)) + quantity
	var stock_after := Economy.stock(state, content, npc, item)
	state.add_event("trade", player_id, npc, "", -1, {"deal": "buy", "item": item, "quantity": quantity, "coins": cost, "remaining": stock_after})
	return {"ok": true, "reason": "", "cost": cost}


## Spieler verkauft an einen NPC.
static func sell(state: WorldState, content: WorldContent, player_id: String, npc: String, item: String, quantity: int) -> Dictionary:
	var problem := _check_shop(state, content, player_id, npc, item, quantity, "buys")
	if not problem.is_empty():
		return {"ok": false, "reason": problem}
	var mine := wallet(state, content, player_id)
	if int(mine["items"].get(item, 0)) < quantity:
		return {"ok": false, "reason": "no_items"}
	var gain := sell_price(content, item, state, player_id) * quantity
	if Economy.room_for(state, content, npc, item) < quantity:
		return {"ok": false, "reason": "npc_full"}
	if Economy.purse(state, content, npc) < gain:
		return {"ok": false, "reason": "npc_poor"}
	Economy.pay(state, content, npc, gain)
	Economy.put(state, content, npc, item, quantity)
	mine["items"][item] = int(mine["items"][item]) - quantity
	if int(mine["items"][item]) == 0:
		mine["items"].erase(item)
	mine[COINS] = int(mine[COINS]) + gain
	state.add_event("trade", player_id, npc, "", -1, {"deal": "sell", "item": item, "quantity": quantity, "coins": gain})
	return {"ok": true, "reason": "", "cost": gain}


## Spieler schenkt/gibt einem anderen Spieler Gegenstände oder Münzen (item = "coins").
static func give(state: WorldState, content: WorldContent, from_id: String, to_id: String, item: String, quantity: int) -> Dictionary:
	if from_id == to_id or quantity < 1 or quantity > 1000000:
		return {"ok": false, "reason": "invalid"}
	if item != COINS and not content.items["items"].has(item):
		return {"ok": false, "reason": "unknown_item"}
	var source := wallet(state, content, from_id)
	var target := wallet(state, content, to_id)
	if item == COINS:
		if int(source[COINS]) < quantity:
			return {"ok": false, "reason": "no_coins"}
		source[COINS] = int(source[COINS]) - quantity
		target[COINS] = int(target[COINS]) + quantity
	else:
		if int(source["items"].get(item, 0)) < quantity:
			return {"ok": false, "reason": "no_items"}
		source["items"][item] = int(source["items"][item]) - quantity
		if int(source["items"][item]) == 0:
			source["items"].erase(item)
		target["items"][item] = int(target["items"].get(item, 0)) + quantity
	state.add_event("gift", from_id, to_id, "", -1, {"item": item, "quantity": quantity})
	return {"ok": true, "reason": ""}


## Hat der Spieler alles aus dem Angebot {"coins", "items"}?
static func owns(state: WorldState, content: WorldContent, player_id: String, offer: Dictionary) -> bool:
	var mine := wallet(state, content, player_id)
	if int(offer[COINS]) < 0 or int(offer[COINS]) > int(mine[COINS]):
		return false
	for item: String in offer["items"]:
		if not content.items["items"].has(item) or int(offer["items"][item]) < 1 or int(offer["items"][item]) > int(mine["items"].get(item, 0)):
			return false
	return true


## Tausch zweier Spieler: alles oder nichts.
static func swap(state: WorldState, content: WorldContent, a: String, b: String, from_a: Dictionary, from_b: Dictionary) -> Dictionary:
	if a == b or not owns(state, content, a, from_a) or not owns(state, content, b, from_b):
		return {"ok": false, "reason": "missing"}
	for move: Array in [[a, b, from_a], [b, a, from_b]]:
		var source := wallet(state, content, move[0])
		var target := wallet(state, content, move[1])
		source[COINS] = int(source[COINS]) - int(move[2][COINS])
		target[COINS] = int(target[COINS]) + int(move[2][COINS])
		for item: String in move[2]["items"]:
			var quantity := int(move[2]["items"][item])
			source["items"][item] = int(source["items"][item]) - quantity
			if int(source["items"][item]) == 0:
				source["items"].erase(item)
			target["items"][item] = int(target["items"].get(item, 0)) + quantity
	state.add_event("barter", a, b, "", -1, {"gave": from_a.duplicate(true), "got": from_b.duplicate(true)})
	return {"ok": true, "reason": ""}


## Münzen für Belohnungen
static func add_coins(state: WorldState, content: WorldContent, player_id: String, amount: int) -> void:
	var mine := wallet(state, content, player_id)
	mine[COINS] = maxi(0, int(mine[COINS]) + amount)


static func _check_shop(state: WorldState, content: WorldContent, player_id: String, npc: String, item: String, quantity: int, side: String) -> String:
	if quantity < 1 or quantity > int(content.items["max_quantity"]):
		return "bad_quantity"
	if not content.items["items"].has(item) or not content.items["shops"].has(npc):
		return "unknown_item"
	if NpcView.mood(state, content, npc, player_id) == "hostile":
		return "hostile"
	if Economy.is_ill(state, npc):
		return "ill"
	if not item in content.items["shops"][npc][side]:
		return "not_traded"
	return ""


## Beschreibung des Ladens für den Prompt ("You sell ... You buy ...").
static func shop_text(content: WorldContent, npc: String, state: WorldState = null, player_id := "") -> String:
	var shop: Dictionary = content.items["shops"].get(npc, {})
	if shop.is_empty():
		return ""
	var sells := PackedStringArray()
	var sold_out := PackedStringArray()
	for item: String in shop["sells"]:
		if state != null and Economy.stock(state, content, npc, item) < 1:
			sold_out.append(content.items["items"][item]["name"])
			continue
		sells.append("%s for %d coins (%s left)" % [content.items["items"][item]["name"], buy_price(content, item) if state == null else shop_price(state, content, npc, item), "plenty" if state == null else str(Economy.stock(state, content, npc, item))])
	var buys := PackedStringArray()
	for item: String in shop["buys"]:
		buys.append("%s for %d coins" % [content.items["items"][item]["name"], sell_price(content, item, state, player_id)])
	var stock_note := "" if sold_out.is_empty() else " You are sold out of: %s." % ", ".join(sold_out)
	if state != null and Economy.is_ill(state, npc):
		stock_note += " You are ill and not trading right now."
	var note: String = "" if state == null or reputation_discount(state, content, npc) == 0 else " Business is slow because villagers whisper that you are dishonest, so your prices are lower than usual."
	return "You trade goods. You sell: %s. You buy: %s. Prices and stock are fixed and the village rules handle every sale, so never invent other prices or goods." % [", ".join(sells), ", ".join(buys)] + note + stock_note


## Wie jemand ohne Geld jetzt gerade zu Münzen kommt: [Satz für den Bewohner, kurz für die Anzeige]
static func earn_tip(state: WorldState, content: WorldContent, npc: String) -> Array:
	var fuel := sell_price(content, "wood")
	if not Economy.is_ill(state, "elda") and Economy.room_for(state, content, "elda", "wood") > 0 and Economy.purse(state, content, "elda") >= fuel:
		return ["Tell the player to gather fallen branches in the forest and sell them to %s as firewood." % ("me, meaning you, Elda," if npc == "elda" else "Elda"), "Elda buys firewood"]
	return ["Tell the player that every wolf killed outside the village earns a few coins, but that it is dangerous to go alone.", "Wolves outside the village bring coins"]


## Wer nimmt eine Ware noch, die hier nicht mehr passt? "" = im Moment niemand
static func other_buyer(state: WorldState, content: WorldContent, npc: String, item: String) -> String:
	for other: String in content.items["shops"]:
		if other != npc and item in content.items["shops"][other]["buys"] and not Economy.is_ill(state, other) \
				and Economy.room_for(state, content, other, item) > 0 and Economy.purse(state, content, other) >= sell_price(content, item):
			return other
	return ""


## Rabatt durch Feilschen: nur wer dem NPC wohlgesinnt ist (regard >= warm_regard) bekommt 10 %, ab 60 sogar 20 %.
static func haggle_discount(state: WorldState, content: WorldContent, npc: String, player_id: String) -> int:
	var regard := state.relation(npc, player_id, "regard")
	if regard >= 60:
		return 20
	if regard >= int(content.rules.get("warm_regard", 30)):
		return 10
	if NpcView.mood(state, content, npc, player_id) != "hostile" and Skills.is_recommended(state, content, npc, player_id):
		return 10  # guter Ruf bei den Nachbarn
	return 0


## Spieler schenkt einem NPC etwas. Das hebt dessen Wertschätzung (Versöhnung): Warenwert x 2, höchstens +30 je Geschenk.
static func gift(state: WorldState, content: WorldContent, player_id: String, npc: String, item: String, quantity: int) -> Dictionary:
	if quantity < 1 or quantity > int(content.items["max_quantity"]) or not content.items["items"].has(item) or not content.npcs.has(npc):
		return {"ok": false, "reason": "invalid"}
	var mine := wallet(state, content, player_id)
	if int(mine["items"].get(item, 0)) < quantity:
		return {"ok": false, "reason": "no_items"}
	var trip: Dictionary = state.facts.get("bakery:trip",{})
	var handover: bool = npc=="elda" and item=="grain" and trip.get("phase")=="out"
	var treated := item=="herbs" and Economy.is_ill(state,npc)
	var stored := quantity - int(handover) - int(treated)
	if item=="herbs" and Economy.room_for(state,content,npc,item)<stored:
		return {"ok":false,"reason":"full_herbs"}
	if npc=="elda" and item=="grain" and Economy.room_for(state,content,npc,item)<stored:
		return {"ok":false,"reason":"full_pantry"}
	mine["items"][item] = int(mine["items"][item]) - quantity
	if int(mine["items"][item]) == 0:
		mine["items"].erase(item)
	Economy.put(state, content, npc, item, stored)
	var gain := mini(buy_price(content, item) * quantity * 2, 30)
	if treated:
		var illness: Dictionary = state.situations.get("illness_in_valley",{})
		if illness.get("status") == "active" and illness.bind.subject == npc:
			illness["player_treated"] = true
		state.facts["%s:since" % npc] = int(state.facts.get("%s:since" % npc, state.tick)) - HERB_TICKS - Skills.effect(state, content, player_id, "healing", "fever_ticks")  # Kräuter verkürzen die Krankheit
	state.set_relation(npc, player_id, "regard", state.relation(npc, player_id, "regard") + gain)
	var gift_id := state.add_event("gift", player_id, npc, "", -1, {"item": item, "quantity": quantity, "regard": gain,"treated":treated})
	if handover:
		preload("res://scripts/world/bakery.gd").accept_grain(state,gift_id)
	return {"ok": true, "reason": "", "regard": gain, "handover":handover,"treated":treated}


## Summe der Ausrüstungs-Boni ("damage", "max_hp"): je Platz (slot) zählt nur das beste Stück im Inventar.
static func bonus(state: WorldState, content: WorldContent, player_id: String, key: String) -> int:
	var best := {}  # slot -> bester Wert
	for item: String in wallet(state, content, player_id)["items"]:
		var info: Dictionary = content.items["items"].get(item, {})
		if not info.has("slot"):
			continue
		var value := int(info.get("bonus", {}).get(key, 0))
		best[info["slot"]] = maxi(int(best.get(info["slot"], 0)), value)
	var total := 0
	for slot: String in best:
		total += int(best[slot])
	return total
