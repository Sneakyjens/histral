extends Node
## Lagen: Druck, Beiträge mehrerer Spieler, Lösung, Ablauf mit Folgen, Cooldown, Speicherformat, Langlauf.
## godot --headless --path . --quit-after 3600 res://tests/situation_test.tscn

var _failures := 0
var c: WorldContent


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _fresh(seed_value := 1) -> WorldState:
	var s := WorldState.new()
	s.seed = seed_value
	s.set_initial_relations(c.rules.get("relations", {}))
	# drei Wölfe in Hofnähe (Druck kommt aus der Natur)
	for i in 3:
		s.wolves.append({"id": i + 1, "sex": i % 2, "age": 40, "hunger": 0, "temper": 50, "pack": 0, "x": 100 - i * 10, "z": -50 + i * 10, "bonds": {}})
	s.fauna_seq = 3
	return s


func _run(s: WorldState, ticks: int) -> void:
	for i in ticks:
		RumorSpread.tick(s, c)


func _kill(s: WorldState, who: String) -> void:
	s.add_event("loot", who, "", "", -1, {"coins": 3, "reason": "kill"})


func _news(s: WorldState) -> String:
	return "\n".join(SituationRules.news_lines(s, c))


func _ready() -> void:
	c = WorldContent.load_default()
	c.rules["event_chance_percent"] = 0  # nur die Lagen prüfen, keine Zufallskrankheit
	# 1. Ohne Hilfe: Druck steigt, Lage entsteht, läuft ab, Folge bleibt
	var a := _fresh()
	_run(a, 21)
	_check("pressure: rises to a trigger without players", a.situations.get("wolves_at_pasture", {}).get("status", "") == "active")
	_check("prompt: Bram mentions the wolves", SituationRules.prompt_text(a, c, "bram").contains("wolf pack"))
	_check("tracker: the situation is listed", SituationRules.tracker_lines(a, c).size() == 1)
	var wool_before := Economy.stock(a, c, "mira", "wool")
	_run(a, 25)
	_check("expire: the pack gets among the sheep", a.situations["wolves_at_pasture"]["status"] == "expired" and Economy.stock(a, c, "mira", "wool") < wool_before)
	_check("expire: pressure is set back, not to zero", a.pressure["farm"] > 30)
	_check("expire: the news says what happened", _news(a).contains("got among the sheep"))
	_check("expire: Mira's prompt carries the aftermath", SituationRules.prompt_text(a, c, "mira").contains("less wool"))
	# 2. Zwei Spieler lösen sie gemeinsam
	var b := _fresh()
	_run(b, 21)
	b.player_names["bram"] = {"p1": "Tom", "p2": "Ann"}
	for i in 2:
		_kill(b, "p1")
	_kill(b, "p2")
	_kill(b, "p2")
	b.inventory["p1"] = {"coins": 0, "items": {}}
	b.inventory["p2"] = {"coins": 0, "items": {}}
	var bram_purse := Economy.purse(b, c, "bram")
	_run(b, 1)
	var inst: Dictionary = b.situations["wolves_at_pasture"]
	_check("resolve: shared kills lower the pressure and end it once", inst["status"] == "resolved" and int(inst["points"]["p1"]) == 2 and int(inst["points"]["p2"]) == 2)
	_check("resolve: payment came from Bram's purse and is split", Economy.purse(b, c, "bram") < bram_purse and TradeRules.coins(b, c, "p1") > 0 and TradeRules.coins(b, c, "p1") == TradeRules.coins(b, c, "p2"))
	_check("resolve: helpers are thanked", b.relation("bram", "p1", "regard") >= 10 and b.relation("bram", "p2", "regard") >= 10)
	_check("resolve: news names both helpers", _news(b).contains("Ann, Tom") or _news(b).contains("Tom, Ann"))
	var started_again := false
	_run(b, 5)
	started_again = b.situations["wolves_at_pasture"]["status"] == "active"
	_check("cooldown: it does not restart right away", not started_again)
	# Beitragsgrenze
	var cap := _fresh()
	_run(cap, 21)
	for i in 12:
		_kill(cap, "p1")
	_run(cap, 1)
	_check("cap: points per player are limited", int(cap.situations["wolves_at_pasture"]["points"]["p1"]) <= int(c.situations["cap_points"]))
	# Mehr Spieler, schnellerer Druck
	var many := _fresh()
	many.players = {"p1": {}, "p2": {}, "p3": {}}
	var solo := _fresh()
	_run(many, 10)
	_run(solo, 10)
	_check("scaling: more players raise the pressure faster", many.pressure["farm"] > solo.pressure["farm"])
	# 3. Krankheit
	var ill := _fresh()
	ill.facts["mira:is_ill"] = true
	ill.facts["mira:since"] = 0
	ill.inventory["p1"] = {"coins": 0, "items": {"herbs": 1}}
	_run(ill, 1)
	_check("illness: starts with a bound subject", ill.situations["illness_in_valley"]["bind"]["subject"] == "mira")
	_check("illness: Mira says she is ill", SituationRules.prompt_text(ill, c, "mira").contains("You are ill"))
	var result := TradeRules.gift(ill, c, "p1", "mira", "herbs", 1)
	_check("illness: herbs are accepted", result["ok"])
	_run(ill, 1)
	_check("illness: herbs count as a contribution", int(ill.situations["illness_in_valley"]["points"].get("p1", 0)) == 1)
	ill.facts["mira:is_ill"] = false
	_run(ill, 1)
	_check("illness: cure ends it, helper is thanked", ill.situations["illness_in_valley"]["status"] == "resolved" and ill.relation("mira", "p1", "regard") >= 15 and _news(ill).contains("nursed Mira"))
	# 4. Brot
	var bread := _fresh()
	bread.stocks = {}
	Economy.stock(bread, c, "elda", "bread")
	bread.stocks["elda"]["bread"] = 0
	bread.stocks["elda"]["grain"] = 0
	_run(bread, 1)
	_check("bread: a shortage starts the situation", bread.situations.get("bread_runs_out", {}).get("status", "") == "active")
	bread.inventory["p1"] = {"coins": 0, "items": {"grain": 6}}
	_check("bread: selling grain to Elda works", TradeRules.sell(bread, c, "p1", "elda", "grain", 6)["ok"])
	_run(bread, 14)
	_check("bread: Elda bakes again and the situation ends", bread.situations["bread_runs_out"]["status"] == "resolved" and int(bread.situations["bread_runs_out"]["points"].get("p1", 0)) == 1)
	# 5. Streit
	var feud := _fresh()
	feud.set_relation("mira", "bram", "regard", -30)
	_run(feud, 1)
	_check("feud: strong resentment starts it", feud.situations.get("feud_between_neighbours", {}).get("bind", {}) == {"a": "mira", "b": "bram"})
	_check("feud: both sides know about it", SituationRules.prompt_text(feud, c, "bram").contains("turned cold"))
	feud.set_relation("mira", "bram", "regard", 0)
	_run(feud, 1)
	_check("feud: made up", feud.situations["feud_between_neighbours"]["status"] == "resolved")
	var feud2 := _fresh()
	feud2.set_relation("mira", "bram", "regard", -30)
	_run(feud2, 40)
	_check("feud: unresolved it hardens", feud2.situations["feud_between_neighbours"]["status"] == "expired" and feud2.relation("mira", "bram", "regard") < -30)
	# Speicherformat
	var saved := WorldState.from_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	_check("save: situations, pressure and scan position survive", saved.situations == b.situations and saved.pressure == b.pressure and saved.sit_seq == b.sit_seq)
	# Langlauf: mehrere Seeds, jede Lage mit Spuren in der Chronik
	for seed_value in [1, 7, 42]:
		var long := _fresh(seed_value)
		c.rules["event_chance_percent"] = 12
		_run(long, 400)
		c.rules["event_chance_percent"] = 0
		var kinds := {}
		for ev: Dictionary in long.events:
			if ev["type"] == "situation":
				kinds[ev["data"]["id"]] = true
		_check("long run seed %d: at least 2 kinds of situations arose, all with news" % seed_value, kinds.size() >= 2 and not SituationRules.news_lines(long, c).is_empty())
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
