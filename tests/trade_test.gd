extends Node
## Handel ohne Modell: Kaufen, Verkaufen, Geben, Parser, kein Duplizieren, Speichern.
##   godot --headless --path . --quit-after 3600 res://tests/trade_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _total(item: String) -> int:
	var sum := 0
	for pid: String in ["p1", "p2"]:
		sum += TradeRules.count(World.state, World.content, pid, item)
	return sum


func _coins_total() -> int:
	return TradeRules.coins(World.state, World.content, "p1") + TradeRules.coins(World.state, World.content, "p2")


func _ready() -> void:
	await get_tree().process_frame
	World.reset()
	var c := World.content
	var wool := TradeParser.parse(c,"I want to buy two balls of wool")
	_check("order crafting supplies",wool.get("item")=="wool" and wool.get("quantity")==2)
	var shawl := TradeParser.parse(c,"I give you a woollen shawl")
	_check("gift by inventory name",shawl.get("item")=="wool_wrap" and shawl.get("deal")=="gift")
	_check("start coins", TradeRules.coins(World.state, c, "p1") == 10)
	var r := World.apply("p1", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "bread", "quantity": 2})
	_check("buy two loaves", r["ok"] and TradeRules.count(World.state, c, "p1", "bread") == 2 and TradeRules.coins(World.state, c, "p1") == 4)
	r = World.apply("p1", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "bread", "quantity": 2})
	_check("cannot afford more", not r["ok"] and r["reason"] == "no_coins" and TradeRules.coins(World.state, c, "p1") == 4)
	r = World.apply("p1", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "fish", "quantity": 1})
	_check("Elda does not sell fish", not r["ok"] and r["reason"] == "not_traded")
	r = World.apply("p1", {"cmd": "trade", "npc": "bram", "deal": "sell", "item": "bread", "quantity": 1})
	_check("Bram buys bread at half price", r["ok"] and TradeRules.coins(World.state, c, "p1") == 5 and TradeRules.count(World.state, c, "p1", "bread") == 1)
	r = World.apply("p1", {"cmd": "trade", "npc": "bram", "deal": "sell", "item": "bread", "quantity": 5})
	_check("cannot sell what you lack", not r["ok"] and r["reason"] == "no_items")
	for bad in [0, -3, 11, 999999]:
		r = World.apply("p1", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "bread", "quantity": bad})
		_check("bad quantity %d refused" % bad, not r["ok"] and r["reason"] == "bad_quantity")
	r = World.apply("p1", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "sword", "quantity": 1})
	_check("unknown item refused", not r["ok"])
	# Geben zwischen Spielern: nichts geht verloren oder entsteht neu
	var items_before := _total("bread")
	var coins_before := _coins_total()
	r = World.apply("p1", {"cmd": "give", "to": "p2", "item": "bread", "quantity": 1})
	_check("give bread to p2", r["ok"] and TradeRules.count(World.state, c, "p2", "bread") == 1 and _total("bread") == items_before)
	r = World.apply("p1", {"cmd": "give", "to": "p2", "item": "coins", "quantity": 3})
	_check("give coins", r["ok"] and _coins_total() == coins_before)
	r = World.apply("p1", {"cmd": "give", "to": "p2", "item": "bread", "quantity": 1})
	_check("cannot give what you lack", not r["ok"] and _total("bread") == items_before)
	r = World.apply("p1", {"cmd": "give", "to": "p1", "item": "coins", "quantity": 1})
	_check("cannot give to yourself", not r["ok"])
	r = World.apply("p1", {"cmd": "give", "to": "p2", "item": "coins", "quantity": -5})
	_check("negative gift refused (no stealing)", not r["ok"] and _coins_total() == coins_before)
	# Wütende NPCs handeln nicht
	World.state.set_relation("elda", "p2", "regard", -50)
	r = World.apply("p2", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "bread", "quantity": 1})
	_check("angry NPC refuses trade", not r["ok"] and r["reason"] == "hostile")
	# Parser
	var p := TradeParser.parse(c, "I'd like to buy two loaves of bread, please")
	_check("parser: buy two bread", p == {"deal": "buy", "item": "bread", "quantity": 2, "haggle": false})
	p = TradeParser.parse(c, "Can I sell 3 fish?")
	_check("parser: sell 3 fish", p == {"deal": "sell", "item": "fish", "quantity": 3, "haggle": false})
	_check("parser: plain chat is no trade", TradeParser.parse(c, "How is the weather?").is_empty() and TradeParser.parse(c, "I bought some bread yesterday").is_empty())
	_check("parser: no item, no deal", TradeParser.parse(c, "I want to buy something").is_empty())
	for line in ["I'll take a look at the sword.", "Can I have a look at your sword?", "I want to take a walk in the wood.", "Give me a moment, I am thinking about the bread.", "I need a minute to think about the bread price."]:
		_check("no unintended deal: " + line, TradeParser.parse(c, line).is_empty())
	_check("a couple means two", TradeParser.parse(c, "I'd like a couple of loaves.").get("quantity") == 2)
	_check("a dozen is not one", TradeParser.parse(c, "I want a dozen loaves of bread.").get("quantity") == 12)
	# Gespräch: Handel im Chat
	var session := NpcSession.new(NpcProfile.load_file("res://data/npcs/elda.json"), "p2")
	World.state.set_relation("elda", "p2", "regard", 0)
	session.begin()
	var before := TradeRules.coins(World.state, c, "p2")
	await session.reply_to("I would like to buy a loaf of bread")
	_check("chat purchase goes through the rules", TradeRules.coins(World.state, c, "p2") == before - 3)
	_check("shop and result reach the prompt", session.brain.attitude.contains("You sell: loaf of bread for 3 coins") and session.brain.attitude.contains("The deal is done"))
	# Speichern
	var back := WorldState.from_dict(JSON.parse_string(JSON.stringify(World.state.to_dict())))
	_check("inventory survives save and load", JSON.stringify(back.to_dict()) == JSON.stringify(World.state.to_dict()) and TradeRules.count(back, c, "p2", "bread") >= 1)
	# Aufträge zahlen Münzen
	World.reset()
	var coins_start := TradeRules.coins(World.state, c, "p1")
	World.apply("p1", {"cmd": "begin_encounter", "npc": "elda"})
	World.quest_text("p1", "elda")
	World.apply("p1", {"cmd": "begin_encounter", "npc": "mira"})
	World.apply("p1", {"cmd": "begin_encounter", "npc": "bram"})
	_check("quest pays coins", TradeRules.coins(World.state, c, "p1") == coins_start + 5)
	_test_use_and_reputation()
	_test_gear_items()
	await _test_dead_ends()
	World.reset()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Essen, Ruf-Preis, Folgen eines geglaubten Gerüchts für die Beziehung des Zuhörers
