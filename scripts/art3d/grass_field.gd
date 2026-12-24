extends Node3D
## Wiese rund um die Kamera. Kacheln mit immer gleicher Streuung wandern mit, Höhe, Dichte und Farbe
## bestimmt meadow.gdshader aus dem Ort. Darum kostet die Fläche weder Ladezeit noch Speicher je Halm.
const TILE := 6.0
const REACH := 44.0
const CLUMPS := 1250  # je Kachel in voller Dichte
const LEVELS := [1.0,0.55,0.3,0.16]  # Anteil der Büschel je Entfernungsstufe
const TREADS := 6
const HEIGHT_CELLS := 128  # 2 m je Zelle, deckungsgleich mit dem Geländenetz
const CLEAR_CELLS := 200  # 0,2 m je Zelle über 40 m Dorf
const HOUSES := [Rect2(-7.4,-6.9,6,4),Rect2(4.2,-10.04,6,4),Rect2(4.4,-0.8,4,4)]

var _material := ShaderMaterial.new()
var _batches: Array[MultiMesh] = []
var _tiles := {}  # Vector2i -> MultiMeshInstance3D
var _centre := Vector2i(9999,9999)
var _forms := {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	_material.shader = preload("res://scripts/art3d/meadow.gdshader")
	_material.set_shader_parameter("grass",load("res://assets/polyhaven/textures/aerial_grass_rock/aerial_grass_rock_diff_1k.jpg"))
	_material.set_shader_parameter("reach",REACH)
	_material.set_shader_parameter("height_span",HEIGHT_CELLS*2.0)
	_material.set_shader_parameter("clearing_span",CLEAR_CELLS*0.2)
	Hamlet.paint(_material)
	_bake_clearing()
	_bake_heights()
	World.changed.connect(_bake_heights)
	var mesh := _clump()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3189
	var places := PackedVector2Array()
	for i in CLUMPS:
		places.append(Vector2(rng.randf(),rng.randf())*TILE)
	for level: float in LEVELS:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = mesh
		batch.instance_count = int(CLUMPS*level)
		for i in batch.instance_count:
			batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(places[i].x,0,places[i].y)))
			batch.set_instance_custom_data(i,Color(float(i)/CLUMPS,0,0,0))
		_batches.append(batch)


## Neun schmale, gebogene Halme. CUSTOM0 trägt die Neigung, NORMAL die Breitenrichtung.
func _clump() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		var angle := i*2.4+rng.randf_range(-0.4,0.4)
		var root := Vector2.from_angle(angle)*0.115*sqrt(rng.randf())
		var lean := Vector2.from_angle(angle+rng.randf_range(-0.7,0.7))*rng.randf_range(0.18,0.62)
		var side := lean.orthogonal().normalized()
		var tall := rng.randf_range(0.6,1.12)
		var rows := []
		for part in [[0.0,1.0],[0.42,0.86],[0.76,0.52],[1.0,0.0]]:
			rows.append([part[0],part[1]])
		for k in 3:
			var quad := [[k,-1.0],[k+1,-1.0],[k+1,1.0],[k,-1.0],[k+1,1.0],[k,1.0]]
			if k == 2:
				quad = [[2,-1.0],[3,0.0],[2,1.0]]
			for corner in quad:
				var t: float = rows[corner[0]][0]
				var curve := lean*t*t*tall
				st.set_normal(Vector3(side.x,0,side.y))
				st.set_uv(Vector2(corner[1]*rows[corner[0]][1],t))
				st.set_custom_format(0,SurfaceTool.CUSTOM_RG_FLOAT)
				st.set_custom(0,Color(curve.x,curve.y,0,0))
				st.add_vertex(Vector3(root.x,t*tall*(1.0-0.16*t),root.y))
	st.set_material(_material)
	return st.commit()


