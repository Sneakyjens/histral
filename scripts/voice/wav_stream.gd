class_name WavStream
extends RefCounted
## Macht aus WAV-Bytes (16 Bit) einen abspielbaren Stream. Eigener Leser, weil
## streamende Server falsche Längen in den Kopf schreiben. Null = unbrauchbar.


static func from_bytes(bytes: PackedByteArray) -> AudioStreamWAV:
	var head := read_head(bytes)
	if head.is_empty():
		return null
	var length := mini(head["size"], bytes.size() - int(head["start"]))
	if length < 2:
		return null
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = head["rate"]
	stream.stereo = head["channels"] == 2
	stream.data = bytes.slice(head["start"], int(head["start"]) + length - length % 2)
	return stream


## Kopf lesen: {rate, channels, start, size}. Leer = kein lesbares WAV oder noch nicht vollständig.
static func read_head(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return {}
	var offset := 12
	var rate := 0
	var channels := 1
	while offset + 8 <= bytes.size():
		var chunk := bytes.slice(offset, offset + 4).get_string_from_ascii()
		var size := bytes.decode_u32(offset + 4)
		if chunk == "fmt " and offset + 24 <= bytes.size():
			channels = bytes.decode_u16(offset + 10)
			rate = bytes.decode_u32(offset + 12)
			if bytes.decode_u16(offset + 22) != 16 or channels < 1 or channels > 2:
				return {}
		elif chunk == "data":
			return {} if rate <= 0 else {"rate": rate, "channels": channels, "start": offset + 8, "size": size}
		offset += 8 + size + size % 2
	return {}


## Leiser als jeder Konsonant?
static func is_silent(pcm: PackedByteArray, from: int, to: int) -> bool:
	for i in range(from, to, 2):
		if absi(pcm.decode_s16(i)) > 108:
			return false
	return true


## Nur Sprachwiedergabe. Längere stille Abschnitte kürzen, leise Konsonanten,
## Atempausen und den ursprünglichen Stimmklang erhalten.
static func speech(bytes: PackedByteArray) -> AudioStreamWAV:
	var stream := from_bytes(bytes)
	if stream == null or stream.mix_rate < 8000:
		return stream
	var pcm := stream.data
	var block := maxi(1,stream.mix_rate/100)* (4 if stream.stereo else 2)
	var out := PackedByteArray()
	var start := 0
	var quiet := 0
	for pos in range(0,pcm.size(),block):
		if is_silent(pcm, pos, mini(pos + block, pcm.size())):
			quiet += 1
			continue
		if quiet*block == pos and quiet > 9:
			start = pos-9*block
		elif quiet > 46:
			out.append_array(pcm.slice(start,pos-(quiet-15)*block))
			start = pos-15*block
		quiet = 0
	var end := pcm.size()
	if quiet > 22:
		end = maxi(start, end-(quiet-16)*block)
	out.append_array(pcm.slice(start,end))
	if not out.is_empty():
		stream.data = out
	return stream
