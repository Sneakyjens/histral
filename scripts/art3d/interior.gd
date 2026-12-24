extends "res://scripts/art3d/village_mesh.gd"
## Die Arbeitsfläche sitzt in jedem Raum gegenüber dem Eingang.
const LINEN := Color("f0d496")
const GREEN := Color("365e49")
const RED := Color("953a29")


func furnish(room, bundle: Node3D) -> void:
	var w: float = room.half
	var tint: Color = {"Inn":RED, "Mill":Color("355064"), "Herbs":GREEN, "Dairy":Color("3f6276")}[room.shop]
	rng.seed = hash(room.shop)
	for i in 20:
		box(Vector3(0,-0.01,-1.9+i*0.2),Vector3(w*2,0.07,0.197),OAK.darkened(rng.randf()*0.22))
	box(Vector3(0,2.88,0), Vector3(w*2,0.12,4),OAK)
	for i in [-1,0,1]:
		box(Vector3(0,2.73,i*1.52),Vector3(w*2,0.2,0.2))
	for side: int in [-1,1]:
		var x := side*(w-0.27)
		for z in [-1.57,1.57]:
			box(Vector3(x,1.36,z),Vector3(0.18,2.72,0.18))
			beam(Vector3(x,2.04,z),Vector3(x-0.68*side,2.74,z),0.11,0.14)
		box(Vector3(x,0.34,0),Vector3(0.13,0.65,3.54))
		box(Vector3(x,0.67,0),Vector3(0.18,0.075,3.54),OAK)
		# Farbige Wandbehänge mit eingewebten Rauten
		frame = Transform3D(Basis(Vector3.UP,-side*PI/2),Vector3(x,1.72,-0.27 if w == 2 else 0.0))
		if w == 2:
			frame.basis = frame.basis.scaled_local(Vector3(0.65,0.68,1.0))
		box(Vector3(0,0.75,0),Vector3(1.48,0.057,0.06),GOLD,"metal")
		box(Vector3.ZERO,Vector3(1.12,1.44,0.04),tint,LIME)
		for j in [-1,1]:
			box(Vector3(j*0.48,0,0.026),Vector3(0.022,1.4,0.015),LINEN,"paint")
			for k in [-1,1]:
				box(Vector3(0.16*j,0.16*k,0.029),Vector3(0.46,0.033,0.02),LINEN,"paint",-j*k*PI/4)
		disc(Vector3(0,0,0.035),0.124,0.025,GOLD,"metal")
		frame = Transform3D.IDENTITY
	box(Vector3(0,0.64,-1.79),Vector3(w*2,0.095,0.10))
	# Teppich
	box(Vector3(0,0.032,0.46),Vector3(2.42,0.01,2.23),tint,"paint")
	for s in [-1,1]:
		for n in [0,0.08]:
			box(Vector3(s*(1.14-n),0.04,0.46),Vector3(0.027,0.004,2.12),GOLD,"paint")
			box(Vector3(0,0.04,0.46+s*(1.05-n)),Vector3(2.26,0.004,0.027),GOLD,"paint")
		for i in 17:
			box(Vector3(i*0.12-0.96,0.04,0.46+s*0.87),Vector3(0.065,0.005,0.065),LINEN,"paint")
	var light := OmniLight3D.new()
	light.position = Vector3(0.38,2.25,0.18)
	light.light_color = Color("ffdbab")
	light.light_energy = 2.85
	light.omni_range = 4.0
	light.shadow_enabled = true
	room.add_child(light)
	var width := 2*w - 0.84
	room.solid(Transform3D(Basis.IDENTITY,Vector3(0,0.48,-1.35)), Vector3(width,0.96,0.92))
	if room.shop == "Herbs":
		room.solid(Transform3D(Basis.IDENTITY,Vector3(0,0.49,-0.86)),Vector3(1.64,0.96,0.39))
	box(Vector3(0,0.44,-1.37),Vector3(width-0.18,0.88,0.66))
	box(Vector3(0,0.9,-1.34),Vector3(width,0.12,0.86),OAK)
	for i in int(width/0.32):
		box(Vector3(-width/2+0.20+i*0.32,0.46,-1.03),Vector3(0.305,0.8,0.06),OAK)
	prop(room,"wooden_lantern_01",Vector3(0.71 if room.shop == "Mill" else 0.94,0.96,-1.14),0.3)
	for level in [1.46,1.99]:
		if room.shop == "Mill":
			break
		for side in [-1,1]:
			var x: float = side*(w/2+0.16)
			box(Vector3(x,level,-1.63),Vector3(w-0.95,0.07,0.38),OAK)
			for i in int((w-1.0)*4):
				if room.shop != "Herbs" and rng.randf() < 0.36:
					continue
				if room.shop == "Dairy":
					if i%2 == 0:
						piece("round",Vector3(x-(w-1.25)*0.5+i*0.25,level+0.1,-1.6),Vector3(0.33,0.13,0.33),Color("d9a850").darkened(rng.randf()*0.2),LIME)
					continue
				var p := Vector3(x-(w-1.25)*0.5+i*0.25,level+0.04,-1.61)
				if absf(p.x) < 0.89 and room.shop == "Inn":
					continue
				_jar(p,[GREEN,RED,LINEN,Color("3e6168")][rng.randi_range(0,3)])
	if room.shop == "Inn":
		_oven(room)
	elif room.shop == "Mill":
		_ledger()
		for side in [-1,1]:
			for i in 3:
				var p := Vector3(side*(1.34+i*0.43),0.96,-1.47)
				var h := rng.randf_range(0.4,0.73)
				for ring in 11:
					var d := 0.41-0.18*pow(float(ring)/10,4)
					piece("round",p+Vector3.UP*(ring+0.5)*h/11,Vector3(d,h/10.7,d),Color("c4a479") if ring != 7 else RED,LIME)
				for j in 65:
					var a := rng.randf()*TAU
					var r := rng.randf()*0.10
					piece("round",p+Vector3(r*cos(a),h+0.09-r*0.8,r*sin(a)),Vector3(0.036,0.022,0.028),LINEN.darkened(rng.randf()*0.28),"paint")
			box(Vector3(side*1.77,1.97,-1.65),Vector3(1.59,0.08,0.38),OAK)
			for i in 9:
				var h := rng.randf_range(0.29,0.54)
				var x: float = side*(1.15+i*0.15)
				box(Vector3(x,2.01+h/2,-1.61),Vector3(0.14,h,0.26),[DARK,RED,GREEN][i%3],LIME)
				for y in [2.08,1.97+h]:
					box(Vector3(x,y,-1.472),Vector3(0.14,0.018,0.02),GOLD,"paint")
	elif room.shop == "Dairy":
		_tally()
	else:
		_rack(room,bundle)
	if w > 2:
		for side: int in [-1,1]:
			var at := Vector3(side*2.12,0.027,0.03)
			prop(room,"wine_barrel_01" if side < 0 else "wooden_crate_01",at,side*0.12)
			room.solid(Transform3D(Basis.IDENTITY,at+Vector3.UP*0.4),Vector3(0.81,0.8,0.74))
		prop(room,"wooden_bucket_01", Vector3(-2.01,0.03,0.67))
	finish(room)


