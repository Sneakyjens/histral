extends RefCounted
## Schulterlage mit gefaltetem Kragen, längerem Rücken und eingewebtem Saum.
const CLOTH := Color("913f32")
const HEM := Color("e6b968")
const RINGS := [
	[0.077,0.084,1.549,0.0],[0.12,0.123,1.56,0.0],[0.139,0.14,1.524,0.0],
	[0.129,0.128,1.512,0.0],[0.205,0.173,1.546,0.04],[0.302,0.208,1.505,0.19],
	[0.321,0.203,1.42,0.68],[0.315,0.197,1.378,0.8],[0.317,0.198,1.368,0.85],
	[0.32,0.199,1.354,0.93],[0.32,0.199,1.348,0.96],[0.321,0.199,1.34,1.0]
]
static var _mesh: ArrayMesh


static func point(i: int, step: int) -> Vector3:
	var t := TAU*step/48.0
	var row: Array = RINGS[i]
	var fold: float = sin(t*12.0)*0.009*row[3]
	var cover: float = smoothstep(0.0,0.65,row[3])
	var drop := pow(absf(sin(t)),3.0)*(0.23 if sin(t)<0 else 0.075)
	return Vector3(cos(t)*(row[0]+fold+0.026*cover),row[2]-row[3]*drop,sin(t)*(row[1]+fold+0.035*cover)-0.025)


static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RINGS.size()-1:
		for j in 48:
			var tone := HEM if i in [7,9] else CLOTH.darkened(0.27 if i in [2,3,10] else 0.0)
			for k in [0,1,2,2,1,3]:
				tool.set_color(tone.darkened(0.06*(1+sin(TAU*(j+k%2)/4.0))))
				tool.add_vertex(point(i+k/2,j+k%2))
	tool.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.98
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(mat)
	_mesh = tool.commit()
	return _mesh


static func attach(rig: Skeleton3D) -> MeshInstance3D:
	var joint := rig.find_bone("UpperChest")
	if joint < 0:
		return null
	var anchor := BoneAttachment3D.new()
	anchor.bone_name = "UpperChest"
	rig.add_child(anchor)
	var cloth := MeshInstance3D.new()
	cloth.mesh = mesh()
	cloth.transform = rig.get_bone_global_rest(joint).affine_inverse()
	anchor.add_child(cloth)
	return cloth
