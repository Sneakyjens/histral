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
	_check("parser: buy two bread", p == {"deal": "buy", "item": "bread", "quantity": 2})
	p = TradeParser.parse(c, "Can I sell 3 fish?")
	_check("parser: sell 3 fish", p == {"deal": "sell", "item": "fish", "quantity": 3})
	_check("parser: plain chat is no trade", TradeParser.parse(c, "How is the weather?").is_empty() and TradeParser.parse(c, "I bought some bread yesterday").is_empty())
	_check("parser: no item, no deal", TradeParser.parse(c, "I want to buy something").is_empty())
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
	World.reset()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
