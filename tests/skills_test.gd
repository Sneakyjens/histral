extends Node
## Fertigkeiten, Ruf und Versorgen. godot --headless --path . --quit-after 3600 res://tests/skills_test.tscn

const A := "c_aaaaaaaaaaaaaaaaaaaa"
const B := "c_bbbbbbbbbbbbbbbbbbbb"
const Work := preload("res://scripts/world/fieldwork.gd")

var _failures := 0


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _ready() -> void:
	await get_tree().process_frame
	_growth()
	_crafts()
	_combat()
	_standing()
	_two_lives()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _level(who: String, skill: String) -> int:
	return Skills.level(World.state, World.content, who, skill)


func _bake(who: String) -> Dictionary:
	TradeRules.wallet(World.state, World.content, who)["items"]["grain"] = 1
	return World.apply(who, {"cmd": "work", "station": "Inn"})


func _growth() -> void:
	World.reset()
	var s := World.state
	_check("everyone starts untried", Skills.ORDER.all(func(k: String) -> bool: return _level(A, k) == 0))
	for i in 3:
		_bake(A)
	_check("three loaves make a beginner", _level(A, "baking") == 1 and _level(B, "baking") == 0)
	for i in 30:
		_bake(A)
	var most := 0
	for rule: Dictionary in World.content.skills["deeds"]:
		most = maxi(most, int(rule["xp"]))
	_check("no single deed makes a beginner", most < int(World.content.skills["levels"][0]))
	_check("one day teaches only so much", Skills.xp(s, World.content, A, "baking") == 60)
	s.tick += 36
	_bake(A)
	_check("the next day counts again", Skills.xp(s, World.content, A, "baking") == 70)
	var fails := World.apply(A, {"cmd": "work", "station": "Inn"})
	_check("failed work teaches nothing", not fails["ok"] and Skills.xp(s, World.content, A, "baking") == 70)
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check("skills survive saving", Skills.xp(copy, World.content, A, "baking") == 70)
	var sync := StateSync.new()
	sync.private_views = true
	sync.step(s, [A, B])
	var mine := WorldState.from_dict(StateSync.join(StateSync.split(s.to_dict(), [A, B], true)["common"], StateSync.split(s.to_dict(), [A, B], true)["own"][A]))
	var theirs := WorldState.from_dict(StateSync.join(StateSync.split(s.to_dict(), [A, B], true)["common"], StateSync.split(s.to_dict(), [A, B], true)["own"][B]))
	_check("on a server I see my own skills only", Skills.xp(mine, World.content, A, "baking") == 70 and Skills.xp(theirs, World.content, A, "baking") == 0)
	World.explore_positions({A: Vector3(3, 0, 5)})
	_check("the village is no discovery", Skills.xp(s, World.content, A, "exploring") == 0)
	for i in 3:
		World.explore_positions({A: Vector3(50, 0, 5), B: Vector3(INF, 0, 0)})
	_check("a new place counts once", Skills.xp(s, World.content, A, "exploring") == 6 and Skills.xp(s, World.content, B, "exploring") == 0)
	for skill in Skills.ORDER:
		for key: String in World.content.skills["skills"][skill]["effect"]:
			_check("%s %s covers all levels" % [skill, key], World.content.skills["skills"][skill]["effect"][key].size() == 6)


## Erfahrung einer Fertigkeit direkt als Taten eintragen
func _train(who: String, type: String, target: String, data: Dictionary, times: int) -> void:
	for i in times:
		World.state.tick += 36
		for j in 2:
			World.state.add_event(type, who, target, "", -1, data)


