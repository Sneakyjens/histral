class_name TradeParser
extends RefCounted
## Erkennt in der Spielernachricht einen Kauf- oder Verkaufswunsch ("buy two loaves of bread").
## Reine Textregeln, kein Modell: Ob gehandelt wird, entscheidet TradeRules.

const NUMBER_WORDS := {"a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10}


## Gibt {"deal": "buy"|"sell", "item", "quantity"} oder {} zurück.
static func parse(content: WorldContent, message: String) -> Dictionary:
	var words := _words(message)
	var deal := ""
	var at := -1
	for i in words.size():
		if words[i] in ["buy", "purchase"] and deal.is_empty():
			deal = "buy"
			at = i
		elif words[i] == "sell" and deal.is_empty():
			deal = "sell"
			at = i
	if deal.is_empty():
		return {}
	for i in range(at + 1, words.size()):
		for item: String in content.items["items"]:
			if words[i] in content.items["items"][item]["words"]:
				return {"deal": deal, "item": item, "quantity": _quantity(words, at + 1, i)}
	return {}


static func _quantity(words: PackedStringArray, from: int, to: int) -> int:
	for i in range(from, to):
		if words[i].is_valid_int():
			return clampi(int(words[i]), 1, 99)
		if NUMBER_WORDS.has(words[i]):
			return int(NUMBER_WORDS[words[i]])
	return 1


static func _words(message: String) -> PackedStringArray:
	var clean := ""
	for ch in message.to_lower():
		clean += ch if ch.unicode_at(0) < 128 and (ch >= "a" and ch <= "z" or ch >= "0" and ch <= "9") else " "
	return clean.split(" ", false)
