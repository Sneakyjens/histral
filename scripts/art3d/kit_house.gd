class_name KitHouse
extends "res://scripts/art3d/village_mesh.gd"
## Fachwerk, Schieferdächer und Mauerwerk mit individuellen Fassaden.
var _half := 3.0
var _eaves := 3.0
var _rise := 2.8
var _lime := Color("f5e1bd")
var _slate := Color("606b74")
var _shutter := Color("485e5c")
var _shop := ""
var _room := preload("res://scripts/art3d/village_room.gd").new()


static func build(parent: Node3D, center: Vector3, cells: Vector2i, yaw: float, shop: String) -> void:
	var house := Node3D.new()
	house.position = center
	house.rotation.y = yaw
	parent.add_child(house)
	var builder := KitHouse.new()
	builder._construct(house, cells.x, shop)


func _construct(house: Node3D, half: int, shop: String) -> void:
	rng.seed = hash(shop)
	_shop = shop
	_half = float(half)
	if shop == "Inn":
		_eaves = 4.85
		_rise = 2.42
		_shutter = Color("97453a")
	elif shop == "Mill":
		_eaves = 3.28
		_rise = 2.82
		_lime = Color("ebd5b9")
		_slate = Color("795445")
	elif shop == "Dairy":
		_eaves = 3.02
		_rise = 2.5
		_lime = Color("efe3c6")
		_slate = Color("7d7463")
		_shutter = Color("3f6276")
	else:
		_eaves = 2.94
		_rise = 2.23
		_slate = Color("55716b")
		_lime = Color("e6d6ad")
	_room.shop = shop
	_room.half = _half
	_room.door_x = 1.0 if half == 2 else 0.0
	house.add_child(_room)
	piece("gable", Vector3(0, _eaves + _rise/2, 0), Vector3(_half*2, _rise, 4), _lime, LIME)
	for i in 4:
		var front := i % 2 == 0
		var span := _half if front else 2.0
		frame = Transform3D(Basis(Vector3.UP, PI * 0.5 * i), Vector3.ZERO).translated_local(Vector3(0,0,2.0 if front else _half))
		_wall(span, front, i == 0)
	frame = Transform3D.IDENTITY
	_roof()
	var chimney := Vector3(-_half * 0.56, _eaves + _rise * 0.65, -0.75)
	box(chimney, Vector3(0.65, 2.35, 0.72), Color("c5afa1"), STONE)
	for level in 3:
		box(chimney + Vector3.UP*(1.0+level*0.12), Vector3(0.79, 0.09, 0.86), Color("887267"), "slate")
	finish(house)


func _panel(x: float, width: float, bottom := 0.0) -> void:
	var center := Vector3(x, (_eaves + bottom)/2, -0.085)
	var size := Vector3(width, _eaves - bottom, 0.17)
	box(center, size, _lime, STONE if _shop == "Mill" else LIME)
	_room.solid(frame.translated_local(center), size)
	if bottom == 0:
		box(Vector3(x,0.30,-0.06),Vector3(width,0.61,0.24),Color("b9aea0"),STONE)
		box(Vector3(x,0.61,0.055),Vector3(width,0.17,0.17))


func _wall(span: float, gable: bool, entrance: bool) -> void:
	if entrance:
		for side in [-1, 1]:
			var width: float = span - 0.73 - side * _room.door_x
			_panel(side * (span - width/2), width)
		_panel(_room.door_x, 1.46, 2.16)
	else:
		_panel(0, span*2)
	for h: float in [2.80, _eaves]:
		if h == 2.80 and _eaves < 3.1:
			continue
		box(Vector3(0,h,0.055), Vector3(2*span+0.18,0.17,0.17))
	var count := roundi(span)
	for i in count + 1:
		var x := i*2.0-span
		box(Vector3(x, _eaves/2, 0.045), Vector3(0.185,_eaves,0.18))
		if i == count:
			continue
		x += 1.0
		if entrance and i == count / 2:
			_door(x)
		else:
			_window(x,1.52,0.84,true)
		if _eaves > 4:
			_window(x,3.83,0.74,false)
			for side: int in [-1,1]:
				beam(Vector3(x+0.94*side,3.54,0.065),Vector3(x+0.49*side,2.86,0.065),0.105,0.12)
				box(Vector3(x+side*0.77,2.69,0.21),Vector3(0.13,0.23,0.58),OAK)
	if not gable:
		return
	var ridge := _eaves + _rise
	box(Vector3(0,_eaves+_rise/2,0.07), Vector3(0.18,_rise,0.16))
	for side: int in [-1,1]:
		beam(Vector3(0,ridge,0.08),Vector3(side*span,_eaves,0.08),0.18,0.19)
		beam(Vector3(0,_eaves+0.1,0.065),Vector3(side*span*0.58,_eaves+0.39*_rise,0.065),0.115,0.14)
		for j: int in [1,2,3]:
			var h := _rise*(1.0-j*0.24)
			box(Vector3(span*side*j*0.24,_eaves+h/2,0.03), Vector3(0.10,h,0.12))
	if _shop != "Mill":
		var eye := Vector3(0,_eaves+0.40*_rise,0.19)
		disc(eye,0.46,0.15,DARK,WOOD)
		disc(eye+Vector3.BACK*0.09,0.35,0.055,Color("3b3330"),"glass")
		for i in 4:
			box(eye+Vector3.BACK*0.13,Vector3(0.73,0.04,0.04),OAK,WOOD,i*PI/4.0)


