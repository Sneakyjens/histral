extends Node3D
## Die Mühle liefert ein Indiz, die Deutung bleibt beim Spieler.
const PLACE := Vector3(3.4, 0.0, -5.0)
const WOOD := Color("75452a")
const BRASS := Color("cf9654")
const ROPE := Color("ba9466")
const IRON := Color("413635")

var _beam := Node3D.new()
var _pans: Array[Node3D] = []
var _prompt := Label3D.new()
var _spill := Node3D.new()
var _pin := Node3D.new()
var _motion := 0.0
var _angle := 0.0


func _ready() -> void:
	position = PLACE
	add_to_group("mill_scales")
	var table := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(1.34, 0.91, 0.64)
	shape.shape = bounds
	shape.position.y = 0.455
	table.add_child(shape)
	add_child(table)
	CombatObstacles.add_box(position, Vector2(1.34, 0.64), 0.0)
	_build_sack(table)
	for x in [-0.53, 0.53]:
		for z in [-0.22, 0.22]:
			_block(self, Vector3(x, 0.41, z), Vector3(0.1, 0.82, 0.1), WOOD)
	for i in 3:
		_block(self, Vector3(0, 0.84, (i - 1) * 0.215), Vector3(1.36, 0.095, 0.21), WOOD.lightened(0.035 * i))
	_round(self, Vector3(0, 0.94, 0), 0.11, 0.17, 0.1, IRON)
	_round(self, Vector3(0, 1.24, 0), 0.028, 0.055, 0.58, BRASS)
	_round(self, Vector3(0, 1.54, 0), 0.01, 0.07, 0.12, BRASS)
	add_child(_pin)
	_pin.position = Vector3(0.0, 1.395, 0.052)
	_block(_pin, Vector3(0.048, 0, 0), Vector3(0.11, 0.022, 0.026), IRON)
	_block(_pin, Vector3(0.104, 0.022, 0), Vector3(0.02, 0.064, 0.025), IRON).rotation.z = -0.3
	_beam.position.y = 1.46
	add_child(_beam)
	_block(_beam, Vector3.ZERO, Vector3(0.93, 0.035, 0.052), BRASS)
	for side in [-1, 1]:
		var pan := Node3D.new()
		_beam.add_child(pan)
		pan.position.x = side * 0.43
		_pans.append(pan)
		_round(pan, Vector3(0, -0.33, 0), 0.174, 0.10, 0.055, BRASS)
		_round(pan, Vector3(0, -0.285, 0), 0.05, 0.07, 0.07, IRON)
		for j in 3:
			var cord := Node3D.new()
			pan.add_child(cord)
			cord.rotation.y = TAU * j / 3.0
			var line := _block(cord, Vector3(0.078, -0.152, 0), Vector3(0.008, 0.345, 0.008), ROPE)
			line.rotation.z = 0.47
	_prompt.position.y = 1.88
	_prompt.font = load(UiTheme.FONT_VOICE)
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 34
	_prompt.outline_size = 9
	_prompt.pixel_size = 0.004
	_prompt.modulate = Color("ffe6aa")
	_prompt.visible = false
	add_child(_prompt)


func _build_sack(table: StaticBody3D) -> void:
	var burlap := Color("bd9764")
	var sack := Node3D.new()
	add_child(sack)
	sack.position = Vector3(0.93, 0, 0.11)
	var collider := CollisionShape3D.new()
	var body := CylinderShape3D.new()
	body.height = 0.72
	body.radius = 0.25
	collider.shape = body
	collider.position = sack.position + Vector3.UP * 0.36
	table.add_child(collider)
	CombatObstacles.add_box(position + sack.position, Vector2(0.48, 0.48), 0.0)
	_round(sack, Vector3(0, 0.14, 0), 0.28, 0.22, 0.28, burlap.darkened(0.1))
	_round(sack, Vector3(0, 0.40, 0), 0.24, 0.28, 0.24, burlap)
	_round(sack, Vector3(0, 0.59, 0), 0.085, 0.24, 0.14, burlap)
	_round(sack, Vector3(0, 0.72, 0), 0.17, 0.085, 0.12, burlap.lightened(0.09))
	_round(sack, Vector3(0, 0.66, 0), 0.11, 0.11, 0.04, WOOD)
	sack.add_child(_spill)
	_block(_spill, Vector3(0, 0.20, 0.264), Vector3(0.03, 0.20, 0.02), WOOD).rotation.x = 0.18
	for i in 32:
		var grain := Vector3(sin(2.4 * i) * 0.105, 0.008, 0.29 + 0.00094 * i * i)
		_block(_spill, grain, Vector3(0.028, 0.015, 0.041), Color("e9be64")).rotation.y = i


func can_use(player: Node3D) -> bool:
	return not player.indoors and player.global_position.distance_to(global_position) < 1.65 and player.sees_station(global_position + Vector3.UP*1.25)


func _process(delta: float) -> void:
	_pin.visible = World.state.seed % 2 == 0
	_spill.visible = not _pin.visible
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	var menu := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	var dist := player.global_position.distance_to(global_position) if player != null and not player.indoors else INF
	_prompt.visible = dist < 4.0 and (menu == null or not menu.is_open()) and box != null and not box.is_open and (journal == null or not journal.visible)
	_prompt.text = "E   ·   Check the scales" if player != null and can_use(player) else "Mill scales"
	_motion = maxf(0.0, _motion - delta)
	_angle = lerpf(_angle, -0.13 if _pin.visible else 0.0, minf(delta * 6.0, 1.0))
	_beam.rotation.z = _angle + sin(_motion * 11.0) * _motion * 0.065
	for pan in _pans:
		pan.rotation.z = -_beam.rotation.z


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not _prompt.visible:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box == null or box.is_open or player == null or not can_use(player):
		return
	get_viewport().set_input_as_handled()
	_motion = 1.6
	Net.send_command({"cmd": "check_scales"})
	box.focus_3d = self
	box.open("Mill scales", [WorldRules.scale_clue(World.state)])


func _block(parent: Node3D, at: Vector3, size_: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size_
	return _part(parent, mesh, at, color)


func _round(parent: Node3D, at: Vector3, top: float, bottom: float, height: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	_part(parent, mesh, at, color)


func _part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.45 if color == BRASS else 0.0
	material.roughness = 0.55
	node.material_override = material
	parent.add_child(node)
	return node