func _test_use_and_reputation() -> void:
	var c := World.content
	World.reset()
	World.apply("p1", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "bread", "quantity": 1})
	var healed := []
	World.item_used.connect(func(who: String, amount: int) -> void: healed.append([who, amount]))
	var eaten := World.apply("p1", {"cmd": "use", "item": "bread"})
	_check("use: bread is eaten and heals", eaten["ok"] and eaten["heal"] == 12 and healed == [["p1", 12]] and TradeRules.count(World.state, c, "p1", "bread") == 0)
	_check("use: nothing left to eat", not World.apply("p1", {"cmd": "use", "item": "bread"})["ok"])
	World.apply("p1", {"cmd": "trade", "npc": "elda", "deal": "buy", "item": "bread", "quantity": 1})
	World.can_heal = func(_who: String) -> bool: return false
	_check("use: refused at full health, item kept", World.apply("p1", {"cmd": "use", "item": "bread"})["reason"] == "full_health" and TradeRules.count(World.state, c, "p1", "bread") == 1)
	World.can_heal = Callable()
	_check("use: wool cannot be eaten", World.apply("p1", {"cmd": "use", "item": "wool"})["reason"] in ["not_usable", "no_items"])
	# Ruf: Mira glaubt "Bram betrügt" -> Fisch bei Bram billiger, Mira sieht Bram schlechter
	World.reset()
	_check("rep: normal fish price", TradeRules.shop_price(World.state, c, "bram", "fish") == 5)
	var regard_before := World.state.relation("mira", "bram", "regard")
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": {"subject": "bram", "predicate": "cheats_customers", "negated": false}})
	_check("rep: Mira's regard for Bram drops after believing it", World.state.relation("mira", "bram", "regard") < regard_before)
	_check("rep: Bram's prices fall by 10 percent steps", TradeRules.reputation_discount(World.state, c, "bram") == 10 and TradeRules.shop_price(World.state, c, "bram", "fish") == 4)
	_check("rep: the shop text tells the NPC", TradeRules.shop_text(c, "bram", World.state).contains("Business is slow"))
	World.reset()


