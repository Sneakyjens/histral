extends Node3D
## Sichtbare Zweige auf dem Waldboden. Der Host prüft Reichweite und Vorrat.
const Craft := preload("res://scripts/art3d/village_mesh.gd")
var _prototype := Node3D.new()
var _piles := {}
var _landforms := {}
var _elapsed := 0.0
var target := -1


func _ready() -> void:
	add_to_group("firewood")
	var craft := Craft.new()
	for i in 6:
		var side := (i%3-1)*0.103
		var h := 0.065+0.085*(i/3)
		var a := Vector3(-0.49+i*0.022,h,side)
		var b := Vector3(0.39+0.043*(i%3),h+0.013,side+sin(i*2.7)*0.10)
		_branch(craft,a,b,0.10,Craft.DARK if i%2 else Craft.OAK)
		_branch(craft,b,b+Vector3(0.013,0,0),0.09,Craft.GOLD)
		if i in [3,5]:
			_branch(craft,a.lerp(b,0.32),a+Vector3(0.02,0.09,side*1.95),0.04,Craft.DARK)
	craft.finish(_prototype)
	add_child(_prototype)
	_prototype.hide()
	for group in _prototype.get_children():
		group.visibility_range_end = 24
		group.visibility_range_end_margin = 3
	World.changed.connect(_sync)
	_sync()


func _branch(craft: RefCounted,a: Vector3,b: Vector3,width: float,tint: Color) -> void:
	var basis := Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	craft.piece("round",(a+b)*0.5,Vector3(width,a.distance_to(b),width),tint,Craft.WOOD,basis)


func _sync() -> void:
	var reshaped := _landforms != World.state.landforms
	if reshaped:
		_landforms = World.state.landforms.duplicate(true)
	var present := {}
	var day := int(World.content.rules.day_ticks)
	for tree in World.state.flora:
		if not World.Firewood.ready_tree(World.state,tree,day):
			continue
		present[tree.id] = true
		var p := World.Firewood.spot(tree)
		if not reshaped and _piles.has(tree.id):
			var previous: Vector3 = _piles[tree.id].position
			if Vector2(previous.x,previous.z) == p:
				continue
		if not _piles.has(tree.id):
			var node := _prototype.duplicate() as Node3D
			add_child(node)
			node.show()
			node.rotation.y = -tree.id*2.4+PI*0.5
			_piles[tree.id] = node
		var pile: Node3D = _piles[tree.id]
		pile.position = Vector3(p.x,Terrain3D.height(p.x,p.y),p.y)
		var dir := Basis(Vector3.UP,pile.rotation.y).x*0.38
		var slope := Terrain3D.height(p.x+dir.x,p.y+dir.z)-Terrain3D.height(p.x-dir.x,p.y-dir.z)
		pile.rotation.z = atan2(slope,0.76)
	for id in _piles.keys():
		if not present.has(id):
			_piles[id].queue_free()
			_piles.erase(id)
	_update_target()


func _free() -> bool:
	var journal := get_tree().get_first_node_in_group("blocks_pause") as Control
	var menu := get_tree().get_first_node_in_group("pause_menu") as PauseMenu
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	return box!=null and not box.is_open and (journal==null or not journal.visible) and (menu==null or not menu.is_open())


func _process(delta: float) -> void:
	_elapsed -= delta
	if _elapsed<=0:
		_elapsed = 0.15
		_update_target()


func _update_target() -> void:
	target = -1
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player==null or not _free() or player.indoors:
		return
	var closest := World.Firewood.REACH
	for id in _piles:
		var p: Vector3 = _piles[id].global_position
		var distance := player.global_position.distance_to(p)
		if distance<closest:
			closest = distance
			target = id



func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	_update_target()
	if target>=0:
		get_viewport().set_input_as_handled()
		Net.send_command({"cmd":"gather","tree":target})
