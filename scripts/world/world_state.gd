class_name WorldState
extends RefCounted
## Der veränderliche Zustand der Welt: nur Daten, speicherbar als JSON.
## Geändert wird er ausschließlich über WorldRules.

const FORMAT := "world.v2"
const LOADABLE := ["world.v1", "world.v2"]  # v1 kennt noch keine Begegnungen

var tick := 0
var seed := 1  # Würfel der Gerüchteküche: gleicher Seed, gleicher Verlauf
var events: Array = []  # nur anhängen, nie ändern
var claims: Dictionary = {}  # id -> {subject, predicate, negated, origin}
var knowledge: Dictionary = {}  # npc -> {claim_id -> {belief, heard_from, origin, event, told_to}}
var relations: Dictionary = {}  # npc -> {person -> {trust, regard}}
var player_names: Dictionary = {}  # npc -> {player_id -> name}
var encounters: Dictionary = {}  # npc -> {player_id -> {count, last_tick, last_said}}
var quests: Dictionary = {}  # player_id -> {quest_id -> {status, since, thanked, done_tick}}
var inventory: Dictionary = {}  # player_id -> {coins, items: {item -> Anzahl}}
var players: Dictionary = {}  # player_id -> {hp, pos} (Leben und Ort, nur lokaler Spielstand)
var roster: Dictionary = {}  # Charaktere von Gästen, auch abwesende: player_id -> {name, seen, hp, pos}
var facts: Dictionary = {}  # "subject:predicate" -> Wahrheit, die Ereignisse verändert haben (sonst gilt rules.json "truths")
var stocks: Dictionary = {}  # npc -> {item -> Anzahl} Vorrat der Läden
var purses: Dictionary = {}  # npc -> Münzen in der Kasse
var pressure: Dictionary = {}  # zone -> Druck 0..100 (z. B. Wölfe am Hof)
var situations: Dictionary = {}  # id -> {status, started, ended, points, subject, since_seq}
var sit_seq := 0  # bis hierher wurden Ereignisse für Lagen ausgewertet
var promises: Array = []  # [{player, npc, item, quantity, made, due, since_seq, status}]
var pact := {}
var landforms := {}
var projects: Dictionary = {}  # id -> {have, by, done, store} gemeinsame Vorhaben (Projects)
var winter: Dictionary = {}  # Uhr, Bedarf, Gaben, Nächte, Ausgang (Winter); leer = noch kein Winter
var flora: Array = []  # Bäume: [{id, sp, x, z, age}] (Ecology)
var flora_seq := 0  # letzte vergebene Baum-Kennung
var forage: Array = []  # Bodendecke je 8x8-m-Kachel, 0..100 (Ecology)
var hares: Array = []  # Hasen je Bodenkachel (Fauna)
var deer: Array = []  # Rehherden [{id, count, x, z}]
var wolves: Array = []  # Wölfe [{id, sex, age (Tage), hunger, temper, pack, x, z, bonds}]
var packs: Array = []  # Rudel [{id, leader, x, z, dx, dz, lit}]
var fauna_seq := 0  # letzte vergebene Tier-Kennung
var nature_log: Array = []  # letzte Natur-Ereignisse [{tick, text}]
var flora_rev := 0  # zählt Änderungen (nur für die Darstellung, nicht gespeichert)
var skill_cache := {}  # aus events gezählte Fertigkeiten (Skills, nicht gespeichert)


func add_event(type: String, actor: String, target: String, claim: String, cause := -1, data: Dictionary = {}) -> int:
	var seq := events.size()
	events.append({"seq": seq, "tick": tick, "type": type, "actor": actor, "target": target, "claim": claim, "cause": cause, "data": data})
	return seq


func relation(npc: String, person: String, key: String) -> int:
	return int(relations.get(npc, {}).get(person, {}).get(key, 0))


func set_relation(npc: String, person: String, key: String, value: int) -> void:
	var of_npc: Dictionary = relations.get_or_add(npc, {})
	var entry: Dictionary = of_npc.get_or_add(person, {})
	entry[key] = clampi(value, -100, 100)


