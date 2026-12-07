class_name FakeRecorder
extends Node
## Test-Attrappe für VoiceRecorder: liefert einen Ton (oder Stille) statt Mikrofon.

var amplitude := 8000
var recording := false


func start() -> void:
	recording = true


func stop() -> PackedInt32Array:
	recording = false
	var samples := PackedInt32Array()
	samples.resize(SttRequest.SAMPLE_RATE)
	for i in samples.size():
		samples[i] = int(sin(i * 0.1) * amplitude)
	return samples
