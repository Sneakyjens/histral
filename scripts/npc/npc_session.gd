class_name NpcSession
extends RefCounted
## Gespräch EINES Spielers mit EINEM NPC (Server-Teil, ohne Oberfläche).
## Hält das Gehirn (Satzverlauf, Namensgedächtnis) und zählt Antworten und
## erzählte Behauptungen. Ändert die Welt nur über World.
## Beim Koop läuft eine Session pro Spieler und NPC beim Host.

const ScopedText := preload("res://scripts/ai/session_text_gen.gd")
const ALREADY_DONE := "A moment ago this was completed and nothing is owed:"
const GREETING := "Hello."  # erste Zeile des Spielers, wenn er den NPC anspricht

var profile: NpcProfile
var player_id: String
var brain: NpcBrain = null

var _replies := 0  # Antworten in diesem Gespräch (feindselige brechen ab)
var _claims_told := 0
var _quest_text := ""  # Auftragssatz für den Prompt, gilt für dieses Gespräch
var _trade_note := ""  # Ergebnis eines Handels in der letzten Nachricht, nur für die nächste Antwort
var _offer := {}
var _receipt := ""
var _last_item := ""  # Ware, um die es im Gespräch zuletzt ging ("here, take it")
var _last_lines := ""  # letzter Wortwechsel, nur zum Deuten von Handelswünschen
var _people := {}  # Fürwort -> zuletzt genannte Person
var _settled_turn := -9  # letzte Nachricht, in der wirklich etwas den Besitzer wechselte
var _settled_item := ""
var _settled_note := ""
var _total := 0  # Betrag des Handels oder Angebots dieser Nachricht
var _turn := 0
var _thread := ""
var _conversation := 0
var _intent_busy := false
var in_reach: Callable

func cancel() -> void:
	_turn += 1
	_conversation += 1

func _current(world: WorldState, turn: int) -> bool:
	return world == World.state and turn == _turn and (in_reach.is_null() or (in_reach.is_valid() and in_reach.call()))

func _listening(world: WorldState, conversation: int) -> bool:
	return world == World.state and conversation == _conversation


func _init(p_profile: NpcProfile, p_player_id: String) -> void:
	profile = p_profile
	player_id = p_player_id
	if profile.has_brain():
		brain = NpcBrain.new(profile.display_name, profile.persona, profile.speech_style, profile.fallback_lines)


func is_hostile() -> bool:
	return NpcView.mood(World.state, World.content, profile.id, player_id) == "hostile"


## Neues Gespräch beginnen (nur mit KI-Gehirn).
func begin() -> void:
	cancel()
	_offer = {}
	_thread = ""
	_last_item = ""
	_last_lines = ""
	_people = {}
	_settled_turn = -9
	brain.begin_conversation()
	# Erinnerung festhalten, bevor dieses Gespräch dazuzählt
	brain.past_talk = NpcView.past_talk_text(World.state, World.content, profile.id, player_id)
	World.apply(player_id, {"cmd": "begin_encounter", "npc": profile.id})
	_quest_text = World.quest_text(player_id, profile.id)
	_replies = 0
	_claims_told = 0


