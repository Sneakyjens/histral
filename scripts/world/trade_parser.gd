class_name TradeParser
extends RefCounted
## Erkennt in der Spielernachricht einen Kauf- oder Verkaufswunsch ("buy two loaves of bread").
## Reine Textregeln, kein Modell: Ob gehandelt wird, entscheidet TradeRules.

const NUMBER_WORDS := {"a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10}


## Gibt {"deal": "buy"|"sell"|"gift", "item", "quantity", "haggle"} oder {} zurück ("give me ..." ist kein Geschenk).
static func parse(content: WorldContent, message: String) -> Dictionary:
	var words := _words(message)
	var deal := ""
	var at := -1
	var haggle := false
	for word in words:
		if word in ["cheaper", "discount", "haggle", "bargain", "reduce", "lower"]:
			haggle = true
	# Geschenk hat Vorrang: "I want to give you bread" ist kein Kauf
	for i in words.size():
		if words[i] in ["give", "gift", "present"] and deal.is_empty() and not (i + 1 < words.size() and words[i + 1] in ["me", "us"]):
			deal = "gift"
			at = i
		if not deal.is_empty():
			continue
		var next := words[i + 1] if i + 1 < words.size() else ""
		var before := words[i - 1] if i > 0 else ""
		if words[i] in ["want", "need", "like", "wanna"] and (words.has("sell") and next != "me" or _has_gift_verb(words)):
			continue  # "I want to sell wool": das Verb sell entscheidet
		if words[i] in ["buy", "purchase", "take", "get", "want", "need", "like", "wanna", "grab"]:
			deal = "buy"
			at = i
		elif words[i] == "have" and before in ["i", "ll", "me", "we"]:
			deal = "buy"  # "can I have", "I'll have", "let me have"
			at = i
		elif words[i] == "give" and next in ["me", "us"]:
			deal = "buy"  # "give me two loaves"
			at = i
		elif words[i] == "sell":
			deal = "buy" if next in ["me", "us"] else "sell"  # "sell me a sword" = der Spieler kauft
			at = i
	if deal.is_empty():
		return {}
	for i in range(at + 1, words.size()):
		for item: String in content.items["items"]:
			if words[i] in content.items["items"][item]["words"]:
				return {"deal": deal, "item": item, "quantity": _quantity(words, at + 1, i), "haggle": haggle and deal == "buy"}
	return {}


static func _quantity(words: PackedStringArray, from: int, to: int) -> int:
	for i in range(from, to):
		if words[i].is_valid_int():
			return clampi(int(words[i]), 1, 99)
		if NUMBER_WORDS.has(words[i]):
			return int(NUMBER_WORDS[words[i]])
	return 1


static func words_of(message: String) -> PackedStringArray:
	return _words(message)


## Menge vor Position "to" (siehe _quantity), 1 wenn keine genannt
static func quantity_before(words: PackedStringArray, to: int) -> int:
	return _quantity(words, 0, to)


static func _words(message: String) -> PackedStringArray:
	var clean := ""
	for ch in message.to_lower():
		clean += ch if ch.unicode_at(0) < 128 and (ch >= "a" and ch <= "z" or ch >= "0" and ch <= "9") else " "
	return clean.split(" ", false)


static func _has_gift_verb(words: PackedStringArray) -> bool:
	for i in words.size():
		if words[i] in ["give", "gift", "present"] and not (i + 1 < words.size() and words[i + 1] in ["me", "us"]):
			return true
	return false
