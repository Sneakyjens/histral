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
	brain.attitude = (NpcView.attitude_text(World.state, World.content, npc_id, player_id) + " " + _quest_text).strip_edges()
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
