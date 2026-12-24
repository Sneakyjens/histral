class_name StateSync
extends RefCounted
## Überträgt den Weltzustand sparsam: einmal ganz, danach nur Änderungen.
## Es gibt einen gemeinsamen Teil für alle und je Spieler einen eigenen. Auf einem Server
## sieht niemand Beutel, Gespräche oder Geheimnisse anderer ("private_views").

## Taten von Spielern, die jeder im Tal sehen darf
const OPEN_DEEDS := ["gather", "survey"]

var private_views := false
var _common := {}
var _own := {}  # player_id -> eigener Teil, wie zuletzt gesendet


static func is_player(id: String) -> bool:
	return id == World.LOCAL_PLAYER_ID or id.begins_with("c_") or id.begins_with("peer_")


## Neuer Stand. Liefert, was sich seit dem letzten Aufruf geändert hat:
## {"common": Änderung, "own": {player_id: Änderung}}, leere Dictionaries = nichts.
func step(state: WorldState, ids: Array) -> Dictionary:
	var parts := split(state.to_dict(), ids, private_views)
	var common := diff(_common, parts["common"])
	_common = parts["common"]
	var own := {}
	for id: String in ids:
		own[id] = diff(_own.get(id, {}), parts["own"][id])
	_own = parts["own"]
	return {"common": common, "own": own}


## Alles, was ein neuer Spieler braucht (Stand des letzten step).
func full(id: String) -> Dictionary:
	return {"common": diff({}, _common), "own": diff({}, _own.get(id, {}))}


static func split(data: Dictionary, ids: Array, private: bool) -> Dictionary:
	var own := {}
	for id: String in ids:
		own[id] = {}
	data.erase("roster")  # Namen und Orte abwesender Spieler gehen niemanden etwas an
	if not private:
		return {"common": data, "own": own}
	for section: String in ["inventory", "quests", "players"]:
		var all: Dictionary = data[section]
		data[section] = {}
		for id: String in own:
			if all.has(id):
				own[id][section] = {id: all[id]}
		if section == "inventory":
			for id: String in own:
				if all.has(id):  # ohne Beutel gilt beim Client das Startgeld
					data[section][id] = {"coins": 0, "items": _worn(all[id])}
	# npc -> {person -> ...}: Einträge zu Spielern nur an diese
	for section: String in ["encounters", "player_names", "relations"]:
		for npc: String in data[section]:
			var people: Dictionary = data[section][npc]
			for person: String in people.keys():
				if is_player(person):
					if own.has(person):
						own[person].get_or_add(section, {})[npc] = {person: people[person]}
					people.erase(person)
	for fact: String in data["facts"].keys():
		var who := fact.get_slice(":", 0)
		if is_player(who):
			if own.has(who):
				own[who].get_or_add("facts", {})[fact] = data["facts"][fact]
			data["facts"].erase(fact)
	# Wer ein Gerücht in die Welt gesetzt hat, erfährt man im Gespräch, nicht aus dem Datenstrom
	for npc: String in data["knowledge"]:
		for claim: String in data["knowledge"][npc]:
			_hide_people(data["knowledge"][npc][claim], ["origin", "heard_from"], own, ["knowledge", npc, claim])
	for claim: String in data["claims"]:
		_hide_people(data["claims"][claim], ["origin"], own, ["claims", claim])
	# Wie viel jemand für den Winter gab und wer gezählt wird, sieht nur die Person selbst
	var winter: Dictionary = data["winter"]
	if not winter.is_empty():
		for id: String in own:
			if winter["gave"].has(id):
				own[id]["winter"] = {"gave": {id: winter["gave"][id]}}
		winter["gave"] = {}
		winter["counted"] = {}
	var promises: Array = data["promises"]
	data["promises"] = []
	for id: String in own:
		own[id]["promises"] = promises.filter(func(p: Dictionary) -> bool: return p["player"] == id)
	var events: Array = data["events"]
	for i in events.size():
		var event: Dictionary = events[i]
		var people: Array = [event["actor"], event["target"]].filter(is_player)
		if people.is_empty() or event["type"] in OPEN_DEEDS:
			continue
		for person: String in people:
			if own.has(person):
				own[person].get_or_add("events", {})[str(i)] = event
		# Platzhalter: Die Position in der Liste ist die Ereignisnummer
		events[i] = {"seq": event["seq"], "tick": event["tick"], "type": "private", "actor": "", "target": "", "claim": "", "cause": -1, "data": {}}
	return {"common": data, "own": own}


