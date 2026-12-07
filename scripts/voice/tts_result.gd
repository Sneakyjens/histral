class_name TtsResult
extends RefCounted
## Ergebnis der Sprachausgabe: WAV-Bytes oder ein Fehler (wirft nie).

enum ErrorKind { NONE, UNAVAILABLE, TIMEOUT, HTTP, BAD_AUDIO, EMPTY_TEXT }

var ok := false
var wav := PackedByteArray()
var error: ErrorKind = ErrorKind.NONE
var error_message := ""
var latency_ms := 0


static func success(p_wav: PackedByteArray, p_latency_ms: int) -> TtsResult:
	var result := TtsResult.new()
	result.ok = true
	result.wav = p_wav
	result.latency_ms = p_latency_ms
	return result


static func failure(p_error: ErrorKind, p_message: String) -> TtsResult:
	var result := TtsResult.new()
	result.error = p_error
	result.error_message = p_message
	return result
