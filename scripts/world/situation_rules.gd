class_name SituationRules
extends RefCounted
## Lagen: Probleme der Welt, die aus dem Weltzustand entstehen (Druck, Vorrat, Krankheit, Streit).
## Sie gelten einmal für die ganze Welt, jeder Spieler kann beitragen (ohne Annehmen), und jede endet mit
## einer bleibenden Folge, auch wenn niemand hilft. Reine Regeln mit Seed, ohne Modell.
## Daten: data/world/situations.json. Instanzen: WorldState.situations.

const ACTIVE := "active"
const RESOLVED := "resolved"
const EXPIRED := "expired"


## Ein Takt (nach Wirtschaft): Druck steigt, Beiträge auswerten, Lagen lösen/ablaufen/entstehen.
static func tick(state: WorldState, content: WorldContent) -> void:
	_rise_pressure(state, content)
	var new_events := _new_events(state)
	_apply_zone_effects(state, content, new_events)
	_credit_contributions(state, content, new_events)
	for id: String in _sorted(content.situations.get("templates", {})):
		var instance: Dictionary = state.situations.get(id, {})
		if instance.get("status", "") == ACTIVE:
			_check_end(state, content, id, instance)
		elif _off_cooldown(state, content, id, instance):
			var binding: Variant = _trigger(state, content, id)
			if binding != null:
				_start(state, content, id, binding as Dictionary)


# --- Lebenszyklus ---

static func _start(state: WorldState, content: WorldContent, id: String, binding: Dictionary) -> void:
	state.situations[id] = {"status": ACTIVE, "started": state.tick, "ended": -1, "points": {}, "bind": binding}
	_news(state, content, id, "news_started", [])


static func _check_end(state: WorldState, content: WorldContent, id: String, instance: Dictionary) -> void:
	var template: Dictionary = content.situations["templates"][id]
	var bind: Dictionary = instance["bind"]
	if _all(state, content, template["resolve"], bind):
		instance["status"] = RESOLVED
		instance["ended"] = state.tick
		_apply_resolve(state, content, id, instance)
	elif state.tick - int(instance["started"]) >= int(template.get("max_ticks", 30)):
		instance["status"] = EXPIRED
		instance["ended"] = state.tick
		_apply_expire(state, content, id, instance)


static func _apply_resolve(state: WorldState, content: WorldContent, id: String, instance: Dictionary) -> void:
	var template: Dictionary = content.situations["templates"][id]
	var bind: Dictionary = instance["bind"]
	var helpers := _helpers(instance)
	var effects: Dictionary = template.get("on_resolve", {})
	if not helpers.is_empty():
		var total := 0
		for who: String in helpers:
			total += int(instance["points"][who])
		var pay: Dictionary = effects.get("pay", {})
		if not pay.is_empty():
			var budget := Economy.pay(state, content, _name_of(str(pay["npc"]), bind), int(pay["amount"]))
			for who: String in helpers:
				TradeRules.add_coins(state, content, who, budget * int(instance["points"][who]) / total)
		for entry: Dictionary in effects.get("regard", []):
			var npc := _name_of(str(entry["npc"]), bind)
			for who: String in helpers:
				state.set_relation(npc, who, "regard", state.relation(npc, who, "regard") + int(entry["delta"]))
	_news(state, content, id, "news_resolved" if not helpers.is_empty() else "news_resolved_alone", helpers)


static func _apply_expire(state: WorldState, content: WorldContent, id: String, instance: Dictionary) -> void:
	var template: Dictionary = content.situations["templates"][id]
	var bind: Dictionary = instance["bind"]
	var effects: Dictionary = template.get("on_expire", {})
	for entry: Dictionary in effects.get("stock", []):
		var npc := _name_of(str(entry["npc"]), bind)
		Economy.stock(state, content, npc, str(entry["item"]))
		state.stocks[npc][entry["item"]] = maxi(0, int(state.stocks[npc][entry["item"]]) + int(entry["delta"]))
	for entry: Dictionary in effects.get("purse", []):
		var npc := _name_of(str(entry["npc"]), bind)
		Economy.pay(state, content, npc, -int(entry["delta"]))
	for zone: String in effects.get("pressure", {}):
		state.pressure[zone] = int(effects["pressure"][zone])
	for entry: Dictionary in effects.get("relation", []):
		var from := _name_of(str(entry["from"]), bind)
		var to := _name_of(str(entry["to"]), bind)
		state.set_relation(from, to, "regard", state.relation(from, to, "regard") + int(entry["delta"]))
	_news(state, content, id, "news_expired", [])


