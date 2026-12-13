extends Node3D
## Mit jedem Zug kommt der Eimer hoch. Aushänge stammen direkt aus den aktuellen Lagen.
const Craft := preload("res://scripts/art3d/village_mesh.gd")
var bucket: Node3D
var notice := Node3D.new()
var rope := MeshInstance3D.new()
var _rings: Array[MeshInstance3D] = []
var _time := 0.0
var _lift := 0.0
var _prompt := Label3D.new()
signal splash


func _ready() -> void:
	position = Terrain3D.WELL
	add_to_group("village_well")
	bucket = Craft.prop(self, "wooden_bucket_01", Vector3(0,0.735,0),0.45,0.78)
	var cord := CylinderMesh.new()
	cord.height = 1.0
	cord.top_radius = 0.013
	cord.bottom_radius = 0.013
	rope.mesh = cord
	var twine := StandardMaterial3D.new()
	twine.albedo_color = Color("d8b576")
	rope.material_override = twine
	add_child(rope)
	for i in 3:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.96
		torus.outer_radius = 1.0
		torus.rings = 32
		ring.mesh = torus
		ring.position.y = 0.785
		var water := StandardMaterial3D.new()
		water.albedo_color = Color("9bcfc3")
		ring.material_override = water
		add_child(ring)
		_rings.append(ring)
	add_child(notice)
	notice.position = Vector3(0.7,1.43,0.105)
	var note := Craft.new()
	note.box(Vector3.ZERO, Vector3(0.43,0.53,0.04),Craft.DARK)
	note.box(Vector3(0,0,0.024),Vector3(0.36,0.46,0.01),Color("f1d799"),"paint")
	for i in 6:
		note.box(Vector3(-0.02,0.14-i*0.042,0.031),Vector3(0.21+0.03*(i%3),0.009,0.004),Craft.DARK,"paint")
	note.disc(Vector3(0.081,-0.146,0.036),0.047,0.018,Color("992f22"),"paint")
	note.finish(notice)
	_prompt.position.y = 2.08
	_prompt.font = load(UiTheme.FONT_VOICE)
	_prompt.font_size = 34
	_prompt.pixel_size = 0.005
	_prompt.outline_size = 10
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.visible = false
	add_child(_prompt)
	World.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var pact := World.state.pact
	notice.visible = not SituationRules.tracker_lines(World.state,World.content).is_empty() or (not pact.is_empty() and World.state.tick < pact.until and pact.uses < 3)
	_prompt.text = "E   ·   Draw water & read notices" if notice.visible else "E   ·   Draw water"


func can_use(player: Node3D) -> bool:
	return not player.indoors and player.global_position.distance_to(global_position) < 2.05 and player.sees_station(global_position + Vector3.UP*1.28)


func _free() -> bool:
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	var menu := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box != null and not box.is_open and (journal == null or not journal.visible) and (menu == null or not menu.is_open())


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	_prompt.visible = player != null and _free() and can_use(player)
	_time += delta
	_lift = move_toward(_lift,0.0,delta)
	var raised := smoothstep(0.0,0.8,_lift) * smoothstep(0.0,1.0,3.0-_lift)
	bucket.position.y = 0.735 + raised*0.36
	bucket.rotation.z = raised*0.062*sin(_time*5.0)
	var bottom := bucket.position.y + 0.27
	rope.scale.y = 1.7-bottom
	rope.position.y = (1.7+bottom)*0.5
	for i in 3:
		var phase := fmod(_time*0.38 + i/3.0,1.0)
		var radius := 0.12 + phase*0.5
		_rings[i].scale = Vector3(radius,0.1,radius)
		_rings[i].transparency = 0.46 + phase*0.54


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not _free():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or not can_use(player):
		return
	get_viewport().set_input_as_handled()
	draw_water()
	Net.send_command({"cmd":"draw_water"})
	var lines := SituationRules.tracker_lines(World.state,World.content)
	var pact := World.state.pact
	if not pact.is_empty() and World.state.tick < pact.until and pact.uses < 3:
		lines.append(World.state.events[pact.seq].data.text)
	if lines.is_empty():
		lines.append("The water is cool. There are no notices on the post today.")
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	box.focus_3d = self
	box.open("Village well",lines)


func draw_water() -> void:
	_lift = 3.0
	splash.emit()
