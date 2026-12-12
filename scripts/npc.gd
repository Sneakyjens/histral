extends StaticBody2D
## NPC in 2D: nur Darstellung (Figur, Namensschild, "!", Zuruf).
## Das Verhalten steckt im NpcActor, den 2D und 3D gemeinsam nutzen.

@export_file("*.json") var data_path: String = ""

var _actor := NpcActor.new()
var _brain: NpcBrain:  # Tests greifen darauf zu
	get:
		return _actor.brain

@onready var _prompt: Label = $Prompt
@onready var _zone: Area2D = $InteractZone
@onready var _name_tag: Label = $NameTag
@onready var _body: Figure = $Body
@onready var _cue: Label = $Cue
@onready var _bark: Label = $Bark


func _ready() -> void:
	add_child(_actor)
	_actor.load_profile(data_path)
	_prompt.hide()
	_name_tag.text = _actor.display_name
	_body.color = _actor.color
	_actor.mood_changed.connect(_show_mood)
	_actor.news_heard.connect(_show_cue)
	_actor.barked.connect(_show_bark)
	_show_mood()
	_zone.body_entered.connect(_on_body_entered)
	_zone.body_exited.connect(_on_body_exited)


func _process(_delta: float) -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	_prompt.visible = _actor.in_range and box != null and not box.is_open
	if box != null and box.is_open:
		_bark.hide()


func _unhandled_input(event: InputEvent) -> void:
	if _actor.in_range and event.is_action_pressed("interact") and _actor.interact():
		get_viewport().set_input_as_handled()


func _show_mood() -> void:
	_name_tag.modulate = Color(1.0, 0.35, 0.3) if _actor.is_hostile() else Color.WHITE


func _show_cue() -> void:
	_cue.show()
	get_tree().create_timer(3.0).timeout.connect(_cue.hide)


func _show_bark(line: String) -> void:
	_bark.text = line
	_bark.show()
	get_tree().create_timer(3.0).timeout.connect(_bark.hide)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_actor.player_entered()


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_actor.player_exited()