## Coroutine. Liefert {"say", "fallback", "goes_on", "hostile"}.
func reply_to(player_text: String) -> Dictionary:
	var npc_id := profile.id
	var world := World.state
	_turn += 1
	_intent_busy = false
	var turn := _turn
	brain.player_name = World.state.player_name(npc_id, player_id)
	_receipt = ""
	_total = 0
	var retracting := _withdraw(player_text)
	var promise := PromiseRules.parse(World.content, player_text)
	if retracting:
		_offer = {}
	elif not promise.is_empty():
		_offer = {}
		_trade_note = _handle_promise(promise)
	else:
		var note := await _handle_trade(player_text)
		if not _current(world, turn):
			return {"say": "", "fallback": true, "goes_on": false, "hostile": false, "discard": true}
		if _intent_busy:
			return _busy_reply()
		_trade_note = note
		if _settled_turn == _turn:
			_settled_note = note
		elif note.is_empty() and _settled_turn == _turn - 1:
			# Sonst verlangt der NPC die Münzen ein zweites Mal
			_trade_note = ALREADY_DONE + " \"%s\" Nothing new changed hands since." % _settled_note
	brain.knowledge = NpcView.knowledge_text(World.state, World.content, npc_id, player_id)
	brain.today = Daybook.text(World.state, World.content, npc_id, player_text)
	var village := _village_talk(player_text)
	if not village.is_empty():
		_thread = village
	brain.topic = ""
	if not _thread.is_empty() and _trade_note.is_empty():
		if player_text == GREETING:
			var example: String = World.content.npcs[npc_id].get("local_line","")
			brain.topic = "Here is your own account, in your own words: %s\nGreet the visitor with a short variation on that line. Keep the same people and ownership. No shop offers." % JSON.stringify(example)
		else:
			brain.topic = "For follow-ups about the grain, remember Elda owns the sack, Bram weighed it and Mira saw the road. The visitor was not there. Answer the actual question. " + _thread
	var quest_note := _quest_text if player_text == GREETING or player_text.contains("?") else ""
	_trade_note = " ".join([_trade_note, Interrogation.note(World.state, World.content, npc_id, player_id, player_text)]).strip_edges()
	brain.attitude = " ".join([NpcView.attitude_text(World.state, World.content, npc_id, player_id), quest_note, TradeRules.shop_text(World.content, npc_id, World.state, player_id) if not _trade_note.is_empty() or RegEx.create_from_string("(?i)\\b(buy|sell|price|cost|trade|stock|bread|herbs|grain|fish|wool|wood|firewood|cheese)\\b").search(player_text) != null else "", SituationRules.prompt_text(World.state, World.content, npc_id), Fauna.facts_text(World.state, npc_id, player_id), Projects.prompt_text(World.state, World.content, npc_id, player_id, player_text), Road.prompt_text(World.state, World.content, npc_id, player_text), PromiseRules.prompt_text(World.state, World.content, npc_id, player_id), _trade_note]).strip_edges()
	if brain.topic.is_empty():
		brain.topic = Projects.thanks_text(World.state, World.content, player_id, player_text)
	if not _trade_note.is_empty():
		# Ganz ans Ende der Anfrage, sonst übergeht das Modell den gebuchten Handel
		brain.topic = "What just happened (true, never contradict it, never quote it): %s" % _trade_note
	brain.review = _review.bind(player_text)
	var source := ScopedText.new(player_id, _current.bind(world, turn))
	var reply: Dictionary = await brain.ask(source, player_text)
	source.free()
	if reply.get("discard", false) or not _current(world, turn):
		return {"say": "", "fallback": true, "goes_on": false, "hostile": false, "discard": true}
	if reply.get("busy", false) and _receipt.is_empty() and _offer.is_empty():
		return _busy_reply()
	if reply["fallback"]:
		reply["say"] = _offline_line(str(reply["say"]), village)
	if not brain.player_name.is_empty():
		World.apply(player_id, {"cmd": "learn_name", "npc": npc_id, "name": brain.player_name})
	_follow(player_text, str(reply["say"]))
	if player_text != GREETING:
		World.apply(player_id, {"cmd": "note_said", "npc": npc_id, "said": player_text})
	World.play_log.write(npc_id + PlayLog.SAID + player_text)
	World.play_log.write(npc_id + PlayLog.REPLIED + str(reply["say"]) + (PlayLog.FALLBACK if reply["fallback"] else ""))
	_replies += 1
	var hostile := is_hostile()
	# Wer wütend ist, lässt sich nicht lange ausfragen
	var goes_on := not hostile or _replies < int(World.content.rules["hostile_replies"])
	return {"say": str(reply["say"]), "fallback": reply["fallback"], "goes_on": goes_on, "hostile": hostile, "receipt": _receipt, "withdrawn": retracting}