# --- Bedingungen ---

## Gibt die Bindung ({subject} oder {a,b}) zurück, wenn die Lage jetzt entstehen darf, sonst null.
static func _trigger(state: WorldState, content: WorldContent, id: String) -> Variant:
	var bind := {}
	for condition: Dictionary in content.situations["templates"][id]["trigger"]:
		match str(condition["type"]):
			"someone_ill":
				var ill := _ill_npc(state, content)
				if ill.is_empty():
					return null
				bind["subject"] = ill
				bind["healer"] = "mira" if ill == "elda" else "elda"
			"feud":
				var pair := _feud_pair(state, content, int(condition["value"]))
				if pair.is_empty():
					return null
				bind["a"] = pair[0]
				bind["b"] = pair[1]
			_:
				if not _holds(state, content, condition, bind):
					return null
	return bind


static func _all(state: WorldState, content: WorldContent, conditions: Array, bind: Dictionary) -> bool:
	for condition: Dictionary in conditions:
		if not _holds(state, content, condition, bind):
			return false
	return true


static func _holds(state: WorldState, content: WorldContent, condition: Dictionary, bind: Dictionary) -> bool:
	match str(condition["type"]):
		"pressure_above":
			return int(state.pressure.get(condition["zone"], 0)) > int(condition["value"])
		"pressure_below":
			return int(state.pressure.get(condition["zone"], 0)) < int(condition["value"])
		"stock_below":
			return Economy.stock(state, content, str(condition["npc"]), str(condition["item"])) < int(condition["value"])
		"stock_at_least":
			return Economy.stock(state, content, str(condition["npc"]), str(condition["item"])) >= int(condition["value"])
		"subject_well":
			return not Economy.is_ill(state, str(bind.get("subject", "")))
		"feud_over":
			return state.relation(str(bind["a"]), str(bind["b"]), "regard") >= int(condition["value"])
	return false


static func _ill_npc(state: WorldState, content: WorldContent) -> String:
	var ids: Array = content.npcs.keys()
	ids.sort()
	for npc: String in ids:
		if Economy.is_ill(state, npc):
			return npc
	return ""


## Das Paar mit dem stärksten Groll (regard von a zu b unter "value"); a und b sind NPCs
static func _feud_pair(state: WorldState, content: WorldContent, value: int) -> Array:
	var best: Array = []
	var best_regard := value
	var ids: Array = content.people_of(WorldContent.HOME)
	ids.sort()
	for a: String in ids:
		for b: String in ids:
			if a != b and state.relation(a, b, "regard") < best_regard:
				best_regard = state.relation(a, b, "regard")
				best = [a, b]
	return best


# --- Druck und Beiträge ---

static func _rise_pressure(state: WorldState, content: WorldContent) -> void:
	var zones: Dictionary = content.situations.get("zones", {})
	for zone: String in zones:
		var rules: Dictionary = zones[zone]
		var current := int(state.pressure.get(zone, rules.get("start", 0)))
		var extra := maxi(0, state.players.size() - 1) * int(rules.get("rise_per_player", 0))
		var rise := int(rules.get("rise", 0))
		if str(rules.get("source", "")) == "wolves_near_farm":
			# Druck kommt aus der Natur: Wölfe nahe dem Hof (hungrige zählen doppelt); ohne sie klingt er ab
			var threat := Projects.scare(state, Fauna.farm_threat(state))
			if threat > 0:
				rise = mini(threat, 6) + extra
			else:
				rise = -int(rules.get("fall", 1))
			extra = 0
		state.pressure[zone] = clampi(current + rise + extra, 0, int(rules.get("max", 100)))


static func _new_events(state: WorldState) -> Array:
	var found: Array = []
	for i in range(state.sit_seq, state.events.size()):
		found.append(state.events[i])
	state.sit_seq = state.events.size()
	return found


