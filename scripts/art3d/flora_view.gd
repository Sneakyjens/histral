class_name FloraView
extends Node3D
## Zeigt die Bäume aus World.state.flora (Ecology). Wachstum: Größe folgt Stufe und Alter.
## Nur Darstellung; Stämme werden fest (Kollision, Wolfs-Hindernis), sobald der Baum jung ist (Stufe 2).

const NATURE_DIR := "res://assets/nature/%s.gltf"
const MODELS := [["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4"], ["Pine_1", "Pine_2", "Pine_3", "Pine_4"], ["CommonTree_5", "CommonTree_2"]]  # TwistedTree hat rote Laubtextur, passt nicht zur Palette
const STAGE_SCALE := [0.10, 0.28, 0.55, 0.85, 1.0, 1.1]  # Größe je Stufe (letzter Wert = Obergrenze für Stufe 4)

static var _soft_cache: Dictionary = {}

var _nodes: Dictionary = {}  # id -> Node3D
var _solid: Dictionary = {}  # id -> true, wenn Stamm schon fest
var _parts: Dictionary = {}  # id -> [Kollisionskörper], zum Entfernen
var _dead: Dictionary = {}  # id -> true, wenn schon als toter Stamm gezeigt
var _day_ticks := 36


func _ready() -> void:
	_day_ticks = int(World.content.rules.get("day_ticks", 36))
	World.changed.connect(_sync)
	_sync()


func _sync() -> void:
	var present := {}
	for tree: Dictionary in World.state.flora:
		present[int(tree["id"])] = true
		var id := int(tree["id"])
		var node: Node3D = _nodes.get(id)
		if node == null:
			node = _spawn(tree)
			if node == null:
				continue
			_nodes[id] = node
		_apply(node, tree, id)
	for id: int in _nodes.keys():
		if not present.has(id):
			_remove(id)


func _spawn(tree: Dictionary) -> Node3D:
	var variants: Array = MODELS[clampi(int(tree["sp"]), 0, MODELS.size() - 1)]
	var path := NATURE_DIR % variants[int(tree["id"]) % variants.size()]
	if not ResourceLoader.exists(path):
		return null
	var node := Node3D.new()
	var model := (load(path) as PackedScene).instantiate() as Node3D
	_soften(model)
	node.add_child(model)
	var x := int(tree["x"]) / 10.0
	var z := int(tree["z"]) / 10.0
	node.position = Vector3(x, Terrain3D.height(x, z), z)
	node.rotation.y = float(int(tree["id"]) * 97 % 628) / 100.0
	add_child(node)
	return node


func _apply(node: Node3D, tree: Dictionary, id: int) -> void:
	if tree.has("dead"):
		if not _dead.has(id):
			_dead[id] = true
			_become_dead(node)
		return
	var age := int(tree["age"])
	var stage := Ecology.stage_of(age, _day_ticks)
	var size: float = lerpf(STAGE_SCALE[stage], STAGE_SCALE[stage + 1], Ecology.stage_fraction(age, _day_ticks))
	var variation := 0.85 + 0.3 * float(id * 53 % 100) / 100.0
	node.scale = Vector3.ONE * size * variation * 0.8
	if stage >= 2 and not _solid.has(id):
		_solid[id] = true
		_parts[id] = _make_solid(node)


func _make_solid(node: Node3D) -> Array:
	CombatObstacles.add_circle(node.position.x, node.position.z, 0.4)
	var body := StaticBody3D.new()
	body.position = node.position + Vector3(0, 1.0, 0)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.3
	cylinder.height = 2.0
	shape.shape = cylinder
	body.add_child(shape)
	add_child(body)
	var crown := StaticBody3D.new()  # Kollisionsebene 128: nur die Kamera stößt an
	crown.collision_layer = 128
	crown.collision_mask = 0
	crown.position = node.position + Vector3(0, 3.6 * node.scale.x, 0)
	var crown_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.6 * node.scale.x
	crown_shape.shape = sphere
	crown.add_child(crown_shape)
	add_child(crown)
	return [body, crown]


## Laub von beiden Seiten und weich beleuchtet; je Original-Material nur eine Kopie
func _soften(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for surface in mesh.get_surface_count():
			var material := mesh.surface_get_material(surface) as StandardMaterial3D
			if material == null:
				continue
			if not _soft_cache.has(material):
				var copy := material.duplicate() as StandardMaterial3D
				copy.cull_mode = BaseMaterial3D.CULL_DISABLED
				if "Leaves" in str(material.resource_name):
					copy.vertex_color_use_as_albedo = false  # Art-Bible: einheitlich gruenes Laub, kein Herbstrot aus den Vertexfarben
				copy.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
				_soft_cache[material] = copy
			(node as MeshInstance3D).set_surface_override_material(surface, _soft_cache[material])


## Toter Stamm: Laubmodell durch kahlen Stamm ersetzen, Krone nicht mehr als Kamerahindernis
func _become_dead(node: Node3D) -> void:
	for child in node.get_children():
		child.queue_free()
	var path := NATURE_DIR % "DeadTree_1"
	if ResourceLoader.exists(path):
		node.add_child((load(path) as PackedScene).instantiate())


func _remove(id: int) -> void:
	var node: Node3D = _nodes[id]
	if _solid.has(id):
		CombatObstacles.remove_circle(node.position.x, node.position.z)
	for part: Node in _parts.get(id, []):
		part.queue_free()
	node.queue_free()
	_nodes.erase(id)
	_solid.erase(id)
	_parts.erase(id)
	_dead.erase(id)
