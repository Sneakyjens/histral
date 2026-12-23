class_name TradeTalk
extends RefCounted
## Prüft, ob ein NPC im Gespräch etwas behauptet, das nie gebucht wurde:
## eine Übergabe ohne Handel oder einen Preis, den es nicht gibt.

const GOODS := "(?:bread|loaf|loaves|grain|flour|sacks?|herbs?|fish|wool|yarn|(?:fire)?wood|sword|vest|shawl|bundles?)"
const HANDOVER := [
	"\\bhere(?:['’]s| is| are)?[ ,.!]+(?:you go|(?:is |are )?(?:your|the|a|an|one|two|three)\\b[^.!?]{0,24}\\b" + GOODS + ")",
	"\\btake (?:your|the|this|that|these|a|one|two)\\b[^.!?]{0,16}\\b" + GOODS,
	"\\b(?:it|they)(?:['’]s| is|['’]re| are) (?:all )?yours\\b",
	"\\bi(?:['’]ve| have)? (?:got |have |took |taken )(?:the|your) (?:coins?|money)\\b",
	"\\b(?:you['’]ve |you )?just (?:bought|paid|sold)\\b",
]
const PRICE := "\\b(\\d+|a|an|one|two|three|four|five|six|seven|eight|nine|ten)\\s+(silver|gold|copper|coppers|coins?|pennies|pence)\\b"


## Nach einem gebuchten Handel darf der NPC ihn nicht wieder in Frage stellen
const UNDOES := "\\b(?:take it or leave it|do you have (?:it|them|the coins?)|(?:will|would) you (?:take|like|want) (?:it|them|one)|(?:no|not any|none)\\b[^.!?]{0,20}\\b(?:left|to sell|for (?:you|sale))|(?:can['’]?t|cannot|won['’]?t) sell|sold out|place (?:it|them)|pay (?:up|first|me)|coins? (?:now|first)|hand over|no " + GOODS + ")\\b"


## settled = Ware, die in dieser oder der letzten Nachricht den Besitzer wechselte, sonst leer.
## fresh = in dieser Nachricht. "" = in Ordnung, sonst ein Hinweis für den zweiten Versuch.
static func problem(content: WorldContent, say: String, settled: String, fresh: bool, prices: Array[int]) -> String:
	for pattern: String in HANDOVER:
		var claimed := RegEx.create_from_string("(?i)" + pattern).search(say)
		if claimed == null:
			continue
		var goods := TradeIntent.mentioned(content, claimed.get_string())
		if settled.is_empty() or goods.any(func(item: String) -> bool: return item != settled):
			return "Do not say that goods or coins were handed over. Only what the village reports has changed hands."
	if fresh and RegEx.create_from_string("(?i)" + UNDOES).search(say) != null:
		return "The exchange is already finished. Do not ask for payment, do not offer it again, do not refuse it."
	if prices.is_empty():
		return ""
	for found in RegEx.create_from_string("(?i)" + PRICE).search_all(say):
		var word := found.get_string(1).to_lower()
		var amount: int = int(word) if word.is_valid_int() else int(TradeParser.NUMBER_WORDS[word])
		if not found.get_string(2).to_lower() in ["coin", "coins"] or not amount in prices:
			return "Wrong price. The valley only uses coins. Possible amounts here: %s." % ", ".join(prices.map(func(p: int) -> String: return str(p)))
	return ""


## Mögliche Beträge für die Waren, um die es gerade geht.
static func prices_for(state: WorldState, content: WorldContent, npc: String, goods: Array[String], total: int, player_id := "") -> Array[int]:
	var amounts: Array[int] = []
	var shop: Dictionary = content.items["shops"].get(npc, {})
	for item in goods:
		if item in shop.get("sells", []):
			amounts.append(TradeRules.shop_price(state, content, npc, item))
		if item in shop.get("buys", []):
			amounts.append(TradeRules.sell_price(content, item, state, player_id))
	if total > 0:
		amounts.append(total)
	return amounts
