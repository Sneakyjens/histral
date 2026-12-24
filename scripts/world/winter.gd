class_name Winter
extends RefCounted
## Ein Winter: Das Dorf legt gemeinsam einen Vorrat an, drei Nächte zehren davon, der Ausgang bleibt für immer.
## Die Winteruhr zählt nur Takte, in denen jemand im Tal ist. Regeln: docs/berichte/e1-winter.md, Zahlen: data/world/winter.json
## Zustand: WorldState.winter, leer = noch kein Winter:
##   started, ended   Welttakt (-1 = läuft noch)
##   clock            Winteruhr in Takten
##   counted          Person -> Takte in Folge abwesend (wer bei der Ankündigung da war)
##   people           Personen, nach denen gerechnet wird; sinkt höchstens
##   have             Ware -> Anzahl im Vorrat
##   names            Helfer in Reihenfolge der ersten Gabe, ohne Mengen
##   gave             Person -> Stücke (bleibt auf dem Server privat, siehe StateSync)
##   nights           [{held, lacked}] je überstandener oder kalter Nacht
##   outcome          "", "kept" oder "burned"

const NONE := ""
const PREPARE := "prepare"
const NIGHTS := "nights"
const OVER := "over"
const KEPT := "kept"
const BURNED := "burned"


## Ankündigung, von Hand durch den Entwickler. Es zählt, wer jetzt im Tal ist.
static func start(state: WorldState, content: WorldContent, present: Array) -> bool:
	if not state.winter.is_empty() or present.is_empty():
		return false
	var counted := {}
	for who: String in present:
		counted[who] = 0
	state.winter = {
		"started": state.tick, "ended": -1, "clock": 0, "counted": counted, "people": 0,
		"have": {}, "names": [], "gave": {}, "nights": [], "outcome": "",
	}
	state.winter["people"] = _people(state, content)
	_news(state, content, "announced")
	return true


static func phase(state: WorldState, content: WorldContent) -> String:
	if state.winter.is_empty():
		return NONE
	if not str(state.winter["outcome"]).is_empty():
		return OVER
	return PREPARE if int(state.winter["clock"]) < _prepare_ticks(content) else NIGHTS


static func in_reach(content: WorldContent, pos: Vector3) -> bool:
	return pos.is_finite() and absf(pos.y) < 3.0 and Vector2(pos.x, pos.z).distance_to(place(content)) <= float(content.winter["reach"])


static func place(content: WorldContent) -> Vector2:
	return Vector2(content.winter["place"][0], content.winter["place"][1])


## Was "people" Personen für "nights" Nächte brauchen: Ware -> Anzahl
static func needs(content: WorldContent, people: int, nights: int) -> Dictionary:
	var all := {}
	for item: String in content.winter["per_night"]:
		all[item] = int(content.winter["per_night"][item]) * people * nights
	all["blanket"] = ceili(float(people) / float(content.winter["people_per_blanket"]))
	return all


## Was für die übrigen Nächte noch fehlt; leer = genug oder kein Winter
static func missing(state: WorldState, content: WorldContent) -> Dictionary:
	var open := {}
	if not phase(state, content) in [PREPARE, NIGHTS]:
		return open
	var left := int(content.winter["nights"]) - (state.winter["nights"] as Array).size()
	var all := needs(content, int(state.winter["people"]), left)
	for item: String in all:
		var short := int(all[item]) - int(state.winter["have"].get(item, 0))
		if short > 0:
			open[item] = short
	return open


## Was diese Person als Nächstes hineinlegen kann; leer = nichts Passendes dabei
static func next_item(state: WorldState, content: WorldContent, who: String) -> String:
	for item: String in missing(state, content):
		if TradeRules.count(state, content, who, item) > 0:
			return item
	return ""


## Ein Stück hineinlegen. Ohne "item" das nächste passende. Erst prüfen, dann ändern.
static func give(state: WorldState, content: WorldContent, who: String, pos: Vector3, display_name: String, item := "") -> bool:
	if not in_reach(content, pos):
		return false
	if item.is_empty():
		item = next_item(state, content, who)
	if not missing(state, content).has(item) or TradeRules.count(state, content, who, item) < 1:
		return false
	var bag: Dictionary = TradeRules.wallet(state, content, who)["items"]
	bag[item] = int(bag[item]) - 1
	if bag[item] == 0:
		bag.erase(item)
	var now := state.winter
	now["have"][item] = int(now["have"].get(item, 0)) + 1
	if not now["gave"].has(who):
		now["names"].append(display_name if not display_name.is_empty() else "A traveller")
	now["gave"][who] = int(now["gave"].get(who, 0)) + 1
	state.add_event("winter_gift", who, "winter", "", -1, {"item": item, "quantity": 1})
	return true