func player_name(npc: String, player_id: String) -> String:
	return str(player_names.get(npc, {}).get(player_id, ""))


## Startbeziehungen aus den Regel-Daten übernehmen (als ganze Zahlen).
func set_initial_relations(initial: Dictionary) -> void:
	relations = _ints(initial)


func to_dict() -> Dictionary:
	return {
		"format": FORMAT, "seed": seed, "tick": tick, "events": events, "claims": claims,
		"knowledge": knowledge, "relations": relations, "player_names": player_names,
		"encounters": encounters, "quests": quests, "inventory": inventory, "players": players, "roster": roster, "facts": facts,
		"stocks": stocks, "purses": purses, "pressure": pressure, "situations": situations, "sit_seq": sit_seq, "promises": promises, "pact": pact, "landforms": landforms, "projects": projects, "winter": winter, "flora": flora, "flora_seq": flora_seq, "forage": forage, "hares": hares, "deer": deer, "wolves": wolves, "packs": packs, "fauna_seq": fauna_seq, "nature_log": nature_log,
	}.duplicate(true)


static func from_dict(data: Dictionary) -> WorldState:
	var state := WorldState.new()
	if not data.get("format", "") in LOADABLE:
		return state
	var clean: Dictionary = _ints(data)
	# Die Koordinaten der Spieler sind Meter mit Nachkommastellen.
	clean["players"] = data.get("players", {}).duplicate(true)
	for id in clean["players"]:
		clean["players"][id]["hp"] = int(clean["players"][id].get("hp", 1))
	clean["roster"] = data.get("roster", {}).duplicate(true)
	for id in clean["roster"]:
		for key in ["seen", "hp"]:
			if clean["roster"][id].has(key):
				clean["roster"][id][key] = int(clean["roster"][id][key])
	state.tick = clean["tick"]
	state.seed = int(clean.get("seed", 1))
	state.events = clean["events"]
	state.claims = clean["claims"]
	state.knowledge = clean["knowledge"]
	state.relations = clean["relations"]
	state.player_names = clean["player_names"]
	state.encounters = clean.get("encounters", {})
	state.quests = clean.get("quests", {})
	state.inventory = clean.get("inventory", {})
	state.players = clean.get("players", {})
	state.roster = clean["roster"]
	state.facts = clean.get("facts", {})
	state.stocks = clean.get("stocks", {})
	state.purses = clean.get("purses", {})
	state.pressure = clean.get("pressure", {})
	state.situations = clean.get("situations", {})
	state.sit_seq = int(clean.get("sit_seq", 0))
	state.promises = clean.get("promises", [])
	var pact_data: Variant = clean.get("pact",{})
	if pact_data is Dictionary and pact_data.get("rule") is Dictionary and pact_data.get("seq") is int and pact_data.seq >= 0 and pact_data.seq < state.events.size() and state.events[pact_data.seq].type == "pact" and pact_data.get("uses") is int and pact_data.uses in range(4) and pact_data.get("next") is int and pact_data.get("until") is int:
		state.pact = pact_data
	state.landforms = preload("res://scripts/world/land_changes.gd").restore(clean.get("landforms",{}),state.tick)
	state.projects = clean.get("projects", {})
	state.winter = Winter.restore(clean.get("winter", {}))
	state.flora = clean.get("flora", [])
	state.flora_seq = int(clean.get("flora_seq", 0))
	state.forage = clean.get("forage", [])
	state.hares = clean.get("hares", [])
	state.deer = clean.get("deer", [])
	state.wolves = clean.get("wolves", [])
	state.packs = clean.get("packs", [])
	state.fauna_seq = int(clean.get("fauna_seq", 0))
	state.nature_log = clean.get("nature_log", [])
	state.flora_rev = 1
	return state


## JSON liest Zahlen als Float – zurück zu ganzen Zahlen.
static func _ints(value: Variant) -> Variant:
	if value is Dictionary:
		var fixed := {}
		for key in value:
			fixed[key] = _ints(value[key])
		return fixed
	if value is Array:
		return value.map(func(item: Variant) -> Variant: return _ints(item))
	if value is float:
		return int(value)
	return value
