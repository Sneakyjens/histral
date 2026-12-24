class_name TextGenResult
extends RefCounted
## Ergebnis einer Anfrage. Probleme werfen keinen Fehler, sie stehen hier drin.

enum ErrorKind { NONE, UNAVAILABLE, TIMEOUT, HTTP, PARSE, SCHEMA, BUSY, STALE }

var ok := false
var data: Dictionary = {}
var raw_text := ""
var error: ErrorKind = ErrorKind.NONE
var error_message := ""
var tokens := 0
var latency_ms := 0
var model_id := ""  # nur fürs Log, die Spiellogik liest das nie


static func success(p_data: Dictionary, p_model_id: String, p_latency_ms: int, p_raw := "") -> TextGenResult:
	var result := TextGenResult.new()
	result.ok = true
	result.data = p_data
	result.model_id = p_model_id
	result.latency_ms = p_latency_ms
	result.raw_text = p_raw
	return result


static func failure(p_error: ErrorKind, p_message: String, p_model_id := "", p_latency_ms := 0) -> TextGenResult:
	var result := TextGenResult.new()
	result.error = p_error
	result.error_message = p_message
	result.model_id = p_model_id
	result.latency_ms = p_latency_ms
	return result
