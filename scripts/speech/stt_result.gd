class_name SttResult
extends RefCounted
## Ergebnis der Spracherkennung. Probleme werfen keinen Fehler, sie stehen hier drin.

enum ErrorKind { NONE, UNAVAILABLE, TIMEOUT, HTTP, PARSE, TOO_SHORT, SILENT }

var ok := false
var text := ""
var error: ErrorKind = ErrorKind.NONE
var error_message := ""
var latency_ms := 0
var model_id := ""  # nur fürs Log


static func success(p_text: String, p_model_id: String, p_latency_ms: int) -> SttResult:
	var result := SttResult.new()
	result.ok = true
	result.text = p_text
	result.model_id = p_model_id
	result.latency_ms = p_latency_ms
	return result


static func failure(p_error: ErrorKind, p_message: String, p_model_id := "") -> SttResult:
	var result := SttResult.new()
	result.error = p_error
	result.error_message = p_message
	result.model_id = p_model_id
	return result
