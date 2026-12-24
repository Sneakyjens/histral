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
var _name_tag := _label("", 2.06, 38)
var _cue := _label("!", 2.6, 64)
var _bark := _label("", 3.4, 36)


func _ready() -> void:
	add_to_group("npcs")
	add_to_group("actions")
	position.y = Terrain3D.base_height(position.x, position.z)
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
	_cue.hide()
	_cue.position.x = 0.5
	_cue.modulate = UiTheme.SUN
	_bark.hide()
	_bark.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bark.width = 560.0
	for label: Label3D in [_name_tag, _cue, _bark]:
		add_child(label)
	_actor.mood_changed.connect(_show_mood)
	_actor.news_heard.connect(_show_cue)
	_actor.barked.connect(_show_bark)
	_show_mood()


var _rest_yaw := PI  # Blickrichtung am eigenen Platz
var _stand_yaw := NAN  # Blickrichtung bei einem Halt unterwegs
var _turning := false
var _settled := 0.0
var _look_side := 1.0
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
	for mat in [cloth,cord]:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var sack := MeshInstance3D.new()
	sack.mesh = _sack_mesh()
	sack.material_override = cloth
	_grain_pack.add_child(sack)
	for y in [0.217,0.229,-0.086,-0.072]:
		var tie := MeshInstance3D.new()
		var rope := TorusMesh.new()
		rope.inner_radius = 0.054 if y>0 else 0.19
		rope.outer_radius = rope.inner_radius+0.019
		rope.rings = 24
		rope.ring_segments = 8
		rope.material = cord
		tie.mesh = rope
		tie.position.y = y
		tie.scale.z = 0.79
		_grain_pack.add_child(tie)
	# Verlauf an Eldas Oberkörper gemessen (Stand und Gang), mit etwa einem Zentimeter Abstand.
	for side in [-1.0,1.0]:
		var path: Array[Vector3] = []
		for p in [Vector3(0.08,1.3,0.2),Vector3(0.095,1.35,0.11),Vector3(0.1,1.385,0.065),Vector3(0.1,1.4,0.02),Vector3(0.1,1.39,-0.025),
			Vector3(0.1,1.35,-0.058),Vector3(0.1,1.31,-0.08),Vector3(0.1,1.26,-0.093),Vector3(0.102,1.205,-0.092),Vector3(0.112,1.15,-0.062),
			Vector3(0.132,1.105,-0.015),Vector3(0.139,1.075,0.04),Vector3(0.125,1.055,0.1),Vector3(0.1,1.04,0.18)]:
			path.append(Vector3(p.x*side,p.y,p.z)-_grain_pack.position)
		var strap := MeshInstance3D.new()
		strap.mesh = _strap_mesh(path)
		strap.material_override = cord
		_grain_pack.add_child(strap)


## Ein Stück Tuch: unten schwer, oben gerafft, zum Rücken hin flach.
static func _sack_mesh() -> ArrayMesh:
	var profile := [Vector2(0.0,-0.236),Vector2(0.09,-0.232),Vector2(0.15,-0.207),Vector2(0.186,-0.15),Vector2(0.187,-0.079),Vector2(0.197,-0.02),
		Vector2(0.186,0.055),Vector2(0.155,0.12),Vector2(0.105,0.172),Vector2(0.064,0.205),Vector2(0.053,0.223),Vector2(0.066,0.243),Vector2(0.088,0.268),Vector2(0.1,0.288)]
	var rows := (profile.size()-1)*3
	var turns := 48
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows+1:
		var i := mini(row/3,profile.size()-2)
		var at: Vector2 = profile[i].cubic_interpolate(profile[i+1],profile[maxi(i-1,0)],profile[mini(i+2,profile.size()-1)],row/3.0-i)
		# Falten laufen zur Schnur hin zusammen, der Bauch bleibt nur leicht uneben.
		var gather := smoothstep(0.03,0.19,at.y)
		for turn in turns+1:
			var angle := TAU*(turn%turns)/turns
			var fold := 0.012*sin(2*angle+at.y*9)+0.014*sin(5*angle+1.3)+gather*0.085*sin(11*angle+0.6*sin(3*angle))
			var radius := maxf(at.x,0)*(1+fold)
			var z := cos(angle)*radius
			var sag := 0.014*sin(3*angle+0.8)*smoothstep(0.23,0.29,at.y)
			st.add_vertex(Vector3(sin(angle)*radius,at.y+sag,z*(0.8 if z>0 else 0.58)))
	for row in rows:
		for turn in turns:
			var a := row*(turns+1)+turn
			var b := a+turns+1
			for index in [a,b,a+1,a+1,b,b+1]:
				st.add_index(index)
	st.generate_normals()
	return st.commit()


