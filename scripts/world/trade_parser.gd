class_name TradeParser
extends RefCounted
## Erkennt in der Spielernachricht einen Kauf- oder Verkaufswunsch ("buy two loaves of bread").
## Reine Textregeln, kein Modell: Ob gehandelt wird, entscheidet TradeRules.

const NUMBER_WORDS := {"a": 1, "an": 1, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10}

# Verb und Ware müssen zusammengehören. Bei unklarer Menge oder mehreren
# Artikeln ändert das Gespräch den Beutel nicht.
const POLITE := "^(?:please |then |yes |okay |ok |hey |thanks |dear |mira |bram |elda )*"
const REQUEST := "(?:(?:can|could|may|shall) (?:i|we) |(?:can|could|would) you |(?:i|we) (?:would |d )(?:like|love) to |(?:i|we) (?:want to |wanna |will |ll )?)?(?:please )?(buy|purchase|sell|give|gift|present|take|grab) "
const ORDER := "(?:(?:i|we) (?:want|need|wanna|would like|d like|ll have)|(?:can|could|may) (?:i|we) (?:please )?(?:get|have)|let me (?:get|have)) "
const QUESTION := "^(?:how much(?: for| is| are)?|do you sell|do you have|what s the price of|what is the price of) "
const COUNT := "(?:(a couple of|a dozen|a|an|some|any|my|your|this|the|one|two|three|four|five|six|seven|eight|nine|ten|\\d+) )?"
const PRODUCT := "(?:(?:balls?|bundles?|loaves|loaf|sacks?) of )?(?:smoked |iron |leather )?([a-z]+)"
const ENDING := "(?: please| pls| thanks| from you| to you| as a gift| for me| cheaper| for a discount| at a discount)*$"


static func declined(words: PackedStringArray) -> bool:
	for word in words:
		if word in ["no", "not", "never", "don", "dont", "won", "wont", "wouldn", "wouldnt", "cant", "t", "cannot", "without", "if", "zero", "cancel", "maybe", "instead", "unless", "or"]:
			return true
		if word.is_valid_int() and int(word) < 1:
			return true
	return false


static func parse(content: WorldContent, message: String) -> Dictionary:
	var words := _words(message)
	var phrase := " ".join(words)
	if declined(words) or message.contains("-") or RegEx.create_from_string("\\d[.,]\\d").search(message) != null:
		return {}
	var request := RegEx.create_from_string(POLITE + REQUEST).search(phrase)
	var deal := "buy"
	if request != null:
		var verb := request.get_string(1)
		phrase = phrase.substr(request.get_end())
		var for_me := phrase.begins_with("me ") or phrase.begins_with("us ")
		if verb in ["give", "gift", "present"] and not for_me:
			deal = "gift"
		elif verb == "sell" and not for_me:
			deal = "sell"
		phrase = phrase.trim_prefix("me ").trim_prefix("us ").trim_prefix("you ")
	else:
		var order := RegEx.create_from_string(POLITE + ORDER).search(phrase)
		if order == null:
			return {}
		phrase = phrase.substr(order.get_end())
	# "Take my bread" ist kein Kauf. Was gemeint ist, deutet TradeIntent.
	if deal == "buy" and (phrase.begins_with("my ") or phrase.begins_with("this ")):
		return {}
	return _product(content, phrase, deal)


## Ein konkreter Artikel ohne Kaufverb ist erst eine Preisanfrage.
static func inquiry(content: WorldContent, message: String) -> Dictionary:
	var words := _words(message)
	if declined(words) or message.contains("-"):
		return {}
	var phrase := RegEx.create_from_string(QUESTION).sub(" ".join(words), "")
	return _product(content, phrase, "buy")


static func _product(content: WorldContent, phrase: String, deal: String) -> Dictionary:
	phrase = phrase.replace("woollen shawl","shawl").replace("woolen shawl","shawl")
	var order := RegEx.create_from_string("^" + COUNT + PRODUCT + ENDING).search(phrase)
	if order == null:
		return {}
	var count := order.get_string(1)
	var quantity := int(count) if count.is_valid_int() else int(NUMBER_WORDS.get(count, 1))
	if count == "a couple of":
		quantity = 2
	elif count == "a dozen":
		quantity = 12
	for item: String in content.items["items"]:
		if order.get_string(2) in content.items["items"][item]["words"] or order.get_string(2).trim_suffix("s") in content.items["items"][item]["words"]:
			var haggle := deal == "buy" and (phrase.contains("cheaper") or phrase.contains("discount"))
			return {"deal": deal, "item": item, "quantity": quantity, "haggle": haggle}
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
