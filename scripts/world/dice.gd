class_name Dice
extends RefCounted
## Zustandsloser Würfel: gleiche (seed, tick, stream, id) ergeben immer dieselbe Zahl, egal in welcher Reihenfolge gewürfelt wird.
## Eigene Ganzzahl-Mischung statt Godots hash(), damit Testwerte Godot-Updates überleben.

const MASK := 0xFFFFFFFF


static func _mix(value: int) -> int:
	var h := value & MASK
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & MASK
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & MASK
	return h ^ (h >> 16)


## Zahl 0 .. 2^32-1
static func roll(seed: int, tick: int, stream: int, id: int) -> int:
	var h := _mix(seed)
	h = _mix(h ^ (tick & MASK))
	h = _mix(h ^ (stream & MASK))
	return _mix(h ^ (id & MASK))


## Zahl 0 .. n-1
static func below(n: int, seed: int, tick: int, stream: int, id: int) -> int:
	return roll(seed, tick, stream, id) % maxi(n, 1)


## true mit "percent" Prozent Wahrscheinlichkeit
static func chance(percent: int, seed: int, tick: int, stream: int, id: int) -> bool:
	return below(100, seed, tick, stream, id) < percent