## Wer pleite ist oder nichts los wird, erfährt, was jetzt gerade geht
func _test_dead_ends() -> void:
	var c := World.content
	World.reset()
	World.state.inventory["p1"] = {"coins": 0, "items": {"wood": 9}}
	var bram := NpcSession.new(NpcProfile.load_file("res://data/npcs/bram.json"), "p1")
	var said: String = await bram._handle_trade("I want to buy a fish")
	_check("broke: Bram sends you for firewood (%s)" % bram._receipt, said.contains("sell them to Elda as firewood") and bram._receipt.contains("Elda buys firewood") and not bram._receipt.contains("_"))
	var elda := NpcSession.new(NpcProfile.load_file("res://data/npcs/elda.json"), "p1")
	said = await elda._handle_trade("I want to buy a loaf of bread")
	_check("broke: Elda speaks of herself", said.contains("sell them to me"))
	_check("the advice holds", TradeRules.sell(World.state, c, "p1", "elda", "wood", 6)["ok"] and TradeRules.wallet(World.state, c, "p1")["coins"] == 6)
	_check("and changes once she is full", not TradeRules.earn_tip(World.state, c, "bram")[0].contains("firewood") and TradeRules.earn_tip(World.state, c, "bram")[0].contains("wolf"))
	said = await elda._handle_trade("I want to sell a bundle of firewood")
	_check("full: nobody else buys firewood (%s)" % elda._receipt, elda._receipt == "No trade · Elda has no room for more" and not said.contains("instead"))
	TradeRules.wallet(World.state, c, "p1")["items"]["blanket"] = 1
	World.state.stocks["elda"]["blanket"] = 3
	said = await elda._handle_trade("I want to sell a blanket")
	_check("full: Bram still takes a blanket (%s)" % elda._receipt, elda._receipt.ends_with("Try Bram") and said.contains("sell it to Bram instead"))
	World.state.facts["bram:is_ill"] = true
	_check("but not while he is ill", TradeRules.other_buyer(World.state, c, "elda", "blanket") != "bram")
	World.reset()


func _test_gear_items() -> void:
	var c := World.content
	World.reset()
	World.state.inventory["p1"] = {"coins": 100, "items": {}}
	_check("gear: no items, no bonus", TradeRules.bonus(World.state, c, "p1", "damage") == 0 and TradeRules.bonus(World.state, c, "p1", "max_hp") == 0)
	_check("gear: Bram sells the iron sword", TradeRules.buy(World.state, c, "p1", "bram", "iron_sword", 1)["ok"])
	_check("gear: Elda sells the leather vest", TradeRules.buy(World.state, c, "p1", "elda", "leather_vest", 1)["ok"])
	_check("gear: bonuses count", TradeRules.bonus(World.state, c, "p1", "damage") == 5 and TradeRules.bonus(World.state, c, "p1", "max_hp") == 15)
	TradeRules.buy(World.state, c, "p1", "bram", "iron_sword", 1)
	_check("gear: a second sword does not stack", TradeRules.bonus(World.state, c, "p1", "damage") == 5)
	_check("parser: 'buy a sword' finds the item", TradeParser.parse(c, "I want to buy a sword")["item"] == "iron_sword")
	World.reset()
