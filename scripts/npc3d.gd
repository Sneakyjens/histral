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
	_figure.rotation.y = PI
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
var overheard := false
var errand := ""
var _grain_pack: Node3D


func _make_pack() -> void:
	_grain_pack = Node3D.new()
	_figure.add_child(_grain_pack)
	_grain_pack.position = Vector3(0,1.18,0.209)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("b18c60")
	cloth.roughness = 1.0
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color("673f28")
	for ring in [[0.11,0.17,0.05,-0.225],[0.17,0.19,0.11,-0.145],[0.19,0.177,0.16,-0.01],[0.177,0.14,0.08,0.11],[0.14,0.057,0.07,0.185],[0.057,0.103,0.075,0.2575]]:
		var part := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = ring[0]
		mesh.top_radius = ring[1]
		mesh.height = ring[2]
		mesh.material = cloth
		mesh.cap_top = false
		part.mesh = mesh
		part.position.y = ring[3]
		part.scale.z = 0.79
		_grain_pack.add_child(part)
	for y in [0.217,0.229,-0.086,-0.072]:
		var tie := MeshInstance3D.new()
		var rope := TorusMesh.new()
		rope.inner_radius = 0.054 if y>0 else 0.18
		rope.outer_radius = rope.inner_radius+0.019
		rope.rings = 24
		rope.ring_segments = 8
		rope.material = cord
		tie.mesh = rope
		tie.position.y = y
		tie.scale.z = 0.79
		_grain_pack.add_child(tie)
	var straps := preload("res://scripts/art3d/village_mesh.gd").new()
	# beam zeichnet in der lokalen XY-Ebene, die Gurte verlaufen entlang Z.
	straps.frame = Transform3D(Basis(Vector3.UP,-PI/2),Vector3.ZERO)
	for x in [-0.13,0.13]:
		straps.beam(Vector3(0.07,0.01,x),Vector3(-0.25,0.22,x),0.025,0.04)
		straps.beam(Vector3(0.05,-0.14,x),Vector3(-0.23,-0.22,x),0.025,0.04)
	straps.finish(_grain_pack)


func set_errand(title: String, moving: bool, yaw: float) -> void:
	var carrying := title in ["Collecting grain","Carrying grain"]
	if carrying and _grain_pack == null:
		_make_pack()
	if _grain_pack != null:
		_grain_pack.visible = carrying
	errand = title
	_figure.set_moving(moving)
	_figure.set_move_speed(0.94 if moving else 1.0)
	if moving or title.is_empty():
		_facing = false
		_figure.set_talking(false)
		_figure.rotation.y = lerp_angle(_figure.rotation.y,yaw,minf(1.0,12.0*get_physics_process_delta_time())) if moving else yaw


func npc_id() -> String:
	return _actor.id


func _process(delta: float) -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and player.indoors:
		for tag in [_name_tag, _prompt, _cue, _bark]:
			tag.hide()
		return
	_turn_and_talk(box, delta)
	_name_tag.visible = player != null and global_position.distance_to(player.global_position) < 7.5 and (box == null or not box.is_open)
	if player != null:
		_name_tag.text = _actor.display_name + ("  ·  ill" if Economy.is_ill(World.state, _actor.id) else ("\n" + errand if not errand.is_empty() else ""))
	_name_tag.position.y = 2.38 if not errand.is_empty() else 2.15
	_prompt.position.y = _name_tag.position.y + (0.63 if not errand.is_empty() else 0.55)
	_prompt.visible = _chosen(player) and box != null and not box.is_open
	if box != null and box.is_open:
		_bark.hide()


func _unhandled_input(event: InputEvent) -> void:
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	var pause := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	if (journal != null and journal.visible) or (pause != null and pause.is_open()):
		return
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.indoors:
		return
	if event.is_action_pressed("interact") and _chosen(player) and _actor.interact():
		get_viewport().set_input_as_handled()


## Nur ein Gesprächsziel, wenn der Bote neben dem Empfänger steht.
func _chosen(player: Node3D) -> bool:
	if not _actor.in_range or player == null or player.indoors:
		return false
	for group in ["village_well","mill_scales"]:
		var station := get_tree().get_first_node_in_group(group)
		if station != null and station.can_use(player):
			return false
	var distance := global_position.distance_squared_to(player.global_position)
	for other in get_tree().get_nodes_in_group("npcs"):
		if other == self or not other is StaticBody3D or not other._actor.in_range:
			continue
		var d: float = other.global_position.distance_squared_to(player.global_position)
		if d < distance or (d == distance and other.get_index() < get_index()):
			return false
	return true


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
	_figure.set_expression(NpcView.mood(World.state,World.content,_actor.id,Net.local_player_id()))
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
	label.font = load(UiTheme.FONT_VOICE)
	label.text = text
	label.position.y = height
	label.pixel_size = 0.00465
	label.font_size = size
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	label.render_priority = 1
	return label


## Im Gespräch dreht sich der NPC zum Spieler und bewegt sich beim Sprechen; danach zurück.
func _turn_and_talk(box: DialogueBox, delta: float) -> void:
	var talking_with_me: bool = box != null and box.is_open and box.focus_3d == self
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
	elif overheard:
		_figure.set_talking(true)
	elif not errand.is_empty():
		_figure.set_talking(false)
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
