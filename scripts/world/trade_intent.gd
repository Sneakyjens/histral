class_name TradeIntent
extends RefCounted
## Deutet Handelswünsche, die TradeParser nicht kennt ("hey, i made a bread for you").
## Das Modell schlägt Absicht, Ware und Menge vor. Übernommen wird nur, was im Text oder
## im laufenden Gespräch belegt ist. Kauf und Verkauf werden danach erst angeboten, nie sofort gebucht.

const PROMPT_PATH := "res://data/prompts/trade_intent.v1.txt"
const INTENTS := ["buy", "sell", "give", "accept", "none"]
## Ohne genannte Ware nur nachfragen, wenn der Satz überhaupt nach Übergabe oder Bezahlung klingt
const CUE := "\\b(it|them|this|that|one|two|three|here|take|have|give|gift|present|pay|coins?|buy|sell|deal|yours)\\b"
## Ein gedeutetes Geschenk braucht jemanden, der es bekommt ("I baked bread" reicht nicht)
const FOR_YOU := "\\b(you|yours|gift|present|here|take)\\b"
const HAND_OVER := "^(?:here )?(?:please )?(?:you can |just )?(?:take|have) (?:it|them|this|these)\\b"
const AGREE := ["yes", "yeah", "yep", "sure", "ok", "okay", "deal", "agreed", "buy", "sell", "take", "pay", "coin", "coins", "here"]
const FILLER := ["i", "will", "ll", "d", "it", "them", "that", "this", "those", "these", "please", "pls", "you", "your", "my", "the", "go", "have", "is", "are", "s", "then", "friend", "thanks", "thank", "for", "good", "fine", "great", "and", "to", "want", "would", "like"]


## Alle im Text genannten Waren, auch in der Mehrzahl ("grains").
static func mentioned(content: WorldContent, text: String) -> Array[String]:
	var found: Array[String] = []
	var words := TradeParser.words_of(text)
	for item: String in content.items["items"]:
		for word: String in content.items["items"][item]["words"]:
			if word in words or word + "s" in words:
				found.append(item)
				break
	return found


## Zustimmung zu einem offenen Angebot. Jedes Wort muss bekannt sein, sonst entscheidet das Modell.
static func agrees(message: String, offer: Dictionary) -> bool:
	var words := TradeParser.words_of(message)
	if offer.is_empty() or message.contains("?") or TradeParser.declined(words):
		return false
	if "sell" in words and offer["deal"] != "sell" or "buy" in words and offer["deal"] != "buy":
		return false
	var agreed := false
	for i in words.size():
		var word := words[i]
		if word in AGREE:
			agreed = true
		elif TradeParser.NUMBER_WORDS.has(word) or word.is_valid_int():
			# Nur eine passende Münzzahl. Eine andere Stückzahl ist ein neuer Wunsch.
			var amount: int = int(word) if word.is_valid_int() else int(TradeParser.NUMBER_WORDS[word])
			if i + 1 >= words.size() or not words[i + 1] in ["coin", "coins"] or amount != int(offer.get("quoted", -1)):
				return false
		elif not word in FILLER:
			return false
	return agreed


static func worth_asking(content: WorldContent, message: String, last_item: String) -> bool:
	if TradeParser.declined(TradeParser.words_of(message)):
		return false
	if not mentioned(content, message).is_empty():
		return true
	return not last_item.is_empty() and RegEx.create_from_string("(?i)" + CUE).search(message) != null


## Coroutine. Liefert {"deal", "item", "quantity", "haggle"}, {"accept": true} oder {}.
static func read(text_gen: TextGen, content: WorldContent, message: String, npc_name: String, situation: String, last_item: String, offer: Dictionary, bag := {}) -> Dictionary:
	var request := build_request(content, message, npc_name, situation)
	var result: TextGenResult = await text_gen.generate(request)
	if not result.ok or not SchemaCheck.validate(result.data, request.schema).is_empty():
		return {}
	return validate(content, message, result.data, last_item, offer, bag)


static func validate(content: WorldContent, message: String, proposal: Dictionary, last_item: String, offer: Dictionary, bag := {}) -> Dictionary:
	var intent := str(proposal.get("intent", "none"))
	if TradeParser.declined(TradeParser.words_of(message)) or not intent in INTENTS or intent == "none":
		return {}
	var named := mentioned(content, message)
	# "Take it, my friend" gibt etwas her und kauft nichts
	var handing_over := RegEx.create_from_string(HAND_OVER).search(" ".join(TradeParser.words_of(message))) != null
	if intent == "accept":
		if not offer.is_empty():
			return {"accept": true} if named.is_empty() or named == [offer["item"]] else {}
		if named.is_empty() and handing_over and bag.has(last_item):
			return _wish("gift", last_item, 1)
		# "I will pay" ohne offenes Angebot: erst den Preis nennen
		return _wish("buy", last_item, 1) if named.is_empty() and not last_item.is_empty() else {}
	var item := str(proposal.get("item", "none"))
	if not content.items["items"].has(item) or not (item in named or named.is_empty() and item == last_item):
		return {}
	if intent == "give" and RegEx.create_from_string("(?i)" + FOR_YOU).search(message) == null:
		return {}
	if intent == "buy" and handing_over and bag.has(item):
		intent = "give"
	var quantity := _stated_quantity(message, int(proposal.get("quantity", 1)))
	if quantity < 1:
		return {}
	return _wish("gift" if intent == "give" else intent, item, quantity)


static func _wish(deal: String, item: String, quantity: int) -> Dictionary:
	return {"deal": deal, "item": item, "quantity": quantity, "haggle": false}


## Menge nur, wenn sie wirklich gesagt wurde. 0 = widersprüchlich.
static func _stated_quantity(message: String, proposed: int) -> int:
	var words := TradeParser.words_of(message)
	var stated: Array[int] = []
	for i in words.size():
		if i + 1 < words.size() and words[i + 1] in ["coin", "coins"]:
			continue
		if words[i].is_valid_int():
			stated.append(int(words[i]))
		elif words[i] == "couple":
			stated.append(2)
		elif words[i] == "dozen":
			stated.append(12)
		elif TradeParser.NUMBER_WORDS.has(words[i]):
			stated.append(int(TradeParser.NUMBER_WORDS[words[i]]))
	if stated.is_empty():
		return 1
	return proposed if proposed in stated else 0


static func build_request(content: WorldContent, message: String, npc_name: String, situation: String) -> TextGenRequest:
	var goods: Array[String] = []
	for item: String in content.items["items"]:
		goods.append("- %s = %s" % [item, content.items["items"][item]["name"]])
	var request := TextGenRequest.new()
	request.role = "extractor"
	request.max_tokens = 60
	request.system_prompt = FileAccess.get_file_as_string(PROMPT_PATH) \
		.replace("{npc}", npc_name).replace("{items}", "\n".join(goods)).replace("{situation}", situation)
	request.messages = [{"role": "user", "content": message}]
	request.schema = {
		"type": "object",
		"required": ["intent", "item", "quantity"],
		"properties": {
			"intent": {"type": "string", "enum": INTENTS},
			"item": {"type": "string", "enum": content.items["items"].keys() + ["none"]},
			"quantity": {"type": "integer"},
		},
	}
	return request