## Ein Takt. "present" = wer gerade im Tal ist; ohne jemanden steht die Uhr.
static func tick(state: WorldState, content: WorldContent, present: Array) -> void:
	if present.is_empty() or not phase(state, content) in [PREPARE, NIGHTS]:
		return
	var now := state.winter
	now["clock"] = int(now["clock"]) + 1
	_note_absence(state, content, present)
	var into := int(now["clock"]) - _prepare_ticks(content)
	if into == 0:
		_news(state, content, "begun")
	elif into > 0 and into % _day(content) == 0:
		_end_night(state, content)


## Wer länger als einen Spieltag am Stück fehlt, zählt nicht mehr. Der Bedarf steigt nie wieder.
static func _note_absence(state: WorldState, content: WorldContent, present: Array) -> void:
	var counted: Dictionary = state.winter["counted"]
	for who: String in counted.keys():
		counted[who] = 0 if who in present else int(counted[who]) + 1
		if counted[who] > int(content.winter["away_days"]) * _day(content):
			counted.erase(who)
	state.winter["people"] = mini(int(state.winter["people"]), _people(state, content))


## Mindestens eine Person, denn die Uhr läuft nur, wenn jemand da ist
static func _people(state: WorldState, content: WorldContent) -> int:
	return clampi((state.winter["counted"] as Dictionary).size(), 1, int(content.winter["most_people"]))


## Abgerechnet wird am Morgen, so hilft jedes Stück bis zuletzt. Auch eine kalte Nacht verbraucht, was da ist.
static func _end_night(state: WorldState, content: WorldContent) -> void:
	var now := state.winter
	var have: Dictionary = now["have"]
	var lacked := []
	var tonight := needs(content, int(now["people"]), 1)
	for item: String in tonight:
		if int(have.get(item, 0)) < int(tonight[item]):
			lacked.append(item)
		if content.winter["per_night"].has(item):
			have[item] = maxi(0, int(have.get(item, 0)) - int(tonight[item]))
	var nights: Array = now["nights"]
	nights.append({"held": lacked.is_empty(), "lacked": lacked})
	var goods: Array = lacked.map(func(item: String) -> String: return content.winter["goods"][item])
	_news(state, content, "held" if lacked.is_empty() else "cold", {
		"night": content.winter["night_names"][nights.size() - 1],
		"were": "were" if lacked == ["blanket"] else "was",
		"goods": goods[0] if goods.size() == 1 else ", ".join(goods.slice(0, -1)) + " and " + goods[-1] if goods.size() > 1 else "",
	})
	if nights.size() >= int(content.winter["nights"]):
		_finish(state, content)


static func _finish(state: WorldState, content: WorldContent) -> void:
	var now := state.winter
	var held: int = now["nights"].filter(func(night: Dictionary) -> bool: return night["held"]).size()
	now["outcome"] = KEPT if held >= int(content.winter["nights_to_hold"]) else BURNED
	now["ended"] = state.tick
	if now["outcome"] == KEPT:
		for who: String in now["gave"]:
			if int(now["gave"][who]) >= int(content.winter["thanks_from"]):
				for npc: String in content.people_of(WorldContent.HOME):
					state.set_relation(npc, who, "regard", state.relation(npc, who, "regard") + int(content.winter["thanks"]))
	else:
		var price: Dictionary = content.winter["hard"]
		Economy.take(state, content, price["npc"], price["item"], Economy.stock(state, content, price["npc"], price["item"]))
		Economy.pay(state, content, price["npc"], int(price["coins"]))
	_news(state, content, now["outcome"])


static func _news(state: WorldState, content: WorldContent, key: String, values := {}) -> void:
	state.add_event("winter", "", "winter", "", -1, {"phase": key, "text": str(content.winter["news"][key]).format(values)})


static func _day(content: WorldContent) -> int:
	return int(content.rules.get("day_ticks", 36))


static func _prepare_ticks(content: WorldContent) -> int:
	return int(content.winter["prepare_days"]) * _day(content)


## Aus einem Spielstand. Fehlt etwas oder passt die Form nicht, gilt: kein Winter.
static func restore(data: Variant) -> Dictionary:
	if not data is Dictionary:
		return {}
	var shape := {"started": TYPE_INT, "ended": TYPE_INT, "clock": TYPE_INT, "people": TYPE_INT, "counted": TYPE_DICTIONARY, "have": TYPE_DICTIONARY, "gave": TYPE_DICTIONARY, "names": TYPE_ARRAY, "nights": TYPE_ARRAY, "outcome": TYPE_STRING}
	for key: String in shape:
		if typeof(data.get(key)) != shape[key]:
			return {}
	return data
