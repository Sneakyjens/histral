class_name WorldContent
extends RefCounted
## Unveränderliche Daten der Welt: NPC-Profile, Behauptungsarten, Regeln, Texte.

const NPC_DIR := "res://data/npcs"

var npcs: Dictionary = {}  # id -> Profil aus der JSON-Datei
var predicates: Dictionary = {}
var rules: Dictionary = {}
var texts: Dictionary = {}
var quests: Dictionary = {}
var items: Dictionary = {}
var situations: Dictionary = {}
var skills: Dictionary = {}
var projects: Dictionary = {}
var road: Dictionary = {}
var winter: Dictionary = {}


static func load_default() -> WorldContent:
	var content := WorldContent.new()
	content.predicates = _read("res://data/world/predicates.json")
	content.rules = _read("res://data/world/rules.json")
	content.texts = _read("res://data/world/texts.json")
	content.quests = _read("res://data/world/quests.json")
	content.items = _read("res://data/world/items.json")
	content.situations = _read("res://data/world/situations.json")
	content.skills = _read("res://data/world/skills.json")
	content.projects = _read("res://data/world/projects.json")
	content.road = _read("res://data/world/road.json")
	content.winter = _read("res://data/world/winter.json")
	for file_name in DirAccess.get_files_at(NPC_DIR):
		if file_name.ends_with(".json"):
			var profile := _read("%s/%s" % [NPC_DIR, file_name])
			content.npcs[str(profile.get("id", file_name.get_basename()))] = profile
	return content


const HOME := "village"


func village_of(id: String) -> String:
	return str(npcs.get(id, {}).get("village", HOME))


func people_of(village: String) -> Array:
	return npcs.keys().filter(func(id: String) -> bool: return village_of(id) == village)


func npc_name(id: String) -> String:
	return str(npcs.get(id, {}).get("name", id))


## Name und Aliase (Hörfehler der Spracherkennung), klein geschrieben.
func spoken_names(id: String) -> Array[String]:
	var names: Array[String] = [npc_name(id).to_lower()]
	for alias in npcs.get(id, {}).get("aliases", []):
		names.append(str(alias).to_lower())
	return names


func text(key: String, values: Dictionary = {}) -> String:
	return str(texts.get(key, key)).format(values)


## Eine von mehreren Formulierungen, ohne Zufall über "index" gewählt.
func variant(key: String, index: int, values: Dictionary = {}) -> String:
	var list: Array = texts.get(key, [])
	return "" if list.is_empty() else str(list[index % list.size()]).format(values)


## Satz zu einer Behauptung; "viewer" = wer zuhört (über sich selbst: "you ...").
func claim_text(claim: Dictionary, viewer := "") -> String:
	var predicate: Dictionary = predicates.get(claim["predicate"], {})
	var key := "negated_text" if claim["negated"] else "text"
	if claim["subject"] == viewer:
		key = "self_" + key
	return str(predicate.get(key, "")).format({"subject": npc_name(claim["subject"])})


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		push_error("WorldContent: cannot read " + path)
		return {}
	return parsed