func _busy_reply() -> Dictionary:
	return {"say":"Give me a moment. Ask me again shortly.", "fallback":true, "busy":true, "goes_on":true, "hostile":is_hostile()}


## Bei Modellausfall bleibt die erste Geschichte mit festen Sätzen spielbar.
func _offline_line(default_line: String, village: String) -> String:
	if _offer.get("deal", "") == "gift":
		return "For me? If you mean it, I’d be glad of it."
	if _offer.get("deal", "") == "sell":
		return "I could give you %d coins for that. Deal?" % _offer["quoted"]
	if not _offer.is_empty():
		return "That comes to %d coins. Will you take it?" % _offer["quoted"]
	if _receipt.begins_with("Correction"):
		return "I’ll remember that you took it back."
	if _receipt.ends_with("One bundle used for the fever"):
		return "Thank you. I’ll put the kettle on while the leaves are fresh."
	if _receipt == "No gift · No room for the herbs":
		return "I’ve nowhere to keep that many herbs. Hang on to them for now."
	if _receipt.ends_with("Elda will take the grain home"):
		return "Oh, thank you. That saves me a trip to Bram. I’ll take this straight back."
	if _receipt == "No gift · Not enough room for the grain":
		return "I can’t fit that much in the pantry. Keep it for now, will you?"
	if _receipt.begins_with("Bought") or _receipt.begins_with("Sold"):
		return "A deal, then. Thank you."
	if _receipt.begins_with("No ") or _receipt.begins_with("Unavailable"):
		return "I’m afraid we can’t do that."
	if is_hostile():
		return "I heard what you said about me. Why would you say that?"
	if not village.is_empty() and _receipt.is_empty():
		if village.contains(World.LEDGER):
			return "Two weights, and nobody signed the second? I’d want to know why."
		if village == World.content.npcs[profile.id].get("local_talk", ""):
			return str(World.content.npcs[profile.id].get("local_line", default_line))
		return "A bent pin? That would throw the balance off." if World.state.seed % 2 == 0 else "A torn seam? Then we’d best check the other sacks."
	return default_line


## Ein ausdrücklicher Widerruf bezieht sich nur auf eine eigene Aussage,
## die dieser NPC gehört hat. Keine fremden Geschichten umschreiben.
func _withdraw(text: String) -> bool:
	var words := " ".join(TradeParser.words_of(text))
	var marker := RegEx.create_from_string("\\b(i take (?:that|it) back|i was wrong about|forget what i said about|i retract what i said about)\\b")
	if marker.search(words) == null or text.contains("?") or words.contains("don t") or words.contains("do not") or words.contains("won t"):
		return false
	var named := []
	for person: String in World.content.npcs:
		for alias in World.content.spoken_names(person):
			if alias in words.split(" "):
				named.append(person)
				break
	var known: Dictionary = World.state.knowledge.get(profile.id, {})
	var latest := -1
	var correction := {}
	for id: String in known:
		var entry: Dictionary = known[id]
		var info: Dictionary = World.state.claims[id]
		if entry["origin"] != player_id or entry.get("superseded", false) or info["negated"]:
			continue
		if not named.is_empty() and (named.size() != 1 or info["subject"] != named[0]):
			continue
		if int(entry["event"]) > latest:
			latest = int(entry["event"])
			correction = {"subject": info["subject"], "predicate": info["predicate"], "negated": true}
	if correction.is_empty():
		_trade_note = "You know of no matching accusation by this traveller. Ask what they mean."
		return true
	World.player_tells(player_id, profile.id, correction)
	_receipt = "Correction · " + World.content.claim_text(correction)
	_trade_note = "The player takes back the accusation and now says %s. Respond to that change of heart." % World.content.claim_text(correction)
	return true


