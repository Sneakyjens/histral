extends PlayerSync
## Bewegung eines Bots: läuft im Kreis und merkt sich, wen er sieht.
var seen := {}  # peer_id -> letzte Position
var corrections := 0
var bytes := 0


func _ready() -> void:
	pass


func _process(_delta: float) -> void:
	pass


func send(pos: Vector3) -> void:
	_rpc_pose.rpc_id(1, pos, 0.0, true, "")


@rpc("authority", "unreliable")
func _rpc_poses(packet: PackedByteArray) -> void:
	bytes += packet.size()
	for pose: Array in unpack(packet):
		seen[pose[0]] = pose[1]


@rpc("authority", "reliable")
func _rpc_correct(_pos: Vector3) -> void:
	corrections += 1