static func _strap_mesh(points: Array[Vector3]) -> ArrayMesh:
	var line: Array[Vector3] = []
	for i in points.size()-1:
		for part in 4:
			line.append(points[i].cubic_interpolate(points[i+1],points[maxi(i-1,0)],points[mini(i+2,points.size()-1)],part/4.0))
	line.append(points.back())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var rings := []
	for i in line.size():
		var along := (line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
		# Die flache Seite liegt am Körper, dessen Mitte vor dem Sack liegt.
		var out := (line[i]-Vector3(line[i].x*0.5,0.03,-0.209)).slide(along).normalized()
		var wide := along.cross(out)*0.018
		out *= 0.006
		rings.append([line[i]-wide-out,line[i]-wide+out,line[i]+wide+out,line[i]+wide-out])
	for i in rings.size()-1:
		for k in 4:
			var n := (k+1)%4
			for v in [rings[i][k],rings[i+1][k],rings[i][n],rings[i][n],rings[i+1][k],rings[i+1][n]]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func set_errand(title: String, moving: bool, yaw: float) -> void:
	var carrying := title in ["Collecting grain","Carrying grain"]
	if carrying and _grain_pack == null:
		_make_pack()
	if _grain_pack != null:
		_grain_pack.visible = carrying
	errand = title
	_figure.set_moving(moving)
	if moving:
		_figure.set_ground_speed(1.42)  # Gehtempo aus resident_director
	if moving:
		_stand_yaw = NAN
		_stop_turning()
		_figure.set_talking(false)
		_figure.rotation.y = lerp_angle(_figure.rotation.y,yaw,minf(1.0,12.0*get_physics_process_delta_time()))
	elif title.is_empty():
		_stand_yaw = NAN
		_rest_yaw = yaw
	elif not Net.is_authority():
		_stand_yaw = yaw


## Bei einem Halt unterwegs umdrehen
func face(yaw: float) -> void:
	_stand_yaw = yaw


func npc_id() -> String:
	return _actor.id


func _process(delta: float) -> void:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_turn_and_talk(box, delta)
	if player != null and player.indoors:
		for tag in [_name_tag, _cue, _bark]:
			tag.hide()
		return
	_name_tag.visible = player != null and global_position.distance_to(player.global_position) < 7.5 and (box == null or not box.is_open)
	if player != null:
		_name_tag.text = _actor.display_name + ("  ·  ill" if Economy.is_ill(World.state, _actor.id) else ("\n" + errand if not errand.is_empty() else ""))
	_name_tag.position.y = (2.26 if not errand.is_empty() else 2.06) + (0.56 if _actor.id == "mira" and errand.is_empty() else 0.0)  # über ihrem Ladenschild
	_cue.position.y = _name_tag.position.y + 0.5
	# ein Stück zur Kamera, damit Balken und Ladenschilder den Namen nicht anschneiden
	var eye := get_viewport().get_camera_3d()
	if eye != null:
		var toward := eye.global_position - global_position
		toward.y = 0.0
		var shift := global_basis.inverse() * (toward.limit_length(0.45))
		_name_tag.position.x = shift.x
		_name_tag.position.z = shift.z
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


func action_text(player: Node3D) -> String:
	return "Talk to " + _actor.display_name if _chosen(player) else ""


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
	_name_tag.modulate = UiTheme.RED_SOFT if _actor.is_hostile() else UiTheme.CHALK


func _show_cue() -> void:
	_cue.show()
	get_tree().create_timer(3.0).timeout.connect(_cue.hide)


func _show_bark(line: String) -> void:
	_bark.text = line
	_bark.show()
	get_tree().create_timer(3.0).timeout.connect(_bark.hide)


static func _label(text: String, height: float, size: int) -> Label3D:
	var label := Label3D.new()
	UiTheme.world_label(label, size)
	label.text = text
	label.position.y = height
	label.no_depth_test = false
	label.render_priority = 1
	return label


## Im Gespräch wendet sich der NPC dem Spieler ganz zu, sonst schaut er ihm nur nach. Danach zurück an den Platz.
func _turn_and_talk(box: DialogueBox, delta: float) -> void:
	var talking_with_me: bool = box != null and box.is_open and box.focus_3d == self
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var gaze := 0.0
	if talking_with_me and player != null:
		_turn_body(_yaw_to(player), delta, 0.35)
		gaze = angle_difference(_figure.rotation.y, _yaw_to(player))
		var speech := get_tree().get_first_node_in_group("speech_player") as SpeechPlayer
		_figure.set_talking(speech != null and speech.is_speaking())
	else:
		_figure.set_talking(overheard)
		if errand.is_empty() and not overheard:
			_turn_body(_rest_yaw, delta, 0.05)
			gaze = _glance(player)
		elif not is_nan(_stand_yaw):
			_turn_body(_stand_yaw, delta, 0.05)
		else:
			_stop_turning()
	_figure.look_aside(gaze)


func _yaw_to(other: Node3D) -> float:
	var offset := other.global_position - global_position
	return atan2(-offset.x, -offset.z)


## Dreht erst ab "slack" Abstand und setzt dabei Schritte. Eine Handbewegung läuft vorher zu Ende.
func _turn_body(target: float, delta: float, slack: float) -> void:
	var gap := absf(angle_difference(_figure.rotation.y, target))
	if not _turning and gap > slack and not _figure.is_busy():
		_turning = true
		_figure.set_turning(gap > 0.3)
	if not _turning:
		return
	_figure.rotation.y = rotate_toward(_figure.rotation.y, target, 2.8 * delta)
	# Kurz nachlaufen: beim Gast kommt die Zielrichtung in kleinen Schritten an.
	_settled = _settled + delta if absf(angle_difference(_figure.rotation.y, target)) < 0.01 else 0.0
	if _settled > 0.15:
		_stop_turning()


func _stop_turning() -> void:
	_turning = false
	_settled = 0.0
	_figure.set_turning(false)


## Blick zum Vorbeigehenden, soweit der Hals reicht. Wer wütend ist, schaut weg.
func _glance(player: Node3D) -> float:
	if player == null or player.global_position.distance_to(global_position) > NOTICE_RANGE:
		return 0.0
	var angle := angle_difference(_figure.rotation.y, _yaw_to(player))
	if absf(angle) > 1.8:
		return 0.0
	if not _actor.is_hostile():
		return angle
	if absf(angle) > 0.15:
		_look_side = signf(angle)
	return -0.7 * _look_side if absf(angle) < 1.2 else 0.0
