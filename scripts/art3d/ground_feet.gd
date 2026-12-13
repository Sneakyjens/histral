extends SkeletonModifier3D
## Setzt nach der Animation beide Füße auf den echten Boden (Hang, Stufe) und senkt dafür die Hüfte.
## Auf ebenem Boden bleibt die Animation unverändert.
const REACH := 0.45  # größter Höhenunterschied, den ein Bein ausgleicht
const FAR := 26.0  # weiter weg sieht man es nicht

var figure: Node3D
var active_goal := 1.0  # 0 bei Sprung und Rolle
var _weight := 1.0
var _height := [0.0,0.0]
var _normal := [Vector3.UP,Vector3.UP]
var _drop := 0.0
var _exclude: Array[RID] = []


func _ready() -> void:
	var node: Node = figure
	while node != null:
		if node is CollisionObject3D:
			_exclude.append(node.get_rid())
		node = node.get_parent()


func _process_modification() -> void:
	var rig := get_skeleton()
	var camera := get_viewport().get_camera_3d()
	if rig == null or figure == null or (camera != null and camera.global_position.distance_to(figure.global_position) > FAR):
		return
	var delta := get_process_delta_time()
	var follow := 1.0-exp(-16.0*delta)
	_weight = lerpf(_weight,active_goal,1.0-exp(-12.0*delta))
	var space := figure.get_world_3d().direct_space_state
	var ground := figure.global_position.y
	var feet := []
	for i in 2:
		var pose := rig.get_bone_global_pose(rig.find_bone(["LeftFoot","RightFoot"][i]))
		feet.append(pose)
		var at := rig.global_transform*pose.origin
		var query := PhysicsRayQueryParameters3D.create(Vector3(at.x,ground+REACH+0.1,at.z),Vector3(at.x,ground-REACH,at.z),1,_exclude)
		var hit := space.intersect_ray(query)
		var high := 0.0
		var normal := Vector3.UP
		# Steile Flächen sind Wände oder Kanten, dort bleibt der Fuß bei der Animation.
		if not hit.is_empty() and hit.normal.y > 0.7:
			high = hit.position.y-ground
			normal = hit.normal
		_height[i] = lerpf(_height[i],high,follow)
		_normal[i] = _normal[i].lerp(normal,follow).normalized()
	_drop = lerpf(_drop,clampf(minf(_height[0],_height[1]),-REACH,0.12),follow)
	if _weight < 0.01 or (absf(_height[0]) < 0.004 and absf(_height[1]) < 0.004 and absf(_drop) < 0.004):
		return
	var size := rig.global_basis.get_scale().y
	var hips := rig.find_bone("Hips")
	var body := rig.get_bone_global_pose(hips)
	body.origin.y += _drop*_weight/size
	rig.set_bone_global_pose(hips,body)
	for i in 2:
		var foot: Transform3D = feet[i]
		foot.origin.y += _height[i]*_weight/size
		# Nur der aufgesetzte Fuß folgt der Neigung.
		var planted := 1.0-smoothstep(0.02,0.14,(feet[i].origin.y-rig.get_bone_global_rest(rig.find_bone("LeftFoot")).origin.y)*size)
		var up: Vector3 = (rig.global_basis.inverse()*_normal[i]).normalized()
		foot.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP,up),planted*_weight))*foot.basis
		_bend(rig,["Left","Right"][i],foot)


## Zwei-Knochen-Lösung: das Knie behält seine Richtung aus der Animation.
func _bend(rig: Skeleton3D,side: String,foot: Transform3D) -> void:
	var upper := rig.find_bone(side+"UpperLeg")
	var lower := rig.find_bone(side+"LowerLeg")
	var last := rig.find_bone(side+"Foot")
	var a := rig.get_bone_global_pose(upper)
	var b := rig.get_bone_global_pose(lower)
	var c := rig.get_bone_global_pose(last)
	var long_a := a.origin.distance_to(b.origin)
	var long_b := b.origin.distance_to(c.origin)
	var line := foot.origin-a.origin
	var reach := clampf(line.length(),absf(long_a-long_b)+0.01,(long_a+long_b)*0.998)
	var way := line.normalized()
	var swing := Quaternion((c.origin-a.origin).normalized(),way)
	var knee := (swing*(b.origin-a.origin)).slide(way)
	if knee.length() < 0.005:
		knee = Vector3.BACK.slide(way)
	var along := (long_a*long_a+reach*reach-long_b*long_b)/(2.0*reach)
	var joint := a.origin+way*along+knee.normalized()*sqrt(maxf(0.0,long_a*long_a-along*along))
	var end := a.origin+way*reach
	a.basis = Basis(Quaternion((b.origin-a.origin).normalized(),(joint-a.origin).normalized()))*a.basis
	b.basis = Basis(Quaternion((c.origin-b.origin).normalized(),(end-joint).normalized()))*b.basis
	rig.set_bone_global_pose(upper,a)
	rig.set_bone_global_pose(lower,Transform3D(b.basis,joint))
	rig.set_bone_global_pose(last,Transform3D(foot.basis,end))
