class_name TradeRules
extends RefCounted
## Gegenstände, Münzen und Handel. Nur ganze Zahlen, ohne Zufall, alles in einem Zug
## (erst prüfen, dann ändern), damit nichts verloren geht oder doppelt entsteht.
## Das Sprachmodell handelt nie selbst: Der Handel kommt aus TradeParser oder aus Befehlen.

const COINS := "coins"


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


static func sell_price(content: WorldContent, item: String) -> int:
	return maxi(1, buy_price(content, item) * int(content.items["sell_factor_percent"]) / 100)


## Spieler kauft von einem NPC. Gibt {"ok", "reason", "cost"} zurück.
static func buy(state: WorldState, content: WorldContent, player_id: String, npc: String, item: String, quantity: int) -> Dictionary:
	var problem := _check_shop(state, content, player_id, npc, item, quantity, "sells")
	if not problem.is_empty():
		return {"ok": false, "reason": problem}
	var cost := buy_price(content, item) * quantity
	var mine := wallet(state, content, player_id)
	if int(mine[COINS]) < cost:
		return {"ok": false, "reason": "no_coins"}
	mine[COINS] = int(mine[COINS]) - cost
	mine["items"][item] = int(mine["items"].get(item, 0)) + quantity
	state.add_event("trade", player_id, npc, "", -1, {"deal": "buy", "item": item, "quantity": quantity, "coins": cost})
	return {"ok": true, "reason": "", "cost": cost}


## Spieler verkauft an einen NPC.
static func sell(state: WorldState, content: WorldContent, player_id: String, npc: String, item: String, quantity: int) -> Dictionary:
	var problem := _check_shop(state, content, player_id, npc, item, quantity, "buys")
	if not problem.is_empty():
		return {"ok": false, "reason": problem}
	var mine := wallet(state, content, player_id)
	if int(mine["items"].get(item, 0)) < quantity:
		return {"ok": false, "reason": "no_items"}
	var gain := sell_price(content, item) * quantity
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
	if not item in content.items["shops"][npc][side]:
		return "not_traded"
	return ""


## Beschreibung des Ladens für den Prompt ("You sell ... You buy ...").
static func shop_text(content: WorldContent, npc: String) -> String:
	var shop: Dictionary = content.items["shops"].get(npc, {})
	if shop.is_empty():
		return ""
	var sells := PackedStringArray()
	for item: String in shop["sells"]:
		sells.append("%s for %d coins" % [content.items["items"][item]["name"], buy_price(content, item)])
	var buys := PackedStringArray()
	for item: String in shop["buys"]:
		buys.append("%s for %d coins" % [content.items["items"][item]["name"], sell_price(content, item)])
	return "You trade goods. You sell: %s. You buy: %s. Prices are fixed and the village rules handle every sale, so never invent other prices." % [", ".join(sells), ", ".join(buys)]
