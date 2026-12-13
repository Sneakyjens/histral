class_name NpcActor
extends Node
## Client-Teil eines NPCs ohne Darstellung (2D/3D): zeigt Gespräch und Zurufe
## für den LOKALEN Spieler. Die Gesprächslogik liegt in NpcSession (pro Spieler),
## die festen Daten in NpcProfile. Die Darstellung hört nur auf die Signale und
## meldet, wenn der Spieler in Reichweite kommt.

## Stimmung hat sich geändert (Name färben)
signal mood_changed
## Der NPC hat gerade Neues gehört ("!" zeigen)
signal news_heard
## Der NPC ruft dem Spieler etwas zu
signal barked(line: String)

const GREETING := NpcSession.GREETING

var profile: NpcProfile = null
var id := ""  # Kennung in der Welt (WorldState)
var display_name := "???"
var color := Color(0.35, 0.5, 0.9)
var brain: NpcBrain = null  # Gehirn der Sitzung des lokalen Spielers (Tests greifen darauf zu)
var in_range := false
var player_id: String:
	get:
		return Net.local_player_id()

var _session: NpcSession = null
var _conversation_id := -1
var _facts_known := 0
var _next_bark_msec := 0  # Pause zwischen Zurufen


func _ready() -> void:
	_facts_known = _fact_count()
	World.changed.connect(_on_world_changed)
	Net.talk_reply.connect(_on_remote_reply)
	Net.talk_bark.connect(_on_remote_bark)


func load_profile(data_path: String) -> void:
	if data_path.is_empty():
		return
	profile = NpcProfile.load_file(data_path)
	if profile == null:
		return
	id = profile.id
	display_name = profile.display_name
	color = profile.color
	_session = NpcSession.new(profile, World.LOCAL_PLAYER_ID)
	brain = _session.brain
	_facts_known = _fact_count()


## Kurzer Satz zur Haltung gegenueber dem Spieler fuer das Dialogfeld
func relation_text() -> String:
	match NpcView.mood(World.state, World.content, id, player_id):
		"hostile":
			return "angry with you"
		"warm":
			return "warm toward you"
	return ""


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
	if not in_range or box == null or box.is_open or profile == null:
		return false
	box.focus_3d = get_parent() as Node3D
	if _session.brain != null:
		_start_conversation(box)
	else:
		box.open(display_name, profile.lines)
	return true


func _start_conversation(box: DialogueBox) -> void:
	if not box.message_submitted.is_connected(_on_player_message):
		box.message_submitted.connect(_on_player_message)
	if _is_client():
		_conversation_id = box.open_thinking(display_name)
		Net.talk_begin(id)
		return
	_session.begin()
	_conversation_id = box.open_thinking(display_name)
	box.set_speaker_hostile(is_hostile())
	box.set_relation(relation_text())
	await _reply_to(_conversation_id, GREETING)


func _on_player_message(conversation_id: int, text: String) -> void:
	# Nachrichten aus fremden oder alten Gesprächen ignorieren
	if conversation_id != _conversation_id:
		return
	await _reply_to(conversation_id, text)


func _reply_to(conversation_id: int, player_text: String) -> void:
	if _is_client():
		Net.talk_say(id, player_text)  # Antwort kommt über _on_remote_reply
		return
	var reply: Dictionary = await _session.reply_to(player_text)
	if reply.get("discard", false) or not is_inside_tree():
		return
	_show_reply(conversation_id, reply)
	if player_text != GREETING and not reply.get("withdrawn", false):
		await _session.listen_for_rumor(player_text)


func _show_reply(conversation_id: int, reply: Dictionary) -> void:
	var box := _get_box()
	if box == null or not box.is_open or box.conversation_id() != conversation_id:
		return
	box.set_speaker_hostile(reply["hostile"])
	box.set_relation(relation_text())
	box.show_reply(conversation_id, reply["say"], reply["goes_on"])
	box.set_receipt(str(reply.get("receipt", "")))
	_speak(reply["say"])


## Zuruf, wenn der Spieler vorbeikommt: Das Tal zeigt, dass es sich erinnert.
func _call_out() -> void:
	var box := _get_box()
	if _session == null or box == null or box.is_open or Time.get_ticks_msec() < _next_bark_msec:
		return
	if _is_client():
		_next_bark_msec = Time.get_ticks_msec() + int(World.content.rules["bark_cooldown_seconds"]) * 1000
		Net.talk_request_bark(id)
		return
	var line := _session.bark()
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
	if _is_client():
		return  # die Stimme kommt vom Host
	var speaker := get_tree().get_first_node_in_group("speech_player") as SpeechPlayer
	if speaker != null:
		speaker.say(text, profile.voice)


func _get_box() -> DialogueBox:
	return get_tree().get_first_node_in_group("dialogue_box") as DialogueBox


# --- Koop-Client: Sitzung läuft beim Host, hier kommt nur die Antwort an ---

func _is_client() -> bool:
	return Net.role == Net.Role.CLIENT


func _on_remote_reply(reply: Dictionary) -> void:
	if str(reply.get("npc", "")) != id:
		return
	_show_reply(_conversation_id, reply)


func _on_remote_bark(npc: String, line: String) -> void:
	if npc != id:
		return
	barked.emit(line)
	_speak(line)
