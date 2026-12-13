extends Node3D
## Blüten und herzförmige Blätter aus gefalteten Flächen, als Gruppen instanziert.
const BLOOMS := [Color("c25b57"),Color("eed49a"),Color("a193d1"),Color("e69e42")]
var _rng := RandomNumberGenerator.new()
var _brush := SurfaceTool.new()
var _groups := [[],[],[],[],[]]


func _ready() -> void:
	_rng.seed = 17381
	_box(Vector3(-6.40,0.89,-2.53),0.0,0)
	_box(Vector3(-2.40,0.89,-2.53),0.0,0)
	_box(Vector3(4.03,0.89,0.2),-PI/2,2)
	_box(Vector3(9.2,0.89,-5.67),0.0,3)
	for edge: Vector3 in [Vector3(-7.20,4.76,-2.68),Vector3(-1.61,4.78,-2.68),Vector3(4.41,3.2,-5.82),Vector3(9.9,3.2,-5.82)]:
		_ivy(edge,0.0)
	_ivy(Vector3(4.18,2.85,-0.6),-PI/2)
	for bed: Vector2 in [Vector2(-2.2,-2.02), Vector2(-6.65,-1.72), Vector2(1.7,-6.34), Vector2(1,-7.2), Vector2(-4.3,5.2),Vector2(3.43,3.64), Vector2(-8.1,1.9), Vector2(3.8,-0.32), Vector2(9.35,-5.20), Vector2(-7.65,7.33)]:
		_bed(bed, 52, 1.22)
	for i in 145:
		var spot := Vector2(_rng.randf_range(-48,48),_rng.randf_range(-48,48))
		if spot.length() > 10:
			_bed(spot, 18, 1.3)
	for i in _groups.size():
		_build_group(i)


func _bed(center: Vector2, count: int, radius: float) -> void:
	var main := _rng.randi_range(0,3)
	for i in count:
		var p := center + Vector2.from_angle(_rng.randf()*TAU) * radius * sqrt(_rng.randf())
		if Terrain3D.trail_edge(p) < 0.13 or p.distance_to(Vector2(3.4,-5)) < 1.28:
			continue
		var point := Vector3(p.x,Terrain3D.height(p.x,p.y)-0.02,p.y)
		_place(main if i%4 != 0 else (main+1)%4, point, _rng.randf_range(0.52,1.29))


func _box(center: Vector3, yaw: float, species: int) -> void:
	for i in 40:
		var offset := Vector3(_rng.randf_range(-0.67,0.67),-0.02,_rng.randf_range(-0.10,0.10))
		_place(species if i%4 else 1,center+offset.rotated(Vector3.UP,yaw),_rng.randf_range(0.56,0.9))
	for i in 6:
		_vine(center+Vector3((i-2.5)*0.24,0,0.24).rotated(Vector3.UP,yaw),yaw,_rng.randf_range(0.19,0.47))


func _ivy(center: Vector3, yaw: float) -> void:
	for i in 19:
		var delta := Vector3(_rng.randf_range(-0.36,0.36),0,_rng.randf()*0.06)
		_vine(center + delta.rotated(Vector3.UP,yaw),yaw,_rng.randf_range(0.37,2.27))


func _vine(start: Vector3,yaw: float,length_: float) -> void:
	var phase := _rng.randf()*TAU
	for i in int(length_*19):
		var h := float(i)*0.053
		var delta := Vector3(sin(phase+h*5)*0.07+0.052*(i%2-0.5),-h,0.018*cos(i))
		var scale_ := _rng.randf_range(0.68,1.32)*(1.0-0.47*h/length_)
		var rot := Basis(Vector3.UP,yaw+_rng.randf_range(-0.38,0.38))*Basis(Vector3.BACK,0.67*(i%2-0.5))
		_groups[4].append(Transform3D(rot.scaled(Vector3.ONE*scale_),start+delta.rotated(Vector3.UP,yaw)))


func _place(kind: int, point: Vector3, scale_: float) -> void:
	var rot := Basis(Vector3.UP,_rng.randf()*TAU)
	_groups[kind].append(Transform3D(rot.scaled(Vector3.ONE*scale_),point))


func _tri(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	if normal.y < 0.0:
		normal = -normal
	_brush.set_normal((normal+Vector3.UP*0.83).normalized())
	_brush.set_color(color)
	for point in [a,b,c]:
		_brush.add_vertex(point)


func _leaf(base: Vector3, axis: Vector3, side: Vector3, color: Color) -> void:
	var mid := base + axis*0.48
	var ridge := mid + Vector3.UP*0.014 + Vector3.BACK*0.008
	for s: float in [-1,1]:
		var shoulder := mid + side*s
		var tip := base + axis
		var ink := color.darkened(0.10 if s < 0 else 0.0)
		_tri(base,shoulder,ridge,ink)
		_tri(shoulder,tip,ridge,ink.lightened(0.045))


func _flower(kind: int) -> void:
	var green := Color("58733a")
	var top := Vector3(0.05,0.39 if kind != 2 else 0.53,0.04)
	for i in 3:
		var w := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3)*0.004
		_tri(w,-w,top,green.darkened(0.13))
	for i in 8:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.39)
		_leaf(top * (0.03+0.091*i),dir*(0.14-0.011*i)+Vector3.UP*(0.09+0.05*sin(i)),dir.cross(Vector3.UP)*0.032,green.darkened(0.2-0.021*i))
	var petals := 6 if kind == 0 else 10
	for i in petals:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/petals)
		var center := top
		var radius := 0.067 if kind == 0 else 0.048
		if kind == 2:
			center.y -= i*0.015
			radius = 0.034
		var left := dir.cross(Vector3.UP) * radius * (0.51 if kind == 0 or kind == 2 else 0.29)
		var edge := center+dir*radius+Vector3.UP*(0.022+0.013*sin(i*2.1))
		var c: Color = BLOOMS[kind].lightened(_rng.randf_range(0.0,0.18))
		_tri(center,edge-left,edge+left,c)
		_tri(edge-left,edge+left,edge+dir*0.013+Vector3.UP*0.006,c.lightened(0.10))
		_tri(center+Vector3.UP*0.019,center+dir*0.017+left*0.5,center+dir*0.017-left*0.5,Color("d19b36"))


func _build_group(kind: int) -> void:
	_brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == 4:
		_leaf(Vector3.ZERO,Vector3(0,-0.18,0.045),Vector3(0.079,0,0),Color("476835"))
	else:
		_flower(kind)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mat.roughness = 0.87
	_brush.set_material(mat)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _brush.commit()
	batch.use_colors = true
	batch.instance_count = _groups[kind].size()
	for i in batch.instance_count:
		batch.set_instance_transform(i,_groups[kind][i])
		batch.set_instance_color(i,Color.WHITE.darkened(_rng.randf_range(0,0.32)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_groups[kind].clear()
