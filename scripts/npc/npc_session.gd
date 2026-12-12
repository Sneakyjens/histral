class_name NpcSession
extends RefCounted
## Gespräch EINES Spielers mit EINEM NPC (Server-Teil, ohne Oberfläche).
## Hält das Gehirn (Satzverlauf, Namensgedächtnis) und zählt Antworten und
## erzählte Behauptungen. Ändert die Welt nur über World.
## Beim Koop läuft eine Session pro Spieler und NPC beim Host.

const GREETING := "Hello."  # erste Zeile des Spielers, wenn er den NPC anspricht

var profile: NpcProfile
var player_id: String
var brain: NpcBrain = null

var _replies := 0  # Antworten in diesem Gespräch (feindselige brechen ab)
var _claims_told := 0
var _quest_text := ""  # Auftragssatz für den Prompt, gilt für dieses Gespräch
var _trade_note := ""  # Ergebnis eines Handels in der letzten Nachricht, nur für die nächste Antwort


func _init(p_profile: NpcProfile, p_player_id: String) -> void:
	profile = p_profile
	player_id = p_player_id
	if profile.has_brain():
		brain = NpcBrain.new(profile.display_name, profile.persona, profile.speech_style, profile.fallback_lines)


func is_hostile() -> bool:
	return NpcView.mood(World.state, World.content, profile.id, player_id) == "hostile"


## Neues Gespräch beginnen (nur mit KI-Gehirn).
func begin() -> void:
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
	brain.player_name = World.state.player_name(npc_id, player_id)
	brain.knowledge = NpcView.knowledge_text(World.state, World.content, npc_id)
	_trade_note = _handle_trade(player_text)
	_trade_note = " ".join([_trade_note, _handle_promise(player_text), Interrogation.note(World.state, World.content, npc_id, player_id, player_text)]).strip_edges()
	brain.attitude = " ".join([NpcView.attitude_text(World.state, World.content, npc_id, player_id), _quest_text, TradeRules.shop_text(World.content, npc_id, World.state), SituationRules.prompt_text(World.state, World.content, npc_id), Fauna.facts_text(World.state, npc_id), PromiseRules.prompt_text(World.state, World.content, npc_id, player_id), _trade_note]).strip_edges()
	var reply: Dictionary = await brain.ask(AI.text, player_text)
	if not brain.player_name.is_empty():
		World.apply(player_id, {"cmd": "learn_name", "npc": npc_id, "name": brain.player_name})
	if player_text != GREETING:
		World.apply(player_id, {"cmd": "note_said", "npc": npc_id, "said": player_text})
	World.play_log.write(npc_id + PlayLog.SAID + player_text)
	World.play_log.write(npc_id + PlayLog.REPLIED + str(reply["say"]) + (PlayLog.FALLBACK if reply["fallback"] else ""))
	_replies += 1
	var hostile := is_hostile()
	# Wer wütend ist, lässt sich nicht lange ausfragen
	var goes_on := not hostile or _replies < int(World.content.rules["hostile_replies"])
	return {"say": str(reply["say"]), "fallback": reply["fallback"], "goes_on": goes_on, "hostile": hostile}


## Coroutine, läuft nach der Antwort: Hat der Spieler etwas erzählt, das weiterwandern kann?
func listen_for_rumor(player_text: String) -> void:
	if _claims_told >= int(World.content.rules["max_claims_per_conversation"]):
		return
	var claim: Dictionary = await ClaimExtractor.extract(AI.text, World.content, player_text, World.extractor_mode, profile.id)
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
	var wish := TradeParser.parse(World.content, player_text)
	if wish.is_empty():
		return ""
	var item_name: String = World.content.items["items"][wish["item"]]["name"]
	if wish["deal"] == "gift":
		return _handle_gift(wish, item_name)
	var discount := TradeRules.haggle_discount(World.state, World.content, profile.id, player_id) if wish.get("haggle", false) else 0
	var result: Dictionary = World.apply(player_id, {"cmd": "trade", "npc": profile.id, "deal": wish["deal"], "item": wish["item"], "quantity": wish["quantity"], "discount": discount})
	World.play_log.write("trade %s %s x%d -> %s" % [wish["deal"], wish["item"], wish["quantity"], "ok" if result["ok"] else result["reason"]])
	if result["ok"]:
		var verb := "sold the player" if wish["deal"] == "buy" else "bought from the player"
		return "You just %s %d x %s for %d coins. The deal is done." % [verb, wish["quantity"], item_name, result["cost"]] + _haggle_note(wish, discount)
	match str(result["reason"]):
		"no_coins":
			return "The player wanted to buy %s but cannot afford it. Refuse politely; nothing was sold." % item_name
		"no_items":
			return "The player wanted to sell %s but does not have it. Nothing was bought." % item_name
		"hostile":
			return "You refuse to trade with the player because you are angry. Nothing was exchanged."
		"sold_out":
			return "You are sold out of %s right now. Nothing was sold; say so and suggest coming back later." % item_name
		"npc_poor":
			return "You cannot afford to buy %s because your cash box is nearly empty. Nothing was bought." % item_name
		"npc_full":
			return "You have all the %s you can store. Nothing was bought." % item_name
		"ill":
			return "You are ill and not trading today. Nothing was exchanged."
		"not_traded":
			return "You do not trade %s. Nothing was exchanged." % item_name
	return "The deal did not happen. Nothing was exchanged."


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
		return "The player just gave you %d x %s as a gift. You are touched and feel warmer towards them." % [wish["quantity"], item_name]
	return "The player wanted to give you %s but does not have it. Nothing was given." % item_name


## "I'll bring you bread": die Regeln halten das Versprechen fest, das Modell nimmt es nur zur Kenntnis.
func _handle_promise(player_text: String) -> String:
	var promise := PromiseRules.parse(World.content, player_text)
	if promise.is_empty():
		return ""
	var result: Dictionary = World.apply(player_id, {"cmd": "promise", "npc": profile.id, "item": promise["item"], "quantity": promise["quantity"]})
	if not result.get("ok", false):
		return ""
	return "The player just promised to bring you %d x %s soon. Accept it, and say you will hold them to it." % [promise["quantity"], World.content.items["items"][promise["item"]]["name"]]