func _crafts() -> void:
	World.reset()
	var s := World.state
	var c := World.content
	_train(A, "work", "Inn", {}, 5)
	_check("practice brings an extra loaf now and then", _level(A, "baking") == 2)
	var got := 0
	for i in 10:
		var before := TradeRules.count(s, c, A, "bread")
		_bake(A)
		got += TradeRules.count(s, c, A, "bread") - before
	_check("two extra loaves in ten", got == 12)
	_check("Bram pays more for practised bread", TradeRules.sell_price(c, "bread", s, A) == 2 and TradeRules.sell_price(c, "bread", s, B) == 1)
	var paid := World.trade(A, "bram", "sell", "bread", 1)
	_check("and really hands it over", paid["ok"] and paid["cost"] == 2)
	var bag: Dictionary = TradeRules.wallet(s, c, B)["items"]
	bag["wool"] = 2
	_check("a beginner needs three balls", not Work.perform(s, c, B, "Herbs", "blanket", "")["ok"] and bag["wool"] == 2)
	bag["wool"] = 3
	_check("a blanket is woven", Work.perform(s, c, B, "Herbs", "blanket", "")["ok"] and bag == {"blanket": 1} and Skills.xp(s, c, B, "weaving") == 20)
	_check("not at the oven", not Work.perform(s, c, B, "Inn", "blanket", "")["ok"])
	_check("Elda buys it", World.trade(B, "elda", "sell", "blanket", 1)["ok"] and TradeRules.coins(s, c, B) == 24)
	_check("the wish is understood", TradeParser.parse(c, "I want to sell one blanket").get("item", "") == "blanket")
	s.tick = 36 * 40
	Economy.tick(s, c)
	_check("blankets wear out", Economy.stock(s, c, "elda", "blanket") == 0)
	_train(B, "work", "Herbs", {"task": "blanket"}, 5)
	bag = TradeRules.wallet(s, c, B)["items"]
	bag["wool"] = 2
	_check("practice saves wool", Work.perform(s, c, B, "Herbs", "blanket", "")["ok"] and not bag.has("wool"))


func _combat() -> void:
	World.reset()
	var s := World.state
	var c := World.content
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/combat.json"))
	config["spawns"] = []
	var sim := CombatSim.new(config)
	sim.set_player(A, Vector3(20, 0, 0), 0.0)
	sim.set_player(B, Vector3(22, 0, 0), 0.0)
	World.find_patient = func(who: String) -> String: return sim.patient_for(who, 4.0)
	World.tended.connect(func(_by: String, who: String, amount: int) -> void: sim.heal(who, amount))
	_check("no herbs, no help", World.apply(A, {"cmd": "tend"})["reason"] == "no_items")
	var bag: Dictionary = TradeRules.wallet(s, c, A)["items"]
	bag["herbs"] = 3
	_check("nobody hurt keeps the herbs", World.apply(A, {"cmd": "tend"})["reason"] == "nobody_hurt" and bag["herbs"] == 3)
	sim.players[A]["hp"] = 5
	sim.players[B]["hp"] = 10
	World.apply(A, {"cmd": "tend"})
	_check("others come first", sim.hp_of(B) == 30 and sim.hp_of(A) == 5 and bag["herbs"] == 2)
	sim.players[B]["pos"] = Vector3(30, 0, 0)
	World.apply(A, {"cmd": "tend"})
	_check("alone I tend myself", sim.hp_of(A) == 25 and sim.hp_of(B) == 30)
	_check("helping others teaches more", Skills.xp(s, c, A, "healing") == 17)
	World.find_patient = Callable()
	_check("a teaching fight gives strength", Skills.effect(s, c, A, "fighting", "damage") == 0)
	_train(A, "loot", "", {"reason": "kill"}, 2)
	_check("two days of wolves", _level(A, "fighting") == 2 and Skills.effect(s, c, A, "fighting", "damage") == 1 and Skills.effect(s, c, A, "fighting", "max_hp") == 3)
	# Beide schlagen zu: beide stehen am toten Wolf
	var id := sim.add_enemy("wolf", Vector3(20, 0, -1.5), {})
	sim.players[B]["pos"] = Vector3(20, 0, 0)
	sim.player_attack(A)
	sim.enemies[id]["pos"] = Vector3(20, 0, -1.5)
	sim.player_attack(B)
	_check("everyone who struck is remembered", sim.enemies[id]["struck_by"].size() == 2)
	# Wer die Hänge kennt, wird später bemerkt
	sim.players.erase(B)
	sim.enemies[id]["pos"] = Vector3(20, 0, -7)
	_check("wolves notice a stranger", sim._nearest_target(sim.enemies[id], 8.0) == A)
	sim.players[A]["notice"] = 0.7
	_check("but not a seasoned walker", sim._nearest_target(sim.enemies[id], 8.0).is_empty())


