class_name MoveGuard
extends RefCounted
## Prüft auf dem Server, ob eine gemeldete Position erreichbar war. Der Client bewegt sich selbst,
## darf aber nicht schneller sein als Rennen und Rollen zusammen. Wände prüft das nicht.

const TOP_SPEED := 7.0  # Rennen 5,4 plus Ausweichrolle, gemittelt
const SLACK := 5.0  # Meter Vorrat für ruckelnde Verbindungen
const LOWEST := -1.5  # unter dem Gelände
const EDGE := 97.8  # unsichtbare Wand am Rand des Tals
const HIGHEST := 4.5  # über dem Gelände: Sprung, Stufen, Dielen

var last_reason := ""  # warum zuletzt abgelehnt, fürs Serverprotokoll
var _at := {}  # peer -> {"pos", "msec", "room"}


## Erlaubter Ortswechsel durch den Server (Beitritt, Aufwachen im Dorf).
func place(peer: int, pos: Vector3, msec: int) -> void:
	_at[peer] = {"pos": pos, "msec": msec, "room": SLACK}


func forget(peer: int) -> void:
	_at.erase(peer)


func position_of(peer: int) -> Vector3:
	return _at.get(peer, {}).get("pos", Vector3.ZERO)


func accept(peer: int, pos: Vector3, msec: int) -> bool:
	if not _at.has(peer):
		return false
	var last: Dictionary = _at[peer]
	var room := minf(SLACK, float(last["room"]) + (msec - int(last["msec"])) * 0.001 * TOP_SPEED)
	last["msec"] = msec
	last["room"] = room
	var step := Vector2(pos.x - last["pos"].x, pos.z - last["pos"].z).length()
	var above := pos.y - Terrain3D.height(pos.x, pos.z)
	if absf(pos.x) > EDGE or absf(pos.z) > EDGE or step > room or above < LOWEST or above > HIGHEST:
		last_reason = "step %.1f m of %.1f m, %.1f m above ground, at %.0f %.0f" % [step, room, above, pos.x, pos.z]
		return false
	last["room"] = room - step
	last["pos"] = pos
	return true