func _village_talk(text: String) -> String:
	var state := World.state
	if state.facts.get(player_id + ":ledger", false) and RegEx.create_from_string("(?i)\\b(ledger|witness|entries|book|records?)\\b").search(text):
		return "The traveller read Bram’s ledger. %s Do not infer intent or invent a witness." % World.LEDGER
	if state.facts.get(player_id + ":scales", false) and RegEx.create_from_string("(?i)\\b(scales?|sacks?|weigh\\w*|grain|pan|pin|seam|beam)\\b").search(text):
		var finding := "The right pan sticks because the pin is bent." if state.seed % 2 == 0 else "The pans balance and the sack has a torn seam."
		return "The traveller inspected the mill scales. %s Respond to what they actually tell you. You have no proof of anyone's intent." % finding
	if is_hostile() or Economy.is_ill(state, profile.id) or state.quests.get(player_id, {}).has("set_it_right"):
		return ""
	var first := int(state.encounters.get(profile.id, {}).get(player_id, {}).get("count", 0)) == 1
	if not (first and text == GREETING) and not RegEx.create_from_string("(?i)\\b(scales?|sacks?|weigh\\w*|missing grain)\\b").search(text):
		return ""
	return str(World.content.npcs[profile.id].get("local_talk", ""))


## Coroutine, läuft nach der Antwort: Hat der Spieler etwas erzählt, das weiterwandern kann?
func listen_for_rumor(player_text: String) -> void:
	if _claims_told >= int(World.content.rules["max_claims_per_conversation"]):
		return
	var world := World.state
	# Fürwörter beziehen sich auf den Stand vor dieser Nachricht, deshalb erst danach merken
	var people := _people.duplicate()
	ClaimValidator.note_people(World.content, player_text, profile.id, _people)
	var conversation := _conversation
	var source := ScopedText.new(player_id, _listening.bind(world, conversation), true)
	var claim: Dictionary = await ClaimExtractor.extract(source, World.content, player_text, World.extractor_mode, profile.id, people)
	source.free()
	if not _listening(world, conversation):
		return
	World.play_log.write(profile.id + PlayLog.RUMOR + (str(claim) if not claim.is_empty() else PlayLog.NO_RUMOR))
	if claim.is_empty():
		return
	_claims_told += 1
	World.apply(player_id, {"cmd": "tell", "npc": profile.id, "claim": claim})


## Zuruf im Vorbeigehen; leer, wenn der NPC nichts zu sagen hat.
func bark() -> String:
	return str(World.apply(player_id, {"cmd": "bark", "npc": profile.id}).get("line", ""))


