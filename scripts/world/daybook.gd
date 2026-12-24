class_name Daybook
extends RefCounted
## Was heute für alle gilt: Himmel, Tagewerk, wer was herstellt. Kommt nur aus dem Weltzustand und
## kennt keinen Spieler, damit jeder dieselbe Auskunft bekommt. Das Modell formuliert sie nur.

const PATH := "res://data/world/daybook.json"
const S_WIND := 951
static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func hour(content: WorldContent, tick: int) -> float:
	return fmod(_hours(content, tick), 24.0)


## Kalendertag. Das Spiel beginnt um 9 Uhr, der Tag wechselt um Mitternacht.
static func day(content: WorldContent, tick: int) -> int:
	return int(_hours(content, tick) / 24.0)


static func _hours(content: WorldContent, tick: int) -> float:
	return 9.0 + tick * 24.0 / float(content.rules.get("day_ticks", 36))


static func text(state: WorldState, content: WorldContent, npc: String, player_text := "") -> String:
	var parts := PackedStringArray([_sky(state, content)])
	var book := data()
	parts.append(_work(state, content, npc))
	if not Economy.is_ill(state, npc):
		parts.append(str(book["settled"].get(npc, "")))
	parts.append(str(book["trade"].get(content.village_of(npc), "")))
	parts.append(_view(state, content, npc, player_text))
	return " ".join(Array(parts).filter(func(part: String) -> bool: return not part.is_empty()))


static func _sky(state: WorldState, content: WorldContent) -> String:
	var now := hour(content, state.tick)
	var part := "night" if now < 5.0 or now >= 21.0 else ("morning" if now < 12.0 else ("afternoon" if now < 18.0 else "evening"))
	var winds: Array = data()["wind"]
	return "It is %s. %s %s" % [part, data()["sky"], winds[Dice.below(winds.size(), state.seed, day(content, state.tick), S_WIND, 0)]]


static func _work(state: WorldState, content: WorldContent, npc: String) -> String:
	var parts := PackedStringArray()
	for lines: Dictionary in data()["work"].get(npc, []):
		parts.append(_craft(state, content, npc, lines))
	if npc == str(content.road.get("traveller", "")):
		parts.append(_trip(state, content, npc))
	return " ".join(parts).strip_edges()


static func _craft(state: WorldState, content: WorldContent, npc: String, lines: Dictionary) -> String:
	var item: String = lines["item"]
	var left := Economy.stock(state, content, npc, item)
	if _made_today(state, content, npc, item, left):
		return "%s %s" % [lines["made"], lines["left"] if left > 0 else lines["gone"]]
	if Economy.is_ill(state, npc):
		return lines["ill"]
	if left >= Economy.stock_max(content, npc, item):
		return lines["full"]
	var needs: Dictionary = content.items["shops"][npc]["stock"][item].get("needs", {})
	for input: String in needs:
		if Economy.stock(state, content, npc, input) < int(needs[input]):
			return lines["lacking"]
	return lines["idle"]


## War Tess heute schon im Dorf?
static func _trip(state: WorldState, content: WorldContent, npc: String) -> String:
	var phase := str(Road.trip(state).get("phase", ""))
	if phase.is_empty():
		phase = "home" if int(state.facts.get(Road.DAY, -1)) == Road.day(state, content) else ("ill" if Economy.is_ill(state, npc) else "wait")
	return data()["trip"][phase]


## Am allerersten Tag stammt der Vorrat von diesem Morgen
static func _made_today(state: WorldState, content: WorldContent, npc: String, item: String, left: int) -> bool:
	var today := day(content, state.tick)
	var made: Dictionary = state.facts.get("made", {}).get(npc, {})
	if made.has(item):
		return day(content, int(made[item])) == today
	return today == 0 and left > 0


## Feste Meinung über Nachbarn, nur wenn nach ihnen gefragt wird. Geglaubtes Gerede geht vor.
static func _view(state: WorldState, content: WorldContent, npc: String, player_text: String) -> String:
	var words := TradeParser.words_of(player_text)
	var known: Dictionary = state.knowledge.get(npc, {})
	var views := PackedStringArray()
	for other: String in data()["views"].get(npc, {}):
		if not content.spoken_names(other).any(func(name_: String) -> bool: return name_.to_lower() in words):
			continue
		var talked_about := known.keys().any(func(claim: String) -> bool: return not known[claim].get("superseded", false) and state.claims[claim]["subject"] == other and int(known[claim]["belief"]) >= WorldRules.BELIEVED)
		if not talked_about:
			views.append(str(data()["views"][npc][other]))
	return " ".join(views)
