extends StaticBody2D
## NPC. Mit Persönlichkeit im Profil spricht er über die KI (NpcBrain) und
## führt ein Gespräch; sonst zeigt er feste Zeilen aus der JSON-Datei.

@export_file("*.json") var data_path: String = ""

const GREETING := "Hello."  # erste Zeile des Spielers, wenn er den NPC anspricht

var _display_name := "???"
var _voice := "default"  # logische Stimme, Zuordnung steht in config/ai.cfg
var _lines: Array[String] = []
var _brain: NpcBrain = null
var _player_in_range := false
var _conversation_id := -1
var _id := ""  # Kennung in der Welt (WorldState)
var _color := Color(0.35, 0.5, 0.9)
var _replies := 0  # Antworten in diesem Gespräch (feindselige brechen ab)
var _claims_told := 0

@onready var _prompt: Label = $Prompt
@onready var _zone: Area2D = $InteractZone
@onready var _name_tag: Label = $NameTag
@onready var _body: Figure = $Body
@onready var _cue: Label = $Cue
@onready var _bark: Label = $Bark

var _facts_known := 0
var _next_bark_msec := 0  # Pause zwischen Zurufen


func _ready() -> void:
	_load_data()
	_prompt.hide()
	_name_tag.text = _display_name
	_body.color = _color
	_facts_known = _fact_count()
	World.changed.connect(_on_world_changed)
	_show_mood()
	_zone.body_entered.connect(_on_body_entered)
	_zone.body_exited.connect(_on_body_exited)


func _process(_delta: float) -> void:
	var box := _get_box()
	_prompt.visible = _player_in_range and box != null and not box.is_open
	if box != null and box.is_open:
		_bark.hide()


func _unhandled_input(event: InputEvent) -> void:
	if not _player_in_range or not event.is_action_pressed("interact"):
		return
	var box := _get_box()
	if box == null or box.is_open:
		return
	get_viewport().set_input_as_handled()
	if _brain != null:
		_start_conversation(box)
	else:
		box.open(_display_name, _lines)


func _start_conversation(box: DialogueBox) -> void:
	if not box.message_submitted.is_connected(_on_player_message):
		box.message_submitted.connect(_on_player_message)
	_brain.begin_conversation()
	# Erinnerung festhalten, bevor dieses Gespräch dazuzählt
	_brain.past_talk = NpcView.past_talk_text(World.state, World.content, _id, World.PLAYER_ID)
	World.begin_encounter(_id)
	_replies = 0
	_claims_told = 0
	_conversation_id = box.open_thinking(_display_name)
	box.set_speaker_hostile(_is_hostile())
	await _reply_to(_conversation_id, GREETING)


func _on_player_message(conversation_id: int, text: String) -> void:
	# Nachrichten aus fremden oder alten Gesprächen ignorieren
	if conversation_id != _conversation_id:
		return
	await _reply_to(conversation_id, text)


func _reply_to(conversation_id: int, player_text: String) -> void:
	_brain.player_name = World.state.player_name(_id, World.PLAYER_ID)
	_brain.knowledge = NpcView.knowledge_text(World.state, World.content, _id)
	_brain.attitude = NpcView.attitude_text(World.state, World.content, _id, World.PLAYER_ID)
	var reply: Dictionary = await _brain.ask(AI.text, player_text)
	if not _brain.player_name.is_empty():
		World.learn_player_name(_id, _brain.player_name)
	if player_text != GREETING:
		World.note_said(_id, player_text)
	World.play_log.write(_id + PlayLog.SAID + player_text)
	World.play_log.write(_id + PlayLog.REPLIED + str(reply["say"]) + (PlayLog.FALLBACK if reply["fallback"] else ""))
	_show_reply(conversation_id, str(reply["say"]))
	if player_text != GREETING:
		await _listen_for_rumor(player_text)


func _show_reply(conversation_id: int, say: String) -> void:
	var box := _get_box()
	if box == null or not box.is_open or box.conversation_id() != conversation_id:
		return
	_replies += 1
	# Wer wütend ist, lässt sich nicht lange ausfragen
	var goes_on := not _is_hostile() or _replies < int(World.content.rules["hostile_replies"])
	box.set_speaker_hostile(_is_hostile())
	box.show_reply(conversation_id, say, goes_on)
	var speaker := get_tree().get_first_node_in_group("speech_player") as SpeechPlayer
	if speaker != null:
		speaker.say(say, _voice)


## Läuft nach der Antwort: Hat der Spieler etwas erzählt, das weiterwandern kann?
func _listen_for_rumor(player_text: String) -> void:
	if _claims_told >= int(World.content.rules["max_claims_per_conversation"]):
		return
	var claim: Dictionary = await ClaimExtractor.extract(AI.text, World.content, player_text, World.extractor_mode, _id)
	World.play_log.write(_id + PlayLog.RUMOR + (str(claim) if not claim.is_empty() else PlayLog.NO_RUMOR))
	if claim.is_empty():
		return
	_claims_told += 1
	World.player_tells(_id, claim)


func _is_hostile() -> bool:
	return NpcView.mood(World.state, World.content, _id, World.PLAYER_ID) == "hostile"


func _on_world_changed() -> void:
	_show_mood()
	var count := _fact_count()
	# "!" über dem Kopf: Dieser NPC hat gerade etwas Neues gehört
	if count > _facts_known:
		_cue.show()
		get_tree().create_timer(3.0).timeout.connect(_cue.hide)
	_facts_known = count


func _fact_count() -> int:
	return World.state.knowledge.get(_id, {}).size()


func _show_mood() -> void:
	_name_tag.modulate = Color(1.0, 0.35, 0.3) if _is_hostile() else Color.WHITE


func _load_data() -> void:
	if data_path.is_empty():
		return
	var file := FileAccess.open(data_path, FileAccess.READ)
	if file == null:
		push_error("NPC data not found: " + data_path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return
	_display_name = str(parsed.get("name", "???"))
	_id = str(parsed.get("id", _display_name.to_lower()))
	_color = Color(str(parsed.get("color", "5980e6")))
	_voice = str(parsed.get("voice", "default"))
	for line in parsed.get("lines", []):
		_lines.append(str(line))
	var persona := str(parsed.get("persona", ""))
	if not persona.is_empty():
		var fallbacks: Array[String] = []
		for line in parsed.get("fallback_lines", []):
			fallbacks.append(str(line))
		_brain = NpcBrain.new(_display_name, persona, str(parsed.get("speech_style", "")), fallbacks)


func _get_box() -> DialogueBox:
	return get_tree().get_first_node_in_group("dialogue_box") as DialogueBox


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true
		_call_out()


## Zuruf, wenn der Spieler vorbeikommt: Das Tal zeigt, dass es sich erinnert.
func _call_out() -> void:
	var box := _get_box()
	if box == null or box.is_open or Time.get_ticks_msec() < _next_bark_msec:
		return
	var line := World.bark(_id)
	if line.is_empty():
		return
	_next_bark_msec = Time.get_ticks_msec() + int(World.content.rules["bark_cooldown_seconds"]) * 1000
	_bark.text = line
	_bark.show()
	get_tree().create_timer(3.0).timeout.connect(_bark.hide)
	var speaker := get_tree().get_first_node_in_group("speech_player") as SpeechPlayer
	if speaker != null:
		speaker.say(line, _voice)


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false