## Kauf/Verkauf aus der Spielernachricht ausführen (Regeln, nicht das Modell) und als Satz fürs Modell festhalten.
func _handle_trade(player_text: String) -> String:
	var previous := _offer
	_offer = {}
	var wish := TradeParser.parse(World.content, player_text)
	var quoting := false
	if TradeIntent.agrees(player_text, previous):
		wish = previous
	elif wish.is_empty():
		wish = TradeParser.inquiry(World.content, player_text)
		quoting = true
	if wish.is_empty():
		var turn := _turn
		var world := World.state
		wish = await _read_intent(player_text, previous)
		if not _current(world, turn):
			return ""
		if _intent_busy:
			_offer = previous
			return ""
		if wish.has("accept"):
			wish = previous
			quoting = false
		elif not wish.is_empty():
			# Gedeutete Geschenke gelten sofort, eine Frage danach erst nach dem Ja
			quoting = wish["deal"] != "gift" or player_text.contains("?")
	if wish.is_empty():
		return ""
	_last_item = str(wish["item"])
	var item_name: String = World.content.items["items"][wish["item"]]["name"]
	var quantity := int(wish["quantity"])
	var discount := TradeRules.haggle_discount(World.state, World.content, profile.id, player_id) if wish.get("haggle", false) else 0
	if quoting and wish["deal"] != "buy":
		var note := _propose(wish, item_name)
		if not note.is_empty():
			return note
	elif wish["deal"] == "buy" and (quoting or wish.has("quoted")):
		var item := str(wish["item"])
		var price := TradeRules.purchase_cost(World.state, World.content, profile.id, item, quantity, discount)
		if not TradeRules.can_offer(World.state, World.content, player_id, profile.id, item, quantity):
			_receipt = "Unavailable · No purchase"
			return "You cannot offer that quantity now. Nothing changed hands."
		if quoting or int(wish["quoted"]) != price:
			_offer = wish
			_offer["quoted"] = price
			_total = price
			_receipt = "%d × %s · %d coins · Say “yes” to buy" % [quantity, item_name, price]
			return "Quote %d coins in total for %d x %s. Ask if they want it. Nothing has been sold yet." % [price, quantity, item_name]
	if wish["deal"] == "gift":
		return _handle_gift(wish, item_name)
	var result: Dictionary = World.apply(player_id, {"cmd": "trade", "npc": profile.id, "deal": wish["deal"], "item": wish["item"], "quantity": wish["quantity"], "discount": discount})
	World.play_log.write("trade %s %s x%d -> %s" % [wish["deal"], wish["item"], wish["quantity"], "ok" if result["ok"] else result["reason"]])
	if result["ok"]:
		_settled_turn = _turn
		_settled_item = str(wish["item"])
		_total = int(result["cost"])
		_receipt = "%s %d × %s · %s%d coins" % ["Bought" if wish["deal"] == "buy" else "Sold", quantity, item_name, "−" if wish["deal"] == "buy" else "+", result["cost"]]
		var verb := "sold the player" if wish["deal"] == "buy" else "bought from the player"
		return "You just %s %d x %s for %d coins. The deal is done." % [verb, wish["quantity"], item_name, result["cost"]] + _haggle_note(wish, discount)
	var reason := str(result["reason"])
	var other := TradeRules.other_buyer(World.state, World.content, profile.id, str(wish["item"])) if reason in ["npc_full", "npc_poor"] else ""
	var other_name := World.content.npc_name(other) if not other.is_empty() else ""
	var tip := TradeRules.earn_tip(World.state, World.content, profile.id)
	_receipt = "No trade · " + str({"no_coins": "Not enough coins. " + tip[1], "no_items": "Not in your bag", "hostile": "%s is angry with you" % profile.display_name,
		"sold_out": "Sold out for now", "npc_poor": "%s is short of coins" % profile.display_name, "npc_full": "%s has no room for more" % profile.display_name,
		"ill": "%s is ill" % profile.display_name, "not_traded": "%s does not trade this" % profile.display_name}.get(reason, reason.replace("_", " ")))
	if not other.is_empty():
		_receipt += ". Try %s" % other_name
	var elsewhere := "" if other.is_empty() else " Tell the player to sell it to %s instead." % other_name
	match reason:
		"no_coins":
			return "The player wanted to buy %s but does not have enough coins. You do have it in stock. Refuse politely; nothing was sold. %s" % [item_name, tip[0]]
		"no_items":
			return "The player wanted to sell %s but does not have it. Nothing was bought." % item_name
		"hostile":
			return "You refuse to trade with the player because you are angry. Nothing was exchanged."
		"sold_out":
			return "You are sold out of %s right now. Nothing was sold; say so and suggest coming back later." % item_name
		"npc_poor":
			return "You cannot afford to buy %s because your cash box is nearly empty. Nothing was bought.%s" % [item_name, elsewhere]
		"npc_full":
			return "You have all the %s you can store. Nothing was bought.%s" % [item_name, elsewhere]
		"ill":
			return "You are ill and not trading today. Nothing was exchanged."
		"not_traded":
			return "You do not trade %s. Nothing was exchanged." % item_name
	return "The deal did not happen. Nothing was exchanged."


