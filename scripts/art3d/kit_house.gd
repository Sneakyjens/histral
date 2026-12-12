class_name KitHouse
extends RefCounted
## Baut ein Haus aus den modularen Teilen des Medieval Village MegaKit (Quaternius, CC0).
## Raster: 2 m breite Wandteile, 3 m hoch. Lokal zeigt die Vorderseite (mit Tür) nach +z;
## die ganze Gruppe wird um "facing_yaw" gedreht.

const DIR := "res://assets/village/%s.gltf"
const CELL := 2.0
const WALL_HEIGHT := 3.0
const ROOF_LIFT := 0.78  # Dachunterkante liegt im Teil bei -0.78

static var _cache := {}


static func available() -> bool:
	return ResourceLoader.exists(DIR % "Wall_Plaster_Straight") and ResourceLoader.exists(DIR % "Roof_RoundTiles_4x4")


## cells = (Zellen in x, Zellen in z); style = "Plaster" oder "UnevenBrick"
static func build(parent: Node3D, center: Vector3, cells: Vector2i, facing_yaw: float, style: String) -> Node3D:
	var house := Node3D.new()
	house.position = center
	house.rotation.y = facing_yaw
	parent.add_child(house)
	var width := cells.x * CELL
	var depth := cells.y * CELL
	var door_cell := cells.x / 2
	# Vorderseite (+z)
	for i in cells.x:
		var x := -width / 2.0 + CELL / 2.0 + i * CELL
		var kind := "Door_Round" if i == door_cell else ("Window_Wide_Round" if i % 2 == 0 else "Straight")
		_wall(house, style, kind, Vector3(x, 0, depth / 2.0), 0.0)
		if i == door_cell:
			_piece(house, "Door_1_Round", Vector3(x - 0.56, 0, depth / 2.0 - 0.1), 0.0)
	# Rückseite (-z), Seiten (+x, -x)
	for i in cells.x:
		var x := -width / 2.0 + CELL / 2.0 + i * CELL
		_wall(house, style, "Window_Thin_Round" if i == 0 else "Straight", Vector3(x, 0, -depth / 2.0), PI)
	for i in cells.y:
		var z := -depth / 2.0 + CELL / 2.0 + i * CELL
		_wall(house, style, "Window_Wide_Round" if i == 0 else "Straight", Vector3(width / 2.0, 0, z), PI / 2.0)
		_wall(house, style, "Window_Thin_Round" if i == cells.y - 1 else "Straight", Vector3(-width / 2.0, 0, z), -PI / 2.0)
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_piece(house, "Corner_Exterior_Wood", Vector3(corner.x * width / 2.0, 0, corner.y * depth / 2.0), 0.0)
	var roof_name := "Roof_RoundTiles_%dx%d" % [int(width), int(depth)]
	if not ResourceLoader.exists(DIR % roof_name):
		roof_name = "Roof_RoundTiles_6x6"
	_piece(house, roof_name, Vector3(0, WALL_HEIGHT + ROOF_LIFT - 0.1, 0), 0.0)
	# Giebelfüllung vorn und hinten (Firstrichtung entlang z)
	var gable := "Roof_Front_Brick%d" % int(width)
	_piece(house, gable, Vector3(0, WALL_HEIGHT, depth / 2.0), 0.0)
	_piece(house, gable, Vector3(0, WALL_HEIGHT, -depth / 2.0), PI)
	# Kollision: ein Block für das ganze Haus
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, WALL_HEIGHT + 1.0, depth)
	shape.shape = box
	shape.position.y = (WALL_HEIGHT + 1.0) / 2.0
	body.add_child(shape)
	house.add_child(body)
	return house


static func _wall(house: Node3D, style: String, kind: String, at: Vector3, yaw: float) -> void:
	var piece_name := "Wall_%s_%s" % [style, kind]
	if not ResourceLoader.exists(DIR % piece_name):
		piece_name = "Wall_%s_Straight" % style
	_piece(house, piece_name, at, yaw)
	if kind.begins_with("Window"):
		var frame := "Window_Wide_Round1" if kind == "Window_Wide_Round" else "Window_Thin_Round1"
		_piece(house, frame, at, yaw)


static func _piece(parent: Node3D, piece_name: String, at: Vector3, yaw: float) -> Node3D:
	if not ResourceLoader.exists(DIR % piece_name):
		return null
	if not _cache.has(piece_name):
		_cache[piece_name] = load(DIR % piece_name)
	var node := (_cache[piece_name] as PackedScene).instantiate() as Node3D
	node.position = at
	node.rotation.y = yaw
	parent.add_child(node)
	return node
