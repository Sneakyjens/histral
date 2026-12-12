extends StaticBody3D
## NPC in 3D: nur Darstellung (Figur, Schilder über dem Kopf).
## Das Verhalten steckt im NpcActor, den 2D und 3D gemeinsam nutzen.

@export_file("*.json") var data_path: String = ""

const ZONE_RADIUS := 1.4  # 2D: 70 Pixel
const NOTICE_RANGE := 5.5  # so nah bemerkt der NPC den Spieler und schaut hin

var _actor := NpcActor.new()
var _brain: NpcBrain:
	get:
		return _actor.brain

var _figure := Figure3D.new()
var _prompt := _label("E: talk", 2.7, 36)
var _name_tag := _label("", 2.15, 40)
var _cue := _label("!", 2.7, 64)
var _bark := _label("", 3.7, 36)


func _ready() -> void:
	add_to_group("npcs")
	add_child(_actor)
	_actor.load_profile(data_path)
	_figure.color = _actor.color
	_figure.character = _actor.id
	add_child(_figure)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.2
	shape.shape = capsule
	shape.position.y = 0.6
	add_child(shape)
	_build_zone()
	_name_tag.text = _actor.display_name
	_prompt.hide()
	_cue.hide()
	_cue.position.x = 0.5
	_cue.modulate = Color(1, 0.85, 0.3)
	_bark.hide()
	_bark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bark.width = 560.0
	_bark.modulate = Color(1, 0.96, 0.82)
	for label: Label3D in [_prompt, _name_tag, _cue, _bark]:
		add_child(label)
	_actor.mood_changed.connect(_show_mood)
	_actor.news_heard.connect(_show_cue)
	_actor.barked.connect(_show_bark)
	_show_mood()


var _base_yaw := 0.0
var _facing := false


func npc_id() -> String:
	return _actor.id


func _process(delta: float) -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	_turn_and_talk(box, delta)
	_prompt.visible = _actor.in_range and box != null and not box.is_open
	if box != null and box.is_open:
		_bark.hide()


func _unhandled_input(event: InputEvent) -> void:
	if _actor.in_range and event.is_action_pressed("interact") and _actor.interact():
		get_viewport().set_input_as_handled()


func _build_zone() -> void:
	var zone := Area3D.new()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = ZONE_RADIUS
	shape.shape = sphere
	zone.add_child(shape)
	add_child(zone)
	zone.body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_actor.player_entered())
	zone.body_exited.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_actor.player_exited())


func _show_mood() -> void:
	_name_tag.modulate = Color(1.0, 0.35, 0.3) if _actor.is_hostile() else Color.WHITE


func _show_cue() -> void:
	_cue.show()
	get_tree().create_timer(3.0).timeout.connect(_cue.hide)


func _show_bark(line: String) -> void:
	_bark.text = line
	_bark.show()
	get_tree().create_timer(3.0).timeout.connect(_bark.hide)


static func _label(text: String, height: float, size: int) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position.y = height
	label.pixel_size = 0.0045
	label.font_size = size
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 1
	return label


## Im Gespräch dreht sich der NPC zum Spieler und bewegt sich beim Sprechen; danach zurück.
func _turn_and_talk(box: DialogueBox, delta: float) -> void:
	var talking_with_me: bool = box != null and box.is_open and _actor.in_range
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if talking_with_me and player != null:
		if not _facing:
			_facing = true
			_base_yaw = _figure.rotation.y
		var offset := player.global_position - global_position
		var target := atan2(-offset.x, -offset.z)
		_figure.rotation.y = lerp_angle(_figure.rotation.y, target, minf(1.0, 6.0 * delta))
		var speech := get_tree().get_first_node_in_group("speech_player") as SpeechPlayer
		_figure.set_talking(speech != null and speech.is_speaking())
	elif player != null and player.global_position.distance_to(global_position) < NOTICE_RANGE:
		# Ohne Gespräch: schaut dem Vorbeigehenden nach; wer wütend ist, dreht sich weg
		if not _facing:
			_facing = true
			_base_yaw = _figure.rotation.y
		var away := -1.0 if _actor.is_hostile() else 1.0
		var offset := (player.global_position - global_position) * away
		_figure.rotation.y = lerp_angle(_figure.rotation.y, atan2(-offset.x, -offset.z), minf(1.0, 2.5 * delta))
		_figure.set_talking(false)
	elif _facing:
		_figure.rotation.y = lerp_angle(_figure.rotation.y, _base_yaw, minf(1.0, 3.0 * delta))
		_figure.set_talking(false)
		if absf(angle_difference(_figure.rotation.y, _base_yaw)) < 0.02:
			_facing = false