func _standing() -> void:
	World.reset()
	var s := World.state
	var c := World.content
	World.character_joined(A, "Anna")
	_check("a newcomer is a newcomer", Skills.standing_name(c, Skills.standing(s, c, A)) == "Newcomer")
	_check("no favours yet", TradeRules.haggle_discount(s, c, "bram", A) == 0)
	for npc in ["elda", "mira"]:
		s.set_relation(npc, A, "regard", 60)
		s.set_relation(npc, A, "trust", 60)
	_check("Bram trusts his neighbours’ word", TradeRules.haggle_discount(s, c, "bram", A) == 10 and "speak well" in NpcView.attitude_text(s, c, "bram", A))
	s.set_relation("bram", A, "regard", -50)
	_check("but not when he is angry himself", TradeRules.haggle_discount(s, c, "bram", A) == 0)
	_check("a good name shows", Skills.standing_name(c, 50) == "Good neighbour" and Skills.standing_name(c, -40) == "Unwelcome")
	_train(A, "work", "Inn", {}, 5)
	_check("Elda has seen the baking, Bram has not", "bakes good bread" in NpcView.attitude_text(s, c, "elda", A) and not "bakes good bread" in NpcView.attitude_text(s, c, "bram", A))
	_train(A, "work", "Inn", {}, 15)
	_check("an expert is known to all", _level(A, "baking") >= 4 and "bakes good bread" in NpcView.attitude_text(s, c, "bram", A))
	_check("no numbers in the prompt", RegEx.create_from_string("\\d").search(Skills.prompt_text(s, c, "elda", A)) == null)


## Abnahme von M4: zwei Stunden im Tal (360 Takte), zwei Lebensweisen, echte Handlungen und echte Vorräte
func _two_lives() -> void:
	World.reset()
	var s := World.state
	var c := World.content
	for i in 360:
		World.advance()
		# Anna sammelt zwei Bündel Holz am Tag als Zubrot
		if i % 18 == 0:
			var tree := World.Firewood.nearest(s, 36, Vector3.ZERO)
			var spot := World.Firewood.spot(tree)
			World.Firewood.gather(s, c, A, Vector3(spot.x, Terrain3D.height(spot.x, spot.y, s), spot.y), tree.id)
		World.trade(A, "elda", "sell", "wood", 1)
		# Anna backt und webt, was die Läden hergeben
		for deal: Array in [["mira", "wool", "Herbs", "blanket", Skills.effect(s, c, A, "weaving", "blanket_wool")], ["bram", "grain", "Inn", "", 1]]:
			if i % 6 != 0:
				continue
			if TradeRules.count(s, c, A, deal[1]) < deal[4]:
				World.trade(A, deal[0], "buy", deal[1], deal[4] - TradeRules.count(s, c, A, deal[1]))
			if deal[3] == "":
				World.apply(A, {"cmd": "work", "station": deal[2]})
			else:
				World.apply(A, {"cmd": "work", "station": deal[2], "task": deal[3]})
		for sale: Array in [["bram", "bread"], ["elda", "blanket"], ["bram", "blanket"]]:
			World.trade(A, sale[0], "sell", sale[1], 1)
		# Ben streift umher und stellt alle anderthalb Tage einen Wolf
		if i % 9 == 0:
			World.explore_positions({B: Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * (30.0 + i % 60)})
		if i % 54 == 53:
			World.reward_coins(B, 3, "kill")
	var levels := {}
	for who in [A, B]:
		levels[who] = Skills.ORDER.map(func(k: String) -> int: return _level(who, k))
	print("AFTER TWO HOURS  crafts %s (%d coins)   wilds %s (%d coins)   order %s" % [levels[A], TradeRules.coins(s, c, A), levels[B], TradeRules.coins(s, c, B), Skills.ORDER])
	_check("the crafter has a trade", maxi(levels[A][0], levels[A][1]) >= 3 and levels[A][2] == 0 and levels[A][4] <= 1)
	_check("the wanderer has another", levels[B][2] >= 2 and levels[B][4] >= 2 and levels[B][0] == 0 and levels[B][1] == 0)
	_check("nobody masters a skill in two hours", levels[A].max() < 5 and levels[B].max() < 5)
	_check("they feel different", Skills.effect(s, c, B, "fighting", "max_hp") > Skills.effect(s, c, A, "fighting", "max_hp") and NpcView.attitude_text(s, c, "elda", A) != NpcView.attitude_text(s, c, "elda", B))
	_check("crafting pays without breaking the shops", TradeRules.coins(s, c, A) >= 0 and TradeRules.coins(s, c, A) < 200)
