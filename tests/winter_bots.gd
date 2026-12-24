extends RefCounted
## Spielt einen ganzen Winter mit Bots nach, ohne Bild und ohne Modell. Alles läuft über die echten Regeln:
## Sammeln, Handel, Weben, Backen, Vorräte, Krankheiten, Eldas Backofen. Wege und Handgriffe kosten Zeit.
## Bewusst vorsichtig: kein Wolf, kein Feilschen, jeder nur mit Startmünzen.
## Ohne "team" wirtschaftet jeder für sich, mit "team" legen alle zusammen, wenn das eigene Geld nicht reicht.
## Mit "crafty" verkaufen sie eine gewebte Decke, solange das Geld für das fehlende Brot nicht reicht.

const Bakery := preload("res://scripts/world/bakery.gd")
const PLACES := {"elda": Vector2(2.8, 1.2), "mira": Vector2(-5.38, -1.8), "bram": Vector2(8.18, -5.0), "Inn": Vector2(-4.4, -4.9), "Herbs": Vector2(6.4, 1.2)}
const SPEED := 3.0  # m/s, Trab ist 3,7
const DETOUR := 1.25
const TALK := 20.0  # Sekunden für einen Handel im Gespräch
const WORK := 6.0
const GIVE := 2.0
const TRIP := 4  # Bündel je Gang in den Wald

var state: WorldState
var c: WorldContent
var bots: Array[Dictionary] = []  # {id, pos, at, job}
var rest := 0.0  # Pause nach jeder Arbeit, als Vielfaches ihrer Dauer
var team := false
var crafty := false
var _trip_at := -1


## Liefert {outcome, held, ready (Minuten bis zum vollen Vorrat, -1 = nie), sold (verdiente Münzen)}
func play(seed_value: int, count: int, rest_factor := 0.0, together := false, sells_blankets := false) -> Dictionary:
	c = World.content
	rest = rest_factor
	team = together
	crafty = sells_blankets
	state = WorldState.new()
	state.seed = seed_value
	state.set_initial_relations(c.rules["relations"])
	Ecology.ensure(state, int(c.rules["day_ticks"]))
	WorldEvents.opening(state, c)
	WorldEvents.harvest(state, c, -1)
	World.state = state
	bots.clear()
	for i in count:
		var id := "c_%020d" % i
		World.character_joined(id, "Bot %d" % i)
		bots.append({"id": id, "pos": Vector2(0.5 * i, 2.0), "at": 0.0, "job": {}})
	var ids := bots.map(func(b: Dictionary) -> String: return b["id"])
	Winter.start(state, c, ids)
	var ready := -1.0
	var now := 0.0
	while Winter.phase(state, c) != Winter.OVER:
		now += float(c.rules["tick_seconds"])
		for bot in bots:
			while bot["at"] < now:
				_perform(bot)
				_choose(bot)
		if ready < 0.0 and Winter.missing(state, c).is_empty():
			ready = now / 60.0
		RumorSpread.tick(state, c)
		_bakery()
		Winter.tick(state, c, ids)
	var sold := 0
	for event: Dictionary in state.events:
		if event["type"] == "trade" and event["data"]["deal"] == "sell":
			sold += int(event["data"]["coins"])
	return {"outcome": state.winter["outcome"], "held": state.winter["nights"].filter(func(n: Dictionary) -> bool: return n["held"]).size(), "ready": ready, "sold": sold}


# --- Was als Nächstes? ---

func _choose(bot: Dictionary) -> void:
	var who: String = bot["id"]
	var open := Winter.missing(state, c)
	var wood_left := int(open.get("wood", 0)) - _in_bags("wood")
	var mine := _count(who, "wood")
	if wood_left > 0 and mine < TRIP and _gather(bot):
		return
	if crafty and TradeRules.coins(state, c, who) < 2 * (int(open.get("bread", 0)) - _in_bags("bread") - _in_bags("grain")):
		for npc: String in ["elda", "bram"]:
			if TradeRules.can_sell(state, c, who, npc, "blanket", 1):
				return _go(bot, PLACES[npc], TALK, {"do": "sell", "npc": npc, "item": "blanket", "quantity": 1})
	if not Winter.next_item(state, c, who).is_empty():
		return _go(bot, Winter.place(c), GIVE, {"do": "give"})
	if _is_weaver(who, int(open.get("blanket", 0)) - _in_bags("blanket")):
		var short := Skills.effect(state, c, who, "weaving", "blanket_wool") - _count(who, "wool")
		if short <= 0:
			return _go(bot, PLACES["Herbs"], WORK, {"do": "work", "station": "Herbs", "task": "blanket"})
		return _buy_or_earn(bot, "mira", "wool", short)
	if _count(who, "grain") > 0:
		return _go(bot, PLACES["Inn"], WORK, {"do": "work", "station": "Inn"})
	var bread_left := int(open.get("bread", 0)) - _in_bags("bread") - _in_bags("grain")
	if bread_left > 0:
		if Economy.stock(state, c, "bram", "grain") > 0 and not Economy.is_ill(state, "bram"):
			return _buy_or_earn(bot, "bram", "grain", bread_left)
		return _buy_or_earn(bot, "elda", "bread", bread_left)
	if team and bot != bots[0] and not open.is_empty() and TradeRules.coins(state, c, who) > 0:
		return _go(bot, bots[0]["pos"], TALK, {"do": "share", "item": "coins", "quantity": TradeRules.coins(state, c, who)})
	_wait(bot)


