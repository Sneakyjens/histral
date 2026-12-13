class_name PromiseRules
extends RefCounted
## Versprechen: "I'll bring you two loaves of bread." Der Spieler sagt es, die Regeln halten fest und prüfen.
## Gehalten (als Geschenk übergeben) = Vertrauen steigt. Gebrochen = Vertrauen und Wertschätzung sinken,
## und die Nachbarn des NPCs erfahren davon (Vertrauen zum Spieler sinkt leicht). Ohne Modell, ohne Zufall.

const OPEN := "open"
const KEPT := "kept"
const BROKEN := "broken"
const WORDS := ["promise", "ll", "will", "shall", "swear"]
const VERBS := ["bring", "get", "fetch", "deliver", "return", "back"]


## Erkennt "I promise to bring you bread" / "I'll bring you two fish tomorrow". Gibt {item, quantity} oder {}.
static func parse(content: WorldContent, message: String) -> Dictionary:
	var words := TradeParser.words_of(message)
	if TradeParser.declined(words) or message.strip_edges().ends_with("?"):
		return {}
	if RegEx.create_from_string("^(?:yes |okay |ok )?(?:i|we) (?:promise|ll|will|shall|swear) ").search(" ".join(words)) == null:
		return {}
	var has_promise := false
	var has_verb := false
	for w in words:
		has_promise = has_promise or w in WORDS
		has_verb = has_verb or w in VERBS
	if not (has_promise and has_verb) or "me" in words and not ("you" in words):
		return {}
	for i in words.size():
		for item: String in content.items["items"]:
			if words[i] in content.items["items"][item]["words"]:
				return {"item": item, "quantity": TradeParser.quantity_before(words, i)}
	return {}


static func make(state: WorldState, content: WorldContent, player_id: String, npc: String, item: String, quantity: int) -> bool:
	if quantity < 1 or quantity > int(content.items["max_quantity"]) or not content.items["items"].has(item) or not content.npcs.has(npc):
		return false
	for entry: Dictionary in state.promises:
		if entry["status"] == OPEN and entry["player"] == player_id and entry["npc"] == npc and entry["item"] == item:
			return false  # dasselbe Versprechen nicht doppelt
	state.promises.append({"player": player_id, "npc": npc, "item": item, "quantity": quantity, "made": state.tick, "due": state.tick + int(content.rules.get("promise_ticks", 12)), "since_seq": state.events.size(), "status": OPEN})
	state.add_event("promise_made", player_id, npc, "", -1, {"item": item, "quantity": quantity})
	return true


## Ein Takt: gehaltene und gebrochene Versprechen auswerten
static func tick(state: WorldState, content: WorldContent) -> void:
	for entry: Dictionary in state.promises:
		if entry["status"] != OPEN:
			continue
		if _delivered(state, entry) >= int(entry["quantity"]):
			entry["status"] = KEPT
			entry["ended"] = state.tick
			_shift(state, str(entry["npc"]), str(entry["player"]), 10, 5)
			_news(state, content, entry, "%s kept a promise to %s." % [SituationRules._player_label(state, entry["player"]), content.npc_name(entry["npc"])])
		elif state.tick >= int(entry["due"]):
			entry["status"] = BROKEN
			entry["ended"] = state.tick
			_shift(state, str(entry["npc"]), str(entry["player"]), -15, -10)
			for other: String in content.npcs.get(entry["npc"], {}).get("talks_to", []):
				state.set_relation(other, entry["player"], "trust", state.relation(other, entry["player"], "trust") - 5)
			_news(state, content, entry, "%s broke a promise to %s, and word gets around." % [SituationRules._player_label(state, entry["player"]), content.npc_name(entry["npc"])])


static func _delivered(state: WorldState, entry: Dictionary) -> int:
	var total := 0
	for i in range(int(entry["since_seq"]), state.events.size()):
		var event: Dictionary = state.events[i]
		if event["type"] == "gift" and event["actor"] == entry["player"] and event["target"] == entry["npc"] and event["data"].get("item", "") == entry["item"]:
			total += int(event["data"].get("quantity", 0))
	return total


static func _shift(state: WorldState, npc: String, player_id: String, trust: int, regard: int) -> void:
	state.set_relation(npc, player_id, "trust", state.relation(npc, player_id, "trust") + trust)
	state.set_relation(npc, player_id, "regard", state.relation(npc, player_id, "regard") + regard)


static func _news(state: WorldState, content: WorldContent, entry: Dictionary, text: String) -> void:
	state.add_event("situation", "", "", "", -1, {"id": "promise", "phase": entry["status"], "text": text})


## Prompt-Satz für diesen NPC: offene Versprechen und frisches Ergebnis
static func prompt_text(state: WorldState, content: WorldContent, npc: String, player_id: String) -> String:
	var parts := PackedStringArray()
	for entry: Dictionary in state.promises:
		if entry["npc"] != npc or entry["player"] != player_id:
			continue
		var what := "%d x %s" % [int(entry["quantity"]), content.items["items"][entry["item"]]["name"]]
		match str(entry["status"]):
			OPEN:
				var minutes := maxi(1, int(round(float(int(entry["due"]) - state.tick) * float(content.rules.get("tick_seconds", 20)) / 60.0)))
				parts.append("The player promised to bring you %s within about %d more minutes. You are waiting for it. Never mention ticks." % [what, minutes])
			KEPT:
				if state.tick - int(entry["ended"]) <= 20:
					parts.append("The player kept their promise and brought you %s. You trust them more." % what)
			BROKEN:
				if state.tick - int(entry["ended"]) <= 20:
					parts.append("The player promised you %s but never brought it. You are disappointed and trust them less." % what)
	return " ".join(parts)