func _jar(at: Vector3, color: Color) -> void:
	var h := rng.randf_range(0.13,0.25)
	for part in [[0.08,0.16,0.125,color],[0.44,0.68,0.151,color],[0.80,0.11,0.139,color],[0.9,0.14,0.116,color],[1.04,0.21,0.071,color],[1.18,0.09,0.093,GOLD],[1.28,0.12,0.058,OAK],[0.5,0.13,0.154,LINEN]]:
		piece("round",at+Vector3.UP*(part[0]*h),Vector3(part[2],part[1]*h,part[2]),part[3],"metal" if part[3]==GOLD else LIME)


func _ledger() -> void:
	box(Vector3(0,1.00,-1.26),Vector3(0.81,0.06,0.51),RED)
	for s in [-1,1]:
		box(Vector3(s*0.19,1.051,-1.26),Vector3(0.37,0.048,0.47),LINEN,LIME,s*0.06)
		for i in 9:
			box(Vector3(s*0.19,1.079,-1.43+i*0.041),Vector3(rng.randf_range(0.14,0.31),0.008,0.007),DARK,"paint",s*0.06)
	disc(Vector3(0,1.89,-1.67),0.58,0.17,DARK,WOOD)
	disc(Vector3(0,1.89,-1.57),0.5,0.06,OAK,WOOD)
	for i in 6:
		box(Vector3(0,1.89,-1.52),Vector3(1.04,0.047,0.06),DARK,WOOD,i*PI/6)
	for i in 24:
		var a := TAU*i/24
		box(Vector3(0.595*cos(a),1.89+0.595*sin(a),-1.67),Vector3(0.11,0.071,0.155),OAK,WOOD,a)
	disc(Vector3(0,1.89,-1.45),0.13,0.14,IRON,"metal")


