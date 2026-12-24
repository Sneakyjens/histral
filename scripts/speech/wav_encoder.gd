class_name WavEncoder
extends RefCounted
## Verpackt 16-Bit-Mono-Samples als WAV-Bytes (für whisper-server und zum Anhören).


static func encode(samples: PackedInt32Array, sample_rate: int = SttRequest.SAMPLE_RATE) -> PackedByteArray:
	var body := PackedByteArray()
	body.resize(samples.size() * 2)
	for i in samples.size():
		body.encode_s16(i * 2, clampi(samples[i], -32768, 32767))
	return with_head(body, sample_rate)


## Kopf vor fertige 16-Bit-Daten setzen
static func with_head(body: PackedByteArray, sample_rate: int, channels := 1) -> PackedByteArray:
	var data_size := body.size()
	var out := PackedByteArray()
	out.append_array("RIFF".to_ascii_buffer())
	out.append_array(_u32(36 + data_size))
	out.append_array("WAVE".to_ascii_buffer())
	out.append_array("fmt ".to_ascii_buffer())
	out.append_array(_u32(16))  # Größe des fmt-Blocks
	out.append_array(_u16(1))  # PCM
	out.append_array(_u16(channels))
	out.append_array(_u32(sample_rate))
	out.append_array(_u32(sample_rate * 2 * channels))  # Bytes pro Sekunde
	out.append_array(_u16(2 * channels))  # Bytes pro Frame
	out.append_array(_u16(16))  # Bits pro Sample
	out.append_array("data".to_ascii_buffer())
	out.append_array(_u32(data_size))
	out.append_array(body)
	return out


static func _u32(value: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(4)
	bytes.encode_u32(0, value)
	return bytes


static func _u16(value: int) -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(2)
	bytes.encode_u16(0, value)
	return bytes