func _buy_or_earn(bot: Dictionary, npc: String, item: String, wanted: int) -> void:
	var amount := mini(mini(wanted, TradeRules.coins(state, c, bot["id"]) / TradeRules.shop_price(state, c, npc, item)), 10)
	if amount > 0:
		amount = mini(amount, Economy.stock(state, c, npc, item))
		if amount < 1 or Economy.is_ill(state, npc):
			return _wait(bot)
		return _go(bot, PLACES[npc], TALK, {"do": "buy", "npc": npc, "item": item, "quantity": amount})
	# Zu arm: Der Erste kauft für alle ein
	if team and bot != bots[0]:
		for goods: String in ["coins", "wool"]:
			var spare := TradeRules.coins(state, c, bot["id"]) if goods == "coins" else _count(bot["id"], goods)
			if spare > 0:
				return _go(bot, bots[0]["pos"], TALK, {"do": "share", "item": goods, "quantity": spare})
	# Brennholz sammeln und an Elda verkaufen
	var wood := _count(bot["id"], "wood")
	var room := mini(Economy.room_for(state, c, "elda", "wood"), Economy.purse(state, c, "elda"))
	if wood < mini(TRIP, room) and _gather(bot):
		return
	if wood > 0 and room > 0 and not Economy.is_ill(state, "elda"):
		return _go(bot, PLACES["elda"], TALK, {"do": "sell", "npc": "elda", "item": "wood", "quantity": mini(wood, room)})
	_wait(bot)


## Wer schon Wolle hat, webt zu Ende; sonst die Ersten der Reihe. So wird nicht zu viel Wolle gekauft.
func _is_weaver(who: String, blankets: int) -> bool:
	if blankets <= 0:
		return false
	var order := bots.map(func(b: Dictionary) -> String: return b["id"])
	order.sort_custom(func(a: String, b: String) -> bool: return a < b if _count(a, "wool") == _count(b, "wool") else _count(a, "wool") > _count(b, "wool"))
	return order.find(who) < blankets


func _gather(bot: Dictionary) -> bool:
	var taken := bots.map(func(b: Dictionary) -> int: return int(b["job"].get("tree", -1)))
	var best := {}
	var nearest := INF
	for tree: Dictionary in state.flora:
		if not World.Firewood.ready_tree(state, tree, int(c.rules["day_ticks"])) or int(tree["id"]) in taken:
			continue
		var far: float = World.Firewood.spot(tree).distance_to(bot["pos"])
		if far < nearest:
			nearest = far
			best = tree
	if best.is_empty():
		return false
	_go(bot, World.Firewood.spot(best), GIVE, {"do": "gather", "tree": int(best["id"])})
	return true


func _go(bot: Dictionary, to: Vector2, handling: float, job: Dictionary) -> void:
	var takes: float = bot["pos"].distance_to(to) * DETOUR / SPEED + handling
	bot["pos"] = to
	bot["job"] = job
	bot["at"] += takes * (1.0 + rest)


func _wait(bot: Dictionary) -> void:
	bot["job"] = {}
	bot["at"] += 10.0


# --- Tun, über dieselben Eingänge wie im Spiel ---

func _perform(bot: Dictionary) -> void:
	var job: Dictionary = bot["job"]
	var who: String = bot["id"]
	bot["job"] = {}
	match job.get("do", ""):
		"gather":
			World.Firewood.gather(state, c, who, _ground(bot["pos"]), job["tree"])
		"buy", "sell":
			World.trade(who, job["npc"], job["do"], job["item"], job["quantity"])
		"share":
			World.give(who, bots[0]["id"], job["item"], job["quantity"])
		"work":
			World.apply(who, {"cmd": "work", "station": job["station"], "task": job.get("task", "")})
		"give":
			while Winter.give(state, c, who, _ground(bot["pos"]), "Bot"):
				bot["at"] += GIVE


## Elda und Bram wie im Spiel, wenn kein Modell antwortet
func _bakery() -> void:
	var trip: Dictionary = state.facts.get("bakery:trip", {})
	if not trip.is_empty():
		if _trip_at < 0 or _trip_at > state.tick:
			_trip_at = state.tick
		if (state.tick - _trip_at) >= 3:
			_trip_at = state.tick
			Bakery.arrive(state, c, "mill" if trip["phase"] == "out" else "inn")
		return
	_trip_at = -1
	var options := Bakery.choices(state, c)
	if not options.is_empty():
		Bakery.decide(state, c, options[0] if Economy.stock(state, c, "elda", "bread") <= 4 else "save")


func _count(who: String, item: String) -> int:
	return TradeRules.count(state, c, who, item)


func _in_bags(item: String) -> int:
	return bots.reduce(func(sum: int, b: Dictionary) -> int: return sum + _count(b["id"], item), 0)


func _ground(at: Vector2) -> Vector3:
	return Vector3(at.x, Terrain3D.height(at.x, at.y, state), at.y)
