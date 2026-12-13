extends RefCounted
## Baumformen werden einmal pro Variante gebaut und auch für die wachsenden Bäume benutzt.
static var _cache := {}
var _rng := RandomNumberGenerator.new()
var _bark := SurfaceTool.new()
var _leaf := SurfaceTool.new()


static func make(species: int, variant: int) -> MeshInstance3D:
	var id := species * 10 + variant % 3
	if not _cache.has(id):
		var builder = load("res://scripts/art3d/woodland.gd").new()
		_cache[id] = builder._grow(species,id)
	var tree := MeshInstance3D.new()
	tree.mesh = _cache[id]
	tree.set_meta("tree",true)
	return tree


func _grow(species: int, id: int) -> ArrayMesh:
	_rng.seed = id + 452
	_bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pine := species == 1
	var height := _rng.randf_range(7.7,10.6) if pine else _rng.randf_range(5.85,7.25)
	var stem := Vector3.ZERO
	var color := Color("45634a") if pine else (Color("7d9045") if species == 0 else Color("598458"))
	color = color.darkened(_rng.randf_range(0,0.22))
	for i in 7:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7)
		_branch(dir*0.68-Vector3.UP*0.06,Vector3.UP*0.62,0.085,0.16)
	for layer in 10:
		var point := stem + Vector3(_rng.randf_range(-0.09,0.09),height*0.1,_rng.randf_range(-0.09,0.09))
		_branch(stem,point,0.25-layer*0.022,0.235-layer*0.022)
		stem = point
		if pine and layer > 0:
			for j in 9:
				var dir := Vector3.RIGHT.rotated(Vector3.UP,j*TAU/9.0 + layer*1.56)
				var radius := (1.0-layer*0.092)*_rng.randf_range(2.15,3.0)
				var tip := stem + dir*radius - Vector3.UP*radius*0.24
				_branch(stem,tip,0.051,0.009)
				for k in 6:
					var f := k/6.0
					var anchor := stem.lerp(tip,f)
					var side := dir.cross(Vector3.UP)*(1.0-f*0.72)*radius*0.28
					var peak := anchor+Vector3.UP*(0.62-f*0.42)
					for s: float in [-1,1]:
						var end := anchor+dir*radius*0.36+side*s-Vector3.UP*_rng.randf_range(0.13,0.38)
						_triangle(peak,anchor+dir*radius*0.31,end,color.darkened(_rng.randf_range(0.03,0.3)))
						_triangle(peak,anchor+side*s*0.73,end,color.lightened(_rng.randf_range(0.0,0.07)))
		if not pine and layer in [2,3,4,5,6,7,8,9]:
			for j in 3:
				var angle := j*TAU/3.0 + layer*1.16
				var dir := Vector3.RIGHT.rotated(Vector3.UP,angle)
				var width := _rng.randf_range(1.65,2.77) * (1.0 - smoothstep(5,11,layer)*0.82)
				var joint := stem+dir*width*0.50+Vector3.UP*0.81
				_branch(stem,joint,0.12,0.074)
				for s: float in [-1,1]:
					var tip := joint + dir.rotated(Vector3.UP,0.54*s)*width*0.56+Vector3.UP*_rng.randf_range(0.45,1.30)
					_branch(joint,tip,0.074,0.019)
					_cluster(tip,color.lightened(layer*0.008))
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = preload("res://assets/polyhaven/textures/weathered_planks/weathered_planks_diff_1k.jpg")
	wood.albedo_color = Color("987357")
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3(0.54,0.19,0.54)
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bark.set_material(wood)
	var mesh := _bark.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	mat.roughness = 1.0
	_leaf.set_material(mat)
	_leaf.commit(mesh)
	return mesh


func _branch(a: Vector3,b: Vector3,ra: float,rb: float) -> void:
	var axis := (b-a).normalized()
	var ortho := axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	for i in 7:
		var n := ortho.rotated(axis,TAU*i/7)
		var m := ortho.rotated(axis,TAU*(i+1)/7)
		_bark.set_normal((n+m).normalized())
		for p in [a+n*ra,b+n*rb,b+m*rb,a+n*ra,b+m*rb,a+m*ra]:
			_bark.add_vertex(p)


func _cluster(center: Vector3, color: Color) -> void:
	var scale_ := _rng.randf_range(0.84,1.34)
	for i in 57:
		var phi := _rng.randf_range(-1,1)
		var dir := Vector3(sqrt(1.0-phi*phi),phi,0).rotated(Vector3.UP,i*2.4)
		var point := center + dir*Vector3(1,0.78,1)*scale_*_rng.randf_range(0.39,1)
		var side := dir.cross(Vector3.UP).normalized()*_rng.randf_range(0.16,0.41)
		var tip := point+dir*0.44-Vector3.UP*0.18
		var tint := color.darkened(_rng.randf_range(0.0,0.25)-phi*0.12)
		_triangle(point+Vector3.UP*0.27,point-side,tip,tint)
		_triangle(tip,point+side,point+Vector3.UP*0.27,tint.lightened(0.035))


func _triangle(a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	_leaf.set_color(color)
	var normal := (c-a).cross(b-a).normalized()
	_leaf.set_normal((normal+Vector3.UP*1.32).normalized())
	for p in [a,b,c]:
		_leaf.add_vertex(p)