## Kerbtafel über dem Tisch und eine kleine Käsepresse
func _tally() -> void:
	box(Vector3(0,1.42,-1.66),Vector3(1.0,0.86,0.07),DARK)
	box(Vector3(0,1.42,-1.615),Vector3(0.88,0.74,0.03),Color("2f3a38"),"paint")
	for row in 4:
		for i in 3+(row*5)%7:
			box(Vector3(-0.34+i*0.055,1.65-row*0.16,-1.595),Vector3(0.012,0.1,0.006),LINEN,"paint",0.12 if i%5!=4 else 0.8)
	for side in [-1,1]:
		box(Vector3(1.75+side*0.27,1.28,-1.3),Vector3(0.09,0.66,0.12),OAK)
	box(Vector3(1.75,1.58,-1.3),Vector3(0.7,0.11,0.16),OAK)
	piece("round",Vector3(1.75,1.44,-1.3),Vector3(0.06,0.3,0.06),IRON,"metal")
	piece("round",Vector3(1.75,1.07,-1.3),Vector3(0.4,0.2,0.4),LINEN,LIME)
	piece("round",Vector3(1.75,1.21,-1.3),Vector3(0.43,0.07,0.43),DARK,WOOD)


func _oven(room: Node3D) -> void:
	box(Vector3(0,1.86,-1.57),Vector3(1.47,1.8,0.5),Color("b59779"),STONE)
	disc(Vector3(0,1.38,-1.26),0.394,0.14,Color("221911"),"paint")
	box(Vector3(0,1.17,-1.25),Vector3(0.79,0.42,0.13),Color("221911"),"paint")
	for i in 13:
		var a := PI*i/12.0
		box(Vector3(cos(a)*0.49,1.37+0.49*sin(a),-1.22),Vector3(0.21,0.12,0.21),Color("b46a42"),LIME,a)
	for i in 12:
		box(Vector3(rng.randf_range(-0.25,0.25),rng.randf_range(1.0,1.09),-1.15),Vector3(0.18,0.045,0.11),Color("35211b"),WOOD,rng.randf_range(-0.39,0.39))
	var flame := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.78,0.57)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://scripts/art3d/hearth.gdshader")
	quad.material = shader
	flame.mesh = quad
	flame.position = Vector3(0,1.34,-1.14)
	room.add_child(flame)
	var fire := OmniLight3D.new()
	fire.position = Vector3(0,1.28,-1.02)
	fire.light_color = Color("ff7929")
	fire.omni_range = 1.56
	fire.light_energy = 1.4
	room.add_child(fire)


func _rack(room: Node3D, bundle: Node3D) -> void:
	_jar(Vector3(-0.96,0.96,-1.18),GREEN)
	box(Vector3(0,2.34,-1.39),Vector3(1.52,0.071,0.08),OAK)
	for i in [-1,0,1]:
		var start := Vector3(0.42*i,2.34,-1.39)
		box(start-Vector3.UP*0.13,Vector3(0.016,0.26,0.016),LINEN,"paint")
		for k in 21:
			var end := start+Vector3(rng.randf_range(-0.15,0.15),rng.randf_range(-0.8,-0.47),rng.randf_range(-0.09,0.09))
			beam(start-Vector3.UP*0.23,end,0.024,0.026,GREEN.lightened(rng.randf()*0.28),"paint")
			disc(end,0.031,0.05,Color("976496") if i else LINEN,"paint")
	var herbs := preload("res://scripts/art3d/village_mesh.gd").new()
	for i in 28:
		var end := Vector3(rng.randf_range(0.17,0.34),rng.randf_range(1.0,1.12),rng.randf_range(-1.36,-1.1))
		herbs.beam(Vector3(-0.24,1.0,-1.23),end,0.023,0.024,GREEN.lightened(rng.randf()*0.32),"paint")
		herbs.disc(end,0.027,0.047,Color("a381ad"),"paint")
	herbs.disc(Vector3(-0.11,1.021,-1.23),0.04,0.14,GOLD,"paint")
	herbs.finish(bundle)
