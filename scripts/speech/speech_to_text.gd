class_name SpeechToText
extends Node
## Die "Steckdose" für Spracherkennung. Adapter (Mock, whisper-server, ...) erben davon.
## Das Spiel kennt nur diese Schnittstelle, nie ein konkretes Modell.

const MIN_DURATION_SEC := 0.3
const MIN_PEAK := 600  # leiser als ca. 2 % des Maximums = Stille/Rauschen


## Coroutine: mit `await` aufrufen. Wirft nie – Fehler stehen im Ergebnis.
## Adapter rufen zuerst `check_audio()` auf.
func transcribe(_request: SttRequest) -> SttResult:
	push_error("SpeechToText.transcribe() must be implemented by an adapter")
	return SttResult.failure(SttResult.ErrorKind.UNAVAILABLE, "not implemented")


func is_available() -> bool:
	return false


## Optional: Modell vorladen.
func warm_up() -> void:
	pass


## Zu kurze oder stille Aufnahmen gar nicht erst erkennen lassen
## (Whisper erfindet bei Stille Sätze wie "Thank you."). Null = in Ordnung.
static func check_audio(request: SttRequest) -> SttResult:
	if request.duration_sec() < MIN_DURATION_SEC:
		return SttResult.failure(SttResult.ErrorKind.TOO_SHORT, "recording shorter than %.1f s" % MIN_DURATION_SEC)
	var peak := 0
	for sample in request.samples:
		peak = maxi(peak, absi(sample))
	if peak < MIN_PEAK:
		return SttResult.failure(SttResult.ErrorKind.SILENT, "recording is silent (peak %d)" % peak)
	return null
