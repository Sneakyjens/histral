class_name SttRequest
extends RefCounted
## Eine Aufnahme zum Erkennen: 16 kHz, Mono, 16-Bit-Samples.

const SAMPLE_RATE := 16000

var samples := PackedInt32Array()  # Werte -32768..32767
var language := "en"
var hint_words: Array[String] = []  # Namen u.ä., helfen bei Eigennamen


func duration_sec() -> float:
	return float(samples.size()) / SAMPLE_RATE