## Verkauf oder Geschenk erst anbieten. Leer = geht nicht, dann nennt der normale Weg den Grund.
func _propose(wish: Dictionary, item_name: String) -> String:
	var item := str(wish["item"])
	var quantity := int(wish["quantity"])
	if TradeRules.count(World.state, World.content, player_id, item) < quantity:
		return ""
	if wish["deal"] == "gift":
		_offer = wish
		_receipt = "%d × %s · Say “yes” to give" % [quantity, item_name]
		return "The player asks if you want %d x %s as a present. Nothing has been given yet. Say whether you would like it." % [quantity, item_name]
	if not TradeRules.can_sell(World.state, World.content, player_id, profile.id, item, quantity):
		return ""
	_offer = wish
	_offer["quoted"] = TradeRules.sell_price(World.content, item, World.state, player_id) * quantity
	_total = _offer["quoted"]
	_receipt = "%d × %s · %d coins for you · Say “yes” to sell" % [quantity, item_name, _total]
	return "Offer the player %d coins in total for their %d x %s. Ask if they agree. Nothing has been sold yet." % [_total, quantity, item_name]


## Reine Fragen nach getaner Arbeit brauchen keine zweite Inferenz für Handel.
## Zusätze wie „for me“, Mengen und offene Angebote bleiben beim Deuter.
static func _work_question(line: String) -> bool:
	if not line.strip_edges().ends_with("?"):
		return false
	var activity := "(?:have you (?:ever |already |just )?(?:baked|made|grown|gathered|picked|woven|found|caught|cooked|chopped|harvested|carried|milled|collected)|did you (?:bake|make|grow|gather|pick|weave|find|catch|cook|chop|harvest|carry|mill|collect))"
	var pattern := "^(?:(?:when|where|why|how) )?" + activity + " (?:the |any |some )?([a-z]+)(?: (?:today|yesterday|this morning|last night|this evening|recently))?$"
	var hit := RegEx.create_from_string(pattern).search(" ".join(TradeParser.words_of(line)))
	return hit != null and not TradeIntent.mentioned(World.content, hit.get_string(1)).is_empty()


## Coroutine: Was die Satzmuster nicht kennen, deutet das Modell. Die Regeln prüfen den Vorschlag.
func _read_intent(player_text: String, previous: Dictionary) -> Dictionary:
	if player_text == GREETING or World.extractor_mode != "llm" or not TradeIntent.worth_asking(World.content, player_text, _last_item):
		return {}
	if previous.is_empty() and _work_question(player_text):
		return {}
	var goods := PackedStringArray()
	var bag: Dictionary = TradeRules.wallet(World.state, World.content, player_id)["items"]
	for item: String in bag:
		goods.append("%d x %s" % [bag[item], item])
	var shop: Dictionary = World.content.items["shops"].get(profile.id, {})
	var situation := "%s sells: %s. %s buys: %s.\nThe visitor carries: %s.\nGoods last talked about: %s.\nOpen offer: %s." % [
		profile.display_name, ", ".join(PackedStringArray(shop.get("sells", []))), profile.display_name, ", ".join(PackedStringArray(shop.get("buys", []))),
		"nothing" if goods.is_empty() else ", ".join(goods), "none" if _last_item.is_empty() else _last_item,
		"none" if previous.is_empty() else "%s %d x %s" % [previous["deal"], previous["quantity"], previous["item"]]]
	if not _last_lines.is_empty():
		situation += "\nJust before:\n" + _last_lines
	var turn := _turn
	var world := World.state
	var source := ScopedText.new(player_id, _current.bind(world, turn))
	var wish: Dictionary = await TradeIntent.read(source, World.content, player_text, profile.display_name, situation, _last_item, previous, bag)
	if _current(world, turn):
		_intent_busy = source.busy
	source.free()
	# Weltwechsel oder neue Nachricht während des Wartens: nichts mehr buchen
	return wish if turn == _turn and world == World.state else {}