static func _apply_zone_effects(state: WorldState, content: WorldContent, events: Array) -> void:
	var zones: Dictionary = content.situations.get("zones", {})
	for zone: String in zones:
		for effect: Dictionary in zones[zone].get("effects", []):
			for event: Dictionary in events:
				if _matches(event, effect, {}):
					state.pressure[zone] = clampi(int(state.pressure.get(zone, 0)) + int(effect["amount"]), 0, int(zones[zone].get("max", 100)))


static func _credit_contributions(state: WorldState, content: WorldContent, events: Array) -> void:
	var cap := int(content.situations.get("cap_points", 5))
	for id: String in state.situations:
		var instance: Dictionary = state.situations[id]
		if instance["status"] != ACTIVE or not content.situations["templates"].has(id):
			continue
		for rule: Dictionary in content.situations["templates"][id].get("contributions", []):
			for event: Dictionary in events:
				var who: String = event["actor"]
				if not _is_player(content, who) or not _matches(event, rule, instance["bind"], state):
					continue
				instance["points"][who] = mini(cap, int(instance["points"].get(who, 0)) + int(rule.get("points", 1)))


static func _is_player(content: WorldContent, actor: String) -> bool:
	return not actor.is_empty() and not content.npcs.has(actor)


## Passt ein Ereignis zu einer Regel ("on": kill | gift | sell | build | told_about)?
static func _matches(event: Dictionary, rule: Dictionary, bind: Dictionary, state: WorldState = null) -> bool:
	var data: Dictionary = event["data"]
	match str(rule["on"]):
		"kill":
			return event["type"] == "loot" and data.get("reason", "") == "kill"
		"gift":
			return event["type"] == "gift" and (not rule.has("npc") or event["target"] == _name_of(str(rule["npc"]), bind)) and (not rule.has("item") or data.get("item", "") == rule["item"])
		"sell":
			return event["type"] == "trade" and data.get("deal", "") == "sell" and event["target"] == _name_of(str(rule["npc"]), bind) and data.get("item", "") == rule["item"]
		"build":
			return event["type"] == "build" and event["target"] == rule["project"]
		"told_about":
			if event["type"] != "claim_told" or state == null:
				return false
			return str(state.claims.get(event["claim"], {}).get("subject", "")) == _name_of(str(rule["who"]), bind)
	return false


# --- Text für Prompt, Chronik, Anzeige ---

## Sätze für den Prompt von "npc" (aktive Lagen, danach noch eine Weile die Nachwirkung)
static func prompt_text(state: WorldState, content: WorldContent, npc: String) -> String:
	var parts := PackedStringArray()
	for form in state.landforms.values():
		parts.append(Terrain3D.Land.describe(form.plan))
	if not state.pact.is_empty() and state.tick < state.pact.until and state.pact.uses < 3:
		parts.append(state.events[state.pact.seq].data.text)
	if state.tick < int(content.rules.day_ticks):
		for event in state.events.slice(0,2):
			if event.type == "harvest":
				parts.append(event.data.text)
	var aid := preload("res://scripts/world/resident_plans.gd").context(state,npc)
	if not aid.is_empty():
		parts.append(aid)
	for id: String in _sorted(content.situations.get("templates", {})):
		var instance: Dictionary = state.situations.get(id, {})
		if instance.is_empty():
			continue
		var template: Dictionary = content.situations["templates"][id]
		var bind: Dictionary = instance["bind"]
		if instance["status"] == ACTIVE:
			if id == "illness_in_valley" and (instance.get("assisted",false) or instance.get("player_treated",false)):
				if npc == bind.subject:
					parts.append("You are recovering from a fever. You already used the herbs. No need to ask for another delivery.")
				elif npc == bind.get("healer","") and instance.get("assisted",false):
					parts.append("You already delivered herbs to %s. Recovery takes time."%content.npc_name(bind.subject))
				continue
			if id == "bread_runs_out" and int(state.stocks.get("elda",{}).get("grain",0)) > 0:
				if npc == "elda":
					parts.append("The bread supply is low but you have grain for baking.")
				continue
			for key: String in template.get("prompt", {}):
				if _name_of(key, bind) == npc:
					parts.append(_fill(content, str(template["prompt"][key]), bind))
		elif state.tick - int(instance["ended"]) <= int(template.get("after_ticks", 0)):
			for key: String in template.get("after", {}):
				if _name_of(key, bind) == npc and instance["status"] == EXPIRED:
					parts.append(_fill(content, str(template["after"][key]), bind))
	return " ".join(parts)


