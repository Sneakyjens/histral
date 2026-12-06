class_name MockStt
extends SpeechToText
## Test-Adapter: "erkennt" immer denselben Text, ohne Modell und ohne Mikrofon.

var fixed_text := "Hi, I'm Tom."
var delay_sec := 0.0
var simulate_failure := false


func transcribe(request: SttRequest) -> SttResult:
	var problem := SpeechToText.check_audio(request)
	if problem != null:
		return problem
	if delay_sec > 0.0:
		await get_tree().create_timer(delay_sec).timeout
	if simulate_failure:
		return SttResult.failure(SttResult.ErrorKind.UNAVAILABLE, "simulated failure", "mock-stt")
	return SttResult.success(fixed_text, "mock-stt", int(delay_sec * 1000.0))


func is_available() -> bool:
	return true
