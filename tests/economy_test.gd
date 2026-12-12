extends Node
## Endliche Wirtschaft: Vorrat, Kasse, Nachproduktion, Krankheit, Zähler ab Annahme.
## godot --headless --path . --quit-after 3600 res://tests/economy_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	var c := WorldContent.load_default()
	var s := WorldState.new()
	s.set_initial_relations(c.rules.get("relations", {}))
	_check("stock: Elda starts with 6 bread, 40 coins", Economy.stock(s, c, "elda", "bread") == 6 and Economy.purse(s, c, "elda") == 40)
	s.inventory["p1"] = {"coins": 100, "items": {}}
	for i in 6:
		TradeRules.buy(s, c, "p1", "elda", "bread", 1)
	_check("buy: six loaves empty the shelf", Economy.stock(s, c, "elda", "bread") == 0)
	var r := TradeRules.buy(s, c, "p1", "elda", "bread", 1)
	_check("buy: sold out is refused and costs nothing", not r["ok"] and r["reason"] == "sold_out" and TradeRules.coins(s, c, "p1") == 100 - 18)
	_check("buy: the shop earned the coins", Economy.purse(s, c, "elda") == 40 + 18)
	_check("shop text names sold-out goods", TradeRules.shop_text(c, "elda", s).contains("sold out of: loaf of bread"))
	# Ankauf aus der Kasse
	s.inventory["p1"]["items"]["wool"] = 3
	var coins_before := TradeRules.coins(s, c, "p1")
	_check("sell: Elda buys wool and pays from her purse", TradeRules.sell(s, c, "p1", "elda", "wool", 3)["ok"] and Economy.stock(s, c, "elda", "wool") == 3 and TradeRules.coins(s, c, "p1") == coins_before + 6)
	s.purses["elda"] = 1
	s.inventory["p1"]["items"]["wool"] = 1
	r = TradeRules.sell(s, c, "p1", "elda", "wool", 1)
	_check("sell: an empty cash box refuses", not r["ok"] and r["reason"] == "npc_poor")
	s.purses["elda"] = 50
	s.stocks["elda"]["wool"] = 6
	r = TradeRules.sell(s, c, "p1", "elda", "wool", 1)
	_check("sell: a full store refuses", not r["ok"] and r["reason"] == "npc_full")
	# Krankheit schließt den Laden
	s.facts["bram:is_ill"] = true
	r = TradeRules.buy(s, c, "p1", "bram", "fish", 1)
	_check("ill shopkeeper does not trade", not r["ok"] and r["reason"] == "ill")
	s.facts.erase("bram:is_ill")
	# Produktion braucht Zutat
	var t := WorldState.new()
	t.set_initial_relations(c.rules.get("relations", {}))
	Economy.stock(t, c, "elda", "bread")
	t.stocks["elda"]["bread"] = 0
	t.stocks["elda"]["grain"] = 0
	for i in 10:
		t.tick += 1
		Economy.tick(t, c)
	_check("production: no grain, no new bread", t.stocks["elda"]["bread"] == 0)
	t.stocks["elda"]["grain"] = 2
	for i in 4:
		t.tick += 1
		Economy.tick(t, c)
	_check("production: grain becomes bread", t.stocks["elda"]["bread"] == 2 and t.stocks["elda"]["grain"] == 0)
	# Langlauf ohne Spieler: nichts läuft über, nichts bleibt dauerhaft leer
	for seed_value in [1, 7, 42]:
		var w := WorldState.new()
		w.seed = seed_value
		w.set_initial_relations(c.rules.get("relations", {}))
		var zero_streak := {}
		var over := false
		for i in 500:
			RumorSpread.tick(w, c)
			for npc: String in c.items["shops"]:
				for item: String in c.items["shops"][npc]["stock"]:
					var n := int(w.stocks[npc][item])
					over = over or n > int(c.items["shops"][npc]["stock"][item]["max"])
					var rule: Dictionary = c.items["shops"][npc]["stock"][item]
					if int(rule.get("every", 0)) > 0 and n == 0:
						zero_streak[npc + item] = int(zero_streak.get(npc + item, 0)) + 1
					else:
						zero_streak[npc + item] = 0
		var worst := 0
		for key in zero_streak:
			worst = maxi(worst, int(zero_streak[key]))
		_check("long run seed %d: no stock above max, produced goods not empty at the end" % seed_value, not over and worst < 40)
	# Zähler zählen erst ab Annahme
	var q := WorldState.new()
	q.set_initial_relations(c.rules.get("relations", {}))
	q.add_event("loot", "p1", "", "", -1, {"coins": 3, "reason": "kill"})
	c.quests["t_kills"] = {"giver": "bram", "goals": [{"type": "kills", "count": 1}], "reward": []}
	QuestRules.accept(q, "p1", "t_kills")
	_check("counter: a kill before accepting does not count", not QuestRules._all(q, c.quests["t_kills"]["goals"], "p1", int(q.quests["p1"]["t_kills"]["since_seq"])))
	c.quests.erase("t_kills")
	# Belohnung kommt aus der Kasse
	var rich := WorldState.new()
	rich.set_initial_relations(c.rules.get("relations", {}))
	rich.encounters = {"mira": {"p1": {"count": 1, "last_tick": 0, "last_said": []}}, "bram": {"p1": {"count": 1, "last_tick": 0, "last_said": []}}}
	QuestRules.accept(rich, "p1", "know_valley")
	Economy.pay(rich, c, "elda", 38)
	QuestRules.update_all(rich, c)
	_check("reward: paid by the giver's cash box, capped by what is in it", TradeRules.coins(rich, c, "p1") == 10 + 2 and Economy.purse(rich, c, "elda") == 0)
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
