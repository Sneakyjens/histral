class_name SpeechPieces
extends RefCounted
## Nimmt eine WAV-Antwort in beliebigen Stücken an und gibt sofort Abspielbares zurück.
## Kürzt Stille genau wie WavStream.speech, nur laufend: Zusammengesetzt kommt derselbe Ton heraus.

const LEAD := 9  # so viel Stille bleibt vor dem ersten Laut (in 10 ms)
const LONG := 46  # ab hier wird eine Pause gekürzt, auf KEEP vorn und hinten
const KEEP := 15

var _head := PackedByteArray()  # Bytes, bis der WAV-Kopf vollständig ist
var _format := {}  # {rate, channels, start}
var _rest := PackedByteArray()  # angefangener 10-ms-Block
var _held := PackedByteArray()  # Stille, von der noch offen ist, ob sie bleibt
var _quiet := 0
var _spoken := false
var broken := false  # kein lesbares WAV


## Neue Bytes vom Dienst. Leer = noch nichts Abspielbares.
func feed(bytes: PackedByteArray) -> PackedByteArray:
	if broken:
		return PackedByteArray()
	if _format.is_empty():
		_head.append_array(bytes)
		_format = WavStream.read_head(_head)
		if _format.is_empty():
			broken = _head.size() >= 4096 or (_head.size() >= 4 and _head.slice(0, 4).get_string_from_ascii() != "RIFF")
			return PackedByteArray()
		bytes = _head.slice(_format["start"])
		_head.clear()
	_rest.append_array(bytes)
	var size := _block()
	var whole := _rest.size() - _rest.size() % size
	var out := PackedByteArray()
	for at in range(0, whole, size):
		_take(_rest.slice(at, at + size), out)
	_rest = _rest.slice(whole)
	return _wrap(out)


## Der Dienst ist fertig: was noch zurückgehalten wurde
func finish() -> PackedByteArray:
	if _format.is_empty():
		broken = true
		return PackedByteArray()
	var out := PackedByteArray()
	if _rest.size() >= 2:
		_take(_rest.slice(0, _rest.size() - _rest.size() % 2), out)
	_rest.clear()
	if _quiet > 22:
		out.append_array(_held.slice(0, (KEEP + 1 - (KEEP if _spoken else 0)) * _block()))
	else:
		out.append_array(_held)
	_held.clear()
	return _wrap(out)


func _block() -> int:
	return maxi(1, int(_format["rate"]) / 100) * 2 * int(_format["channels"])


func _take(block: PackedByteArray, out: PackedByteArray) -> void:
	if WavStream.is_silent(block, 0, block.size()):
		_quiet += 1
		if _spoken and _quiet <= KEEP:
			out.append_array(block)
		else:
			_held.append_array(block)
		return
	if not _held.is_empty():
		var keep := _held.size()
		if not _spoken:
			keep = mini(keep, LEAD * _block())
		elif _quiet > LONG:
			keep = KEEP * _block()
		out.append_array(_held.slice(_held.size() - keep))
		_held.clear()
	_quiet = 0
	_spoken = true
	out.append_array(block)


func _wrap(pcm: PackedByteArray) -> PackedByteArray:
	return PackedByteArray() if pcm.is_empty() else WavEncoder.with_head(pcm, _format["rate"], _format["channels"])
