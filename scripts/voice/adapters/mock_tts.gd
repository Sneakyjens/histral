class_name MockTts
extends TextToSpeech
## Test-Adapter: liefert eine kurze stille WAV, merkt sich die Anfragen.

var delay_sec := 0.0
var simulate_failure := false
var spoken: Array[String] = []  # "stimme: text", für Tests


func synthesize(request: TtsRequest) -> TtsResult:
	if request.text.strip_edges().is_empty():
		return TtsResult.failure(TtsResult.ErrorKind.EMPTY_TEXT, "nothing to say")
	if delay_sec > 0.0:
		await get_tree().create_timer(delay_sec).timeout
	if simulate_failure:
		return TtsResult.failure(TtsResult.ErrorKind.UNAVAILABLE, "simulated failure")
	spoken.append("%s: %s" % [request.voice, request.text])
	var silence := PackedInt32Array()
	silence.resize(1600)  # 0,1 s
	var wav := WavEncoder.encode(silence)
	if request.on_piece.is_valid():
		request.on_piece.call(wav)
	return TtsResult.success(wav, int(delay_sec * 1000.0))


func is_available() -> bool:
	return true
