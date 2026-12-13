extends SkeletonModifier3D
## Dreht nach der Animation Brust, Hals und Kopf zur Seite. Die Füße bleiben stehen.
const SHARE := {"UpperChest":0.14,"Neck":0.36,"Head":0.5}
var yaw := 0.0


func _process_modification() -> void:
	var rig := get_skeleton()
	if rig == null or absf(yaw) < 0.002:
		return
	var up := (rig.global_basis.inverse()*Vector3.UP).normalized()
	for bone: String in SHARE:
		var index := rig.find_bone(bone)
		if index < 0:
			continue
		var pose := rig.get_bone_global_pose(index)
		pose.basis = Basis(up,yaw*SHARE[bone])*pose.basis
		rig.set_bone_global_pose(index,pose)
