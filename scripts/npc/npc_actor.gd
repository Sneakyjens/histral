class_name NpcActor
extends Node
## Verhalten eines NPCs ohne Darstellung: Profil laden, Gespräch führen,
## Gerüchte hören, im Vorbeigehen rufen. Die Darstellung (2D oder 3D) hört
## nur auf die Signale und meldet, wenn der Spieler in Reichweite kommt.

## Stimmung hat sich geändert (Name färben)
signal mood_changed
## Der NPC hat gerade Neues gehört ("!" zeigen)
signal news_heard
## Der NPC ruft dem Spieler etwas zu
signal barked(line: String)

const GREETING := "Hello."  # erste Zeile des Spielers, wenn er den NPC anspricht

var id := ""  # Kennung in der Welt (WorldState)
var display_name := "???"
var color := Color(0.35, 0.5, 0.9)
var brain: NpcBrain = null
var in_range := false
var player_id := World.LOCAL_PLAYER_ID  # in Etappe 2/3 je Spieler eigene Sitzung

var _voice := "default"  # logische Stimme, Zuordnung steht in config/ai.cfg
var _lines: Array[String] = []
var _conversation_id := -1
var _replies := 0  # Antworten in diesem Gespräch (feindselige brechen ab)
var _claims_told := 0
var _facts_known := 0
var _next_bark_msec := 0  # Pause zwischen Zurufen


func _ready() -> void:
	_facts_known = _fact_count()
	World.changed.connect(_on_world_changed)


func load_profile(data_path: String) -> void:
	if data_path.is_empty():
		return
	var file := FileAccess.open(data_path, FileAccess.READ)
	if file == null:
		push_error("NPC data not found: " + data_path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	display_name = str(parsed.get("name", "???"))
	id = str(parsed.get("id", display_name.to_lower()))
	color = Color(str(parsed.get("color", "5980e6")))
	_voice = str(parsed.get("voice", "default"))
	for line in parsed.get("lines", []):
		_lines.append(str(line))
	var persona := str(parsed.get("persona", ""))
	if not persona.is_empty():
		var fallbacks: Array[String] = []
		for line in parsed.get("fallback_lines", []):
			fallbacks.append(str(line))
		brain = NpcBrain.new(display_name, persona, str(parsed.get("speech_style", "")), fallbacks)
	_facts_known = _fact_count()


func is_hostile() -> bool:
	return NpcView.mood(World.state, World.content, id, player_id) == "hostile"


func player_entered() -> void:
	in_range = true
	_call_out()


func player_exited() -> void:
	in_range = false


## Taste E: Gespräch beginnen. Gibt true zurück, wenn die Eingabe verbraucht ist.
func interact() -> bool:
	var box := _get_box()
	if not in_range or box == null or box.is_open:
		return false
	if brain != null:
		_start_conversation(box)
	else:
		box.open(display_name, _lines)
	return true


func _start_conversation(box: DialogueBox) -> void:
	if not box.message_submitted.is_connected(_on_player_message):
		box.message_submitted.connect(_on_player_message)
	brain.begin_conversation()
	# Erinnerung festhalten, bevor dieses Gespräch dazuzählt
	brain.past_talk = NpcView.past_talk_text(World.state, World.content, id, player_id)
	World.begin_encounter(player_id, id)
	_replies = 0
	_claims_told = 0
	_conversation_id = box.open_thinking(display_name)
	box.set_speaker_hostile(is_hostile())
	await _reply_to(_conversation_id, GREETING)


func _on_player_message(conversation_id: int, text: String) -> void:
	# Nachrichten aus fremden oder alten Gesprächen ignorieren
	if conversation_id != _conversation_id:
		return
	await _reply_to(conversation_id, text)


func _reply_to(conversation_id: int, player_text: String) -> void:
	brain.player_name = World.state.player_name(id, player_id)
	brain.knowledge = NpcView.knowledge_text(World.state, World.content, id)
	brain.attitude = NpcView.attitude_text(World.state, World.content, id, player_id)
	var reply: Dictionary = await brain.ask(AI.text, player_text)
	if not brain.player_name.is_empty():
		World.learn_player_name(player_id, id, brain.player_name)
	if player_text != GREETING:
		World.note_said(player_id, id, player_text)
	World.play_log.write(id + PlayLog.SAID + player_text)
	World.play_log.write(id + PlayLog.REPLIED + str(reply["say"]) + (PlayLog.FALLBACK if reply["fallback"] else ""))
	_show_reply(conversation_id, str(reply["say"]))
	if player_text != GREETING:
		await _listen_for_rumor(player_text)


func _show_reply(conversation_id: int, say: String) -> void:
	var box := _get_box()
	if box == null or not box.is_open or box.conversation_id() != conversation_id:
		return
	_replies += 1
	# Wer wütend ist, lässt sich nicht lange ausfragen
	var goes_on := not is_hostile() or _replies < int(World.content.rules["hostile_replies"])
	box.set_speaker_hostile(is_hostile())
	box.show_reply(conversation_id, say, goes_on)
	_speak(say)


## Läuft nach der Antwort: Hat der Spieler etwas erzählt, das weiterwandern kann?
func _listen_for_rumor(player_text: String) -> void:
	if _claims_told >= int(World.content.rules["max_claims_per_conversation"]):
		return
	var claim: Dictionary = await ClaimExtractor.extract(AI.text, World.content, player_text, World.extractor_mode, id)
	World.play_log.write(id + PlayLog.RUMOR + (str(claim) if not claim.is_empty() else PlayLog.NO_RUMOR))
	if claim.is_empty():
		return
	_claims_told += 1
	World.player_tells(player_id, id, claim)


## Zuruf, wenn der Spieler vorbeikommt: Das Tal zeigt, dass es sich erinnert.
func _call_out() -> void:
	var box := _get_box()
	if box == null or box.is_open or Time.get_ticks_msec() < _next_bark_msec:
		return
	var line := World.bark(player_id, id)
	if line.is_empty():
		return
	_next_bark_msec = Time.get_ticks_msec() + int(World.content.rules["bark_cooldown_seconds"]) * 1000
	barked.emit(line)
	_speak(line)


func _on_world_changed() -> void:
	mood_changed.emit()
	var count := _fact_count()
	if count > _facts_known:
		news_heard.emit()
	_facts_known = count


func _fact_count() -> int:
	return World.state.knowledge.get(id, {}).size()


func _speak(text: String) -> void:
	var speaker := get_tree().get_first_node_in_group("speech_player") as SpeechPlayer
	if speaker != null:
		speaker.say(text, _voice)


func _get_box() -> DialogueBox:
	return get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