func _bake_heights() -> void:
	if _material.get_shader_parameter("heights") != null and _forms == World.state.landforms:
		return
	_forms = World.state.landforms.duplicate(true)
	var image := Image.create(HEIGHT_CELLS,HEIGHT_CELLS,false,Image.FORMAT_RF)
	for z in HEIGHT_CELLS:
		for x in HEIGHT_CELLS:
			image.set_pixel(x,z,Color(Terrain3D.height((x-HEIGHT_CELLS/2)*2.0,(z-HEIGHT_CELLS/2)*2.0),0,0))
	_material.set_shader_parameter("heights",ImageTexture.create_from_image(image))


func _bake_clearing() -> void:
	var image := Image.create(CLEAR_CELLS,CLEAR_CELLS,false,Image.FORMAT_R8)
	image.fill(Color.WHITE)
	for z in range(1,CLEAR_CELLS-1):
		for x in range(1,CLEAR_CELLS-1):
			var p := Vector2(x+0.5-CLEAR_CELLS*0.5,z+0.5-CLEAR_CELLS*0.5)*0.2
			var open := smoothstep(-0.05,0.75,Terrain3D.trail_edge(p))
			for house: Rect2 in HOUSES:
				if house.grow(0.12).has_point(p):
					open = 0.0
			image.set_pixel(x,z,Color(open,0,0))
	_material.set_shader_parameter("clearing",ImageTexture.create_from_image(image))


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := Vector2(camera.global_position.x,camera.global_position.z)
	var centre := Vector2i((eye/TILE).floor())
	if centre != _centre:
		_centre = centre
		_move_tiles(centre)
	for key: Vector2i in _tiles:
		var near := maxf(0.0,eye.distance_to((Vector2(key)+Vector2(0.5,0.5))*TILE)-TILE*0.71)
		# Wie "share" im Shader: erst wechseln, wenn die fehlenden Büschel schon verschwunden sind.
		var share := lerpf(1.0,0.36,smoothstep(6.0,17.0,near))*lerpf(1.0,0.45,smoothstep(18.0,34.0,near))
		var level := 0
		for i in LEVELS.size():
			if LEVELS[i] >= share:
				level = i
		if _tiles[key].multimesh != _batches[level]:
			_tiles[key].multimesh = _batches[level]
	_mark_treads(camera.global_position)


func _move_tiles(centre: Vector2i) -> void:
	var span := ceili(REACH/TILE)
	var wanted := {}
	for z in range(-span,span+1):
		for x in range(-span,span+1):
			if Vector2(x,z).length()*TILE < REACH+TILE*0.71:
				wanted[centre+Vector2i(x,z)] = true
	var spare := []
	for key in _tiles.keys():
		if not wanted.has(key):
			spare.append(_tiles[key])
			_tiles.erase(key)
	for key: Vector2i in wanted:
		if _tiles.has(key):
			continue
		var tile: MultiMeshInstance3D = spare.pop_back() if not spare.is_empty() else _new_tile()
		tile.position = Vector3(key.x*TILE,0,key.y*TILE)
		var low := INF
		var high := -INF
		for corner: Vector2 in [Vector2.ZERO,Vector2(1,0),Vector2(0,1),Vector2.ONE,Vector2(0.5,0.5)]:
			var h := Terrain3D.height((key.x+corner.x)*TILE,(key.y+corner.y)*TILE)
			low = minf(low,h)
			high = maxf(high,h)
		tile.custom_aabb = AABB(Vector3(-0.5,low-1.5,-0.5),Vector3(TILE+1,high-low+3.5,TILE+1))
		_tiles[key] = tile
	for tile in spare:
		tile.queue_free()


func _new_tile() -> MultiMeshInstance3D:
	var tile := MultiMeshInstance3D.new()
	tile.multimesh = _batches[-1]
	tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tile)
	return tile


## Das Gras weicht den nächsten Figuren aus.
func _mark_treads(eye: Vector3) -> void:
	var near: Array = get_tree().get_nodes_in_group("treads").map(func(node): return (node as Node3D).global_position)
	near.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.distance_squared_to(eye) < b.distance_squared_to(eye))
	near.resize(TREADS)
	_material.set_shader_parameter("treads",PackedVector3Array(near.map(func(p): return p if p != null else Vector3(0,-99,0))))