static func _worn(wallet: Dictionary) -> Dictionary:
	var worn := {}
	for item: String in wallet.get("items", {}):
		if World.content.items["items"].get(item, {}).has("slot"):
			worn[item] = 1
	return worn


static func _hide_people(entry: Dictionary, keys: Array, own: Dictionary, path: Array) -> void:
	for key: String in keys:
		var who := str(entry.get(key, ""))
		if not is_player(who):
			continue
		if own.has(who):
			var at: Dictionary = own[who]
			for step_name: String in path:
				at = at.get_or_add(step_name, {})
			at[key] = who
		entry[key] = "someone"


## Gemeinsamen und eigenen Teil wieder zu einem Weltzustand zusammenfügen. Teilt sich Inhalte mit beiden: nur lesen.
static func join(common: Dictionary, own: Dictionary) -> Dictionary:
	var whole := _overlay(common, own)
	if own.has("events"):
		var events: Array = common["events"].duplicate()
		for index: String in own["events"]:
			if int(index) < events.size():
				events[int(index)] = own["events"][index]
		whole["events"] = events
	return whole


static func _overlay(base: Dictionary, top: Dictionary) -> Dictionary:
	var merged := base.duplicate()
	for key: String in top:
		if merged.get(key) is Dictionary and top[key] is Dictionary:
			merged[key] = _overlay(merged[key], top[key])
		elif not merged.get(key) is Array or top[key] is Array:
			merged[key] = top[key]
	return merged


# --- Änderungen: "=" ersetzen, "~" im Inneren ändern, "-" entfernen, "+" an eine Liste anhängen ---

static func diff(old: Dictionary, new: Dictionary) -> Dictionary:
	var change := {}
	for key: String in new:
		if not old.has(key):
			change.get_or_add("=", {})[key] = new[key]
		elif old[key] != new[key]:
			var inner := _diff_value(old[key], new[key])
			if inner.is_empty():
				change.get_or_add("=", {})[key] = new[key]
			else:
				change.get_or_add("~", {})[key] = inner
	for key: String in old:
		if not new.has(key):
			change.get_or_add("-", []).append(key)
	return change


## Leer = der Wert wird besser ganz ersetzt.
static func _diff_value(old: Variant, new: Variant) -> Dictionary:
	if old is Dictionary and new is Dictionary:
		return diff(old, new)
	if not (old is Array and new is Array) or old.is_empty() or new.size() < old.size():
		return {}
	var change := {}
	for i in old.size():
		if old[i] == new[i]:
			continue
		if old[i] is Dictionary and new[i] is Dictionary:
			change.get_or_add("~", {})[str(i)] = diff(old[i], new[i])
		else:
			change.get_or_add("=", {})[str(i)] = new[i]
	if new.size() > old.size():
		change["+"] = new.slice(old.size())
	return change


## Ändert "target" (Dictionary oder Array) an Ort und Stelle.
static func patch(target: Variant, change: Dictionary) -> void:
	for key: String in change.get("=", {}):
		target[int(key) if target is Array else key] = change["="][key]
	for key: String in change.get("~", {}):
		patch(target[int(key) if target is Array else key], change["~"][key])
	for key: String in change.get("-", []):
		target.erase(key)
	if change.has("+"):
		target.append_array(change["+"])