## Merkt sich, worum es geht. Der Spieler hat Vorrang vor dem NPC, mehrere Waren sind unklar.
func _follow(player_text: String, say: String) -> void:
	if _settled_turn == _turn:
		_last_item = ""  # erledigt: ein weiteres "take it" darf nichts mehr auslösen
	else:
		for text: String in [say, player_text]:
			var goods := TradeIntent.mentioned(World.content, text)
			if goods.size() == 1 and (text == player_text or goods[0] != _settled_item):
				_last_item = goods[0]
	_last_lines = "Visitor: %s\n%s: %s" % [player_text, profile.display_name, say]


## Der NPC darf keine Übergabe und keinen Preis erfinden.
func _review(say: String, player_text: String) -> String:
	var goods := TradeIntent.mentioned(World.content, player_text)
	if goods.is_empty() and _trade_note.is_empty() and _last_item.is_empty():
		return ""
	for item in TradeIntent.mentioned(World.content, say) + [_last_item]:
		if not item.is_empty() and not item in goods:
			goods.append(item)
	var settled := _settled_item if _turn - _settled_turn <= 1 else ""
	if not settled.is_empty() and not settled in goods:
		goods.append(settled)
	return TradeTalk.problem(World.content, say, settled, _turn == _settled_turn or _trade_note.begins_with(ALREADY_DONE), TradeTalk.prices_for(World.state, World.content, profile.id, goods, _total, player_id))


func _haggle_note(wish: Dictionary, discount: int) -> String:
	if not wish.get("haggle", false):
		return ""
	if discount > 0:
		return " You were fond enough of the player to give %d percent off." % discount
	return " The player asked for a lower price, but you do not know them well enough, so you kept the usual price."


func _handle_gift(wish: Dictionary, item_name: String) -> String:
	var result: Dictionary = World.apply(player_id, {"cmd": "gift", "npc": profile.id, "item": wish["item"], "quantity": wish["quantity"]})
	World.play_log.write("gift %s x%d -> %s" % [wish["item"], wish["quantity"], "ok" if result["ok"] else result["reason"]])
	if result["ok"]:
		_settled_turn = _turn
		_settled_item = str(wish["item"])
		_receipt = "Gave %d × %s" % [wish["quantity"], item_name]
		if result.get("treated",false):
			_receipt += " · One bundle used for the fever"
			return "You received herbs and used one bundle for your fever. You are still recovering. Thank the visitor briefly."
		if result.get("handover",false):
			_receipt += " · Elda will take the grain home"
			return "The player gave you grain on your way to Bram. You can turn around and take a sack home. No coins changed hands. Thank them in your own words."
		return "The player just gave you %d x %s as a gift. You are touched and feel warmer towards them." % [wish["quantity"], item_name]
	if result.get("reason")=="full_herbs":
		_receipt = "No gift · No room for the herbs"
		return "You cannot keep that many herbs. The player kept them."
	if result.get("reason")=="full_pantry":
		_receipt = "No gift · Not enough room for the grain"
		return "You have no room for that much grain. The player kept it."
	_receipt = "No gift · Check your bag"
	return "The player wanted to give you %s but does not have it. Nothing was given." % item_name


## "I'll bring you bread": die Regeln halten das Versprechen fest, das Modell nimmt es nur zur Kenntnis.
func _handle_promise(promise: Dictionary) -> String:
	var result: Dictionary = World.apply(player_id, {"cmd": "promise", "npc": profile.id, "item": promise["item"], "quantity": promise["quantity"]})
	if not result.get("ok", false):
		return ""
	_receipt = "Promised %d × %s · See J" % [promise["quantity"], World.content.items["items"][promise["item"]]["name"]]
	return "The player just promised to bring you %d x %s soon. Accept it, and say you will hold them to it." % [promise["quantity"], World.content.items["items"][promise["item"]]["name"]]