## Aktive Lagen als Zeilen für die Anzeige
static func tracker_lines(state: WorldState, content: WorldContent) -> Array[String]:
	var lines: Array[String] = []
	for form in state.landforms.values():
		if state.tick - form.tick <= 8:
			lines.append("• " + Terrain3D.Land.describe(form.plan))
	for id: String in _sorted(content.situations.get("templates", {})):
		var instance: Dictionary = state.situations.get(id, {})
		if instance.get("status", "") == ACTIVE:
			var template: Dictionary = content.situations["templates"][id]
			var summary := _fill(content,str(template["summary"]),instance["bind"])
			if id == "bread_runs_out" and int(state.stocks.get("elda",{}).get("grain",0)) > 0:
				summary = "Elda has grain. Check the bread shelf or bring another loaf."
			elif id == "illness_in_valley" and (instance.get("assisted",false) or instance.get("player_treated",false)):
				summary = "Herbs have arrived. Recovery takes time."
			elif id == "illness_in_valley" and instance.get("departed",false):
				var pair := preload("res://scripts/world/resident_plans.gd").participants(instance,id)
				summary = "%s is bringing herbs. Follow the route on M."%content.npc_name(pair[0])
			lines.append("• %s: %s" % [_fill(content,str(template["title"]),instance["bind"]),summary])
	return lines


## Meldungen für die Chronik (jüngste zuerst)
static func news_lines(state: WorldState, content: WorldContent) -> Array[String]:
	var lines: Array[String] = []
	for i in range(state.events.size() - 1, -1, -1):
		var event: Dictionary = state.events[i]
		if event["type"] in ["situation","neighbour_help","aid_return","land_change","pact","pact_delivery","pact_delay","harvest","bakery","project","road","pack_broken","winter"]:
			lines.append(str(event["data"]["text"]))
	return lines


static func _news(state: WorldState, content: WorldContent, id: String, key: String, helpers: Array) -> void:
	var template: Dictionary = content.situations["templates"][id]
	if not template.has(key):
		return
	var bind: Dictionary = state.situations[id]["bind"]
	var who: Array = helpers.map(func(p: String) -> String: return _player_label(state, p))
	var text := _fill(content, str(template[key]), bind).replace("{who}", ", ".join(who) if not who.is_empty() else "Someone")
	state.add_event("situation", "", "", "", -1, {"id": id, "phase": key, "text": text})


static func _player_label(state: WorldState, player_id: String) -> String:
	for npc: String in state.player_names:
		if state.player_names[npc].has(player_id):
			return str(state.player_names[npc][player_id])
	return "A traveller"


static func _fill(content: WorldContent, text: String, bind: Dictionary) -> String:
	var values := {}
	for key: String in bind:
		values[key] = content.npc_name(str(bind[key]))
	if bind.has("subject") and not bind.has("healer"):
		values["healer"] = content.npc_name("mira" if bind["subject"] == "elda" else "elda")
	return text.format(values)


# --- Hilfen ---

static func _helpers(instance: Dictionary) -> Array:
	var who: Array = instance["points"].keys()
	who.sort()
	return who.filter(func(p: String) -> bool: return int(instance["points"][p]) > 0)


## "$subject", "$a", "$b" → gebundene NPC-ID; sonst der Name selbst
static func _name_of(key: String, bind: Dictionary) -> String:
	if key.begins_with("$"):
		return str(bind.get(key.substr(1), ""))
	return key


static func _off_cooldown(state: WorldState, content: WorldContent, id: String, instance: Dictionary) -> bool:
	if instance.is_empty():
		return true
	return state.tick - int(instance["ended"]) >= int(content.situations["templates"][id].get("cooldown", 10))


static func _sorted(dict: Dictionary) -> Array:
	var keys: Array = dict.keys()
	keys.sort()
	return keys
