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
