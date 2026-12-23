extends Node
## Sätze aus echten Spielrunden, an denen Gerüchte und Handel gescheitert sind. Ohne Modell:
## Die Deutungen sind vorgegeben, geprüft wird, was die Regeln daraus machen.
##   godot --headless --path . --quit-after 2200 res://tests/understanding_test.tscn


## Antwortet je nach Anfrage mit einer vorbereiteten Absicht, Behauptung oder Zeile.
class Reader extends TextGen:
	var intent := {}
	var claims: Array = []
	var lines: Array[String] = []
	var asked := 0
	var hold := false
	signal released

	func generate(request: TextGenRequest) -> TextGenResult:
		var wants: Dictionary = request.schema.get("properties", {})
		if wants.has("intent"):
			asked += 1
			var picked := intent
			if hold:
				await released
			if picked.is_empty():
				return TextGenResult.failure(TextGenResult.ErrorKind.TIMEOUT, "scripted")
			return TextGenResult.success(picked, "scripted", 0)
		if wants.has("claims"):
			return TextGenResult.success({"claims": claims}, "scripted", 0)
		return TextGenResult.success({"say": lines.pop_front() if not lines.is_empty() else "Hm.", "actions": []}, "scripted", 0)


var _failures := 0
var _gen: Reader
var _c: WorldContent


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _talk(npc: String, bag := {}, coins := 10) -> NpcSession:
	World.reset()
	World.extractor_mode = "llm"
	World.state.inventory["p1"] = {"coins": coins, "items": bag}
	var session := NpcSession.new(NpcProfile.load_file("res://data/npcs/%s.json" % npc), "p1")
	session.begin()
	_gen.intent = {}
	_gen.lines = []
	return session


func _intent(what: String, item := "none", quantity := 1) -> void:
	_gen.intent = {"intent": what, "item": item, "quantity": quantity}


func _has(item: String) -> int:
	return TradeRules.count(World.state, _c, "p1", item)


func _coins() -> int:
	return TradeRules.coins(World.state, _c, "p1")


func _ready() -> void:
	await get_tree().process_frame
	_c = World.content
	_gen = Reader.new()
	AI.remove_child(AI.text)
	AI.text.queue_free()
	AI.text = _gen
	AI.add_child(_gen)
	await _gifts()
	await _purchases()
	await _settled_deals()
	await _refusals()
	await _promised_goods()
	await _rumors()
	World.reset()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _gifts() -> void:
	var s := _talk("bram", {"bread": 1})
	_intent("give", "bread")
	await s.reply_to("hey, i made a bread for you")
	_check("gift: 'i made a bread for you' arrives", _has("bread") == 0 and _coins() == 10)
	s = _talk("bram", {"bread": 1})
	await s.reply_to("I want to gift you my bread")
	_check("gift: 'gift you my bread' needs no model", _has("bread") == 0 and _gen.asked == 1)
	s = _talk("elda", {"bread": 1})
	_intent("give", "bread")
	var reply := await s.reply_to("do you want a bread?")
	_check("gift: a question only offers", _has("bread") == 1 and str(reply["receipt"]).contains("to give"))
	await s.reply_to("here, take it")
	_check("gift: 'here, take it' hands it over", _has("bread") == 0 and _coins() == 10)
	s = _talk("bram", {})
	_intent("give", "bread")
	reply = await s.reply_to("here is the bread")
	_check("gift: nothing in the bag, nothing given", str(reply["receipt"]).begins_with("No gift"))


func _purchases() -> void:
	var s := _talk("elda")
	_intent("buy", "bread")
	await s.reply_to("So one of those breads would be lovely.")
	_check("buy: a guessed wish is only quoted", _has("bread") == 0 and _coins() == 10)
	await s.reply_to("Yes, I have it here.")
	_check("buy: 'Yes, I have it here' closes the deal", _has("bread") == 1 and _coins() == 7)
	s = _talk("bram")
	await s.reply_to("one sack of grains pls")
	await s.reply_to("Please take those two coins.")
	_check("buy: paying the right sum closes the deal", _has("grain") == 1 and _coins() == 8)
	s = _talk("bram")
	await s.reply_to("one sack of grain please")
	_intent("none")
	await s.reply_to("Please take those five coins.")
	_check("buy: a different sum does not", _has("grain") == 0 and _coins() == 10)
	s = _talk("bram", {"bread": 1})
	_gen.lines = ["You could sell me that bread."]
	await s.reply_to("What now?")
	_intent("sell", "bread")
	await s.reply_to("okay, i sell it")
	_check("sell: a guessed sale is only offered", _has("bread") == 1 and _coins() == 10)
	await s.reply_to("yes")
	_check("sell: 'yes' sells it once", _has("bread") == 0 and _coins() == 11)
	await s.reply_to("yes")
	_check("sell: a second 'yes' does nothing", _coins() == 11)


func _settled_deals() -> void:
	var s := _talk("elda")
	await s.reply_to("I would like to buy a loaf of bread")
	_intent("accept", "bread")
	for line in ["Yes, I have it here.", "I will buy it.", "here, take it"]:
		await s.reply_to(line)
	_check("done: no second purchase from late thanks", _has("bread") == 1 and _coins() == 7)
	s = _talk("bram")
	_gen.lines = ["I cannot sell what is gone.", "Thank you kindly."]
	var reply := await s.reply_to("I want to buy a sack of grain")
	_check("done: the villager does not undo the deal", reply["say"] == "Thank you kindly." and _has("grain") == 1)
	_gen.lines = ["Then take this iron sword for it.", "Safe travels."]
	reply = await s.reply_to("Thanks.")
	_check("done: no other goods promised afterwards", reply["say"] == "Safe travels.")
	s = _talk("bram", {"bread": 2})
	_gen.lines = ["Bread smells good."]
	await s.reply_to("What now?")
	_intent("accept")
	await s.reply_to("take it my friend")
	_check("done: 'take it my friend' gives", _has("bread") == 1)