func _window(x: float, y: float, width: float, shutters: bool) -> void:
	var base := frame
	frame = frame.translated_local(Vector3(x,y,0.055))
	var w := width/2
	box(Vector3(0,0,0.015), Vector3(width+0.16,1.33,0.10))
	box(Vector3(0,0,0.079), Vector3(width,1.18,0.045), Color("34404a"),"glass")
	for i: int in [-1,0,1]:
		box(Vector3(0,0.30*i,0.116),Vector3(width,0.033,0.04),OAK)
		box(Vector3(w*0.5*i,0,0.118),Vector3(0.024,1.18,0.035),DARK)
	for side: int in [-1,1]:
		box(Vector3(0,0.67*side,0.09), Vector3(width+0.39,0.10,0.25),OAK)
		if shutters:
			var cx := side*(w+0.285)
			for k: int in [-1,0,1]:
				box(Vector3(cx+k*0.122,0,0.05),Vector3(0.116,1.20,0.08),_shutter.lightened(0.035*(k+1)))
			for h: float in [-0.38,0.38]:
				box(Vector3(cx,h,0.108), Vector3(0.37,0.064,0.036),IRON,"metal")
				disc(Vector3(cx, h, 0.137),0.023,0.024,GOLD,"metal")
	frame = base


func _door(x: float) -> void:
	var base := frame
	var walls := parts
	parts = {}
	_room.hinge.position = Vector3(x-0.735,0,2.2)
	frame = Transform3D(Basis.IDENTITY, Vector3(0.735,0,-0.14))
	disc(Vector3(0,1.63,0.012),0.72,0.19,DARK,WOOD)
	box(Vector3(0,0.82,0.02), Vector3(1.44,1.65,0.18))
	for i in 9:
		var px := (i-4)*0.134
		var h := 1.64 + sqrt(0.61*0.61-px*px)
		box(Vector3(px,h/2,0.145),Vector3(0.128,h,0.093),OAK.darkened(rng.randf()*0.16))
	for i in 13:
		var t := (i+0.5)*PI/13
		box(Vector3(cos(t)*0.687,1.64+sin(t)*0.687,0.162),Vector3(0.146,0.163,0.21),DARK,WOOD,t)
	for s: int in [-1,1]:
		box(Vector3(s*0.69,0.82,0.14),Vector3(0.145,1.64,0.175))
	for h: int in [0.33,1.43]:
		box(Vector3(-0.26,h,0.212),Vector3(0.84,0.08,0.043),IRON,"metal")
		for j in 4:
			disc(Vector3(-0.55+j*0.195,h,0.237),0.017,0.038,GOLD,"metal")
	disc(Vector3(0.40,0.98,0.216),0.10,0.03,IRON,"metal")
	disc(Vector3(0.40,0.98,0.252),0.057,0.10,GOLD,"metal")
	disc(Vector3(0,1.82,0.208),0.235,0.05,DARK,WOOD)
	disc(Vector3(0,1.82,0.242),0.19,0.033,Color("372b1c"),"glass")
	for i in 2:
		box(Vector3(0,1.82,0.277), Vector3(0.39,0.04,0.038),IRON,"metal",PI/4+i*PI/2)
	finish(_room.hinge)
	parts = walls
	frame = base


func _roof() -> void:
	var slope := atan2(_rise,_half)
	var len_ := Vector2(_half,_rise).length()+0.42
	var rows := ceili(len_/0.265)
	var pitch := len_/rows
	for s: int in [-1,1]:
		var apex := Vector3(0,_eaves+_rise,0)
		var rot := Basis(Vector3.BACK,-s*slope)
		frame = Transform3D(rot,apex)
		box(Vector3(s*len_/2,0,0),Vector3(len_,0.16,4.98))
		for row in rows:
			var x := s*(row+0.5)*pitch
			for i in 17:
				var z := (i-8)*0.296 + (row%2-0.5)*0.11
				var tint := _slate.lightened(rng.randf_range(0.01,0.13))
				box(Vector3(x,0.116+rng.randf()*0.012,z),Vector3(pitch+0.082,0.063,0.291),tint,"slate",s*0.16)
		for end: int in [-1,1]:
			box(Vector3(s*len_/2,0,2.51*end),Vector3(len_+0.21,0.25,0.18),OAK)
			box(Vector3(s*len_/2,-0.062,2.606*end),Vector3(len_+0.16,0.043,0.025),DARK)
		for i in 10:
			box(Vector3(s*(len_-0.26),-0.13,i*0.51-2.295),Vector3(0.63,0.14,0.115))
	frame = Transform3D.IDENTITY
	for i in 16:
		box(Vector3(0,_eaves+_rise+0.12,(i-7.5)*0.33),Vector3(0.32,0.21,0.322),_slate.lightened(0.17),"slate")
