class_name WavStream
extends RefCounted
## Macht aus WAV-Bytes (16 Bit) einen abspielbaren Stream. Eigener Leser, weil
## streamende Server falsche Längen in den Kopf schreiben. Null = unbrauchbar.


static func from_bytes(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.size() < 44 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF":
		return null
	var offset := 12
	var rate := 0
	var channels := 1
	while offset + 8 <= bytes.size():
		var chunk := bytes.slice(offset, offset + 4).get_string_from_ascii()
		var size := bytes.decode_u32(offset + 4)
		if chunk == "fmt " and offset + 24 <= bytes.size():
			channels = bytes.decode_u16(offset + 10)
			rate = bytes.decode_u32(offset + 12)
			if bytes.decode_u16(offset + 22) != 16:
				return null
		elif chunk == "data":
			var start := offset + 8
			var length := mini(size, bytes.size() - start)
			if rate <= 0 or length < 2:
				return null
			var stream := AudioStreamWAV.new()
			stream.format = AudioStreamWAV.FORMAT_16_BITS
			stream.mix_rate = rate
			stream.stereo = channels == 2
			stream.data = bytes.slice(start, start + length - length % 2)
			return stream
		offset += 8 + size + size % 2
	return null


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
		var silent := true
		for i in range(pos,mini(pos+block,pcm.size()),2):
			if absi(pcm.decode_s16(i)) > 108:
				silent = false
				break
		if silent:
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