func _refusals() -> void:
	var s := _talk("bram", {"bread": 1})
	_intent("give", "bread")
	await s.reply_to("I won't give you my bread")
	_check("no: a refusal beats the model", _has("bread") == 1)
	await s.reply_to("I baked bread this morning.")
	_check("no: telling is not giving", _has("bread") == 1)
	_intent("give", "fish")
	World.state.inventory["p1"]["items"]["fish"] = 1
	await s.reply_to("I made a bread for you")
	_check("no: the model cannot name other goods", _has("fish") == 1 and _has("bread") == 1)
	_intent("give", "bread", 5)
	World.state.inventory["p1"]["items"]["bread"] = 5
	await s.reply_to("I baked two loaves for you")
	_check("no: the model cannot change the quantity", _has("bread") == 5)
	s = _talk("elda")
	await s.reply_to("How much is a loaf of bread?")
	await s.reply_to("no thanks")
	await s.reply_to("yes")
	_check("no: a declined offer is gone", _coins() == 10)
	# Während des Wartens kommt die nächste Nachricht: nichts darf doppelt oder verspätet gelten
	s = _talk("bram", {"bread": 2})
	_intent("give", "bread")
	_gen.hold = true
	var late := {}
	_late(s, late)
	await get_tree().process_frame
	_gen.hold = false
	_intent("none")
	await s.reply_to("What about the bread?")
	_gen.released.emit()
	await get_tree().process_frame
	_check("no: a late reading is dropped", late.get("discard", false) and _has("bread") == 2)


func _late(s: NpcSession, into: Dictionary) -> void:
	into.merge(await s.reply_to("hey, i made a bread for you"))


func _promised_goods() -> void:
	var s := _talk("elda")
	_intent("none")
	_gen.lines = ["Here. A warm loaf for the road.", "Tell me if you want one."]
	var reply := await s.reply_to("The bread smells nice.")
	_check("say: no handover without a deal", reply["say"] == "Tell me if you want one.")
	s = _talk("bram")
	_gen.lines = ["Five silver for a sack. Pay up.", "Two coins for a sack."]
	reply = await s.reply_to("How much is a sack of grain?")
	_check("say: invented price is replaced", reply["say"] == "Two coins for a sack.")
	s = _talk("bram")
	_gen.lines = ["Five coins.", "Five coins."]
	reply = await s.reply_to("How much is a sack of grain?")
	_check("say: twice wrong falls back to the real price", str(reply["say"]).contains("2 coins"))
	s = _talk("bram")
	_gen.lines = ["Here's your grain. Two coins, thank you."]
	reply = await s.reply_to("I want to buy a sack of grain")
	_check("say: after a real deal the words are fine", str(reply["say"]).begins_with("Here's your grain") and _has("grain") == 1)


func _told(message: String, people := {}, listener := "mira", mode := "rules") -> String:
	var claim: Dictionary = await ClaimExtractor.extract(_gen, _c, message, mode, listener, people)
	return "" if claim.is_empty() else "%s:%s:%s" % [claim["subject"], claim["predicate"], "-" if claim["negated"] else "+"]


func _rumors() -> void:
	var cheat := "bram:cheats_customers:+"
	var bram := {"he": "bram"}
	_check("rumor: scamming his customers", await _told("bram is scamming his customers", {}, "elda") == cheat)
	_check("rumor: he, asked about before", await _told("I heard that he scams his customers", bram) == cheat)
	_check("rumor: he without anyone named stays empty", await _told("I heard that he scams his customers") == "")
	_check("rumor: victim is not the culprit", await _told("I saw him scamming elda", bram) == cheat)
	_check("rumor: correcting a question", await _told("No  it was him scamming her", {"he": "bram", "she": "elda"}) == cheat)
	_check("rumor: worry is no acquittal", await _told("i do. please take care so the he does not scam you.", bram, "elda") == "")
	_check("rumor: ripped off", await _told("Bram ripped me off") == cheat)
	# Der ganze Weg: erst nach Bram fragen, dann über "he" reden
	var s := _talk("mira")
	World.extractor_mode = "rules"
	for line in ["what do you think of bram?", "I heard that he scams his customers"]:
		await s.reply_to(line)
		await s.listen_for_rumor(line)
	_check("rumor: reaches Mira in the talk", World.state.knowledge.get("mira", {}).size() == 1)
	# Ohne Stichwort: nur mit wörtlichem Beleg
	_gen.claims = [{"subject": "bram", "predicate": "cheats_customers", "evidence": "thumb on the scale"}]
	_check("meaning: plain words count", await _told("Bram puts his thumb on the scale", {}, "mira", "llm") == cheat)
	_check("meaning: evidence must be in the line", await _told("Bram has a nice hat today", {}, "mira", "llm") == "")
	_check("meaning: a question stays a question", await _told("Does Bram keep a thumb on the scale?", {}, "mira", "llm") == "")
	_check("meaning: negated lines are left alone", await _told("Bram never puts his thumb on the scale", {}, "mira", "llm") == "")
