extends RefCounted
## Ein Platz pro Dienst. Die wartenden Aufrufer halten ihre eigenen Daten.
enum Lane { REPLY, BARK, BACKGROUND }
const MAX_WAITING := 48
const PER_PLAYER := 2
const WAIT_MS := [8000, 1800, 5000]

class Ticket:
	signal ready
	var owner: String
	var lane: int
	var valid: Callable
	var queued := Time.get_ticks_msec()
	var started := -1
	var reason := ""

	func current() -> bool:
		return valid.is_null() or (valid.is_valid() and valid.call())

var _pending: Array[Ticket] = []
var _active: Ticket
var _last := ["", "", ""]
var _closed := false

func acquire(owner: String, lane: int, valid: Callable) -> Ticket:
	expire()
	var job := Ticket.new()
	job.owner = owner
	job.lane = lane
	job.valid = valid
	if _closed or not job.current():
		job.reason = "stale"
	elif _active == null:
		_start(job)
	elif _pending.size() >= MAX_WAITING or (lane != Lane.REPLY and _pending.size() >= MAX_WAITING - 32):
		job.reason = "busy"
	elif not owner.is_empty() and _count(owner, lane) >= PER_PLAYER:
		job.reason = "busy"
	else:
		_pending.append(job)
		await job.ready
	return job

## Für eine Antwort zählen nur andere Antworten, nicht die eigenen Gerüchteprüfungen im Hintergrund
func _count(owner: String, lane: int) -> int:
	var counts := func(job: Ticket) -> bool: return job.owner == owner and (lane != Lane.REPLY or job.lane == Lane.REPLY)
	var count := int(_active != null and counts.call(_active))
	for job in _pending:
		if counts.call(job):
			count += 1
	return count

func _start(job: Ticket) -> void:
	_active = job
	_last[job.lane] = job.owner
	job.started = Time.get_ticks_msec()

## Wartende auch während eines langen Modellstarts freigeben.
func expire() -> void:
	if _pending.is_empty():
		return
	var now := Time.get_ticks_msec()
	for job in _pending.duplicate():
		if not _pending.has(job):
			continue
		if _closed or not job.current():
			job.reason = "stale"
		elif now - job.queued >= WAIT_MS[job.lane]:
			job.reason = "timeout"
		else:
			continue
		_pending.erase(job)
		job.ready.emit()

func release(job: Ticket) -> void:
	assert(_active == job)
	expire()
	_active = null
	var next: Ticket
	for candidate in _pending:
		if next == null or candidate.lane < next.lane:
			next = candidate
		elif candidate.lane == next.lane and next.owner == _last[next.lane] and candidate.owner != next.owner:
			next = candidate
	if next != null:
		_pending.erase(next)
		_start(next)
		next.ready.emit()

func close() -> void:
	_closed = true
	expire()
