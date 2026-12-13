class_name TextToSpeech
extends Node
## Die "Steckdose" für Sprachausgabe. Adapter (Mock, Pocket TTS, ...) erben davon.


## Coroutine: mit `await` aufrufen. Wirft nie – Fehler stehen im Ergebnis.
func synthesize(_request: TtsRequest) -> TtsResult:
	push_error("TextToSpeech.synthesize() must be implemented by an adapter")
	return TtsResult.failure(TtsResult.ErrorKind.UNAVAILABLE, "not implemented")


func is_available() -> bool:
	return false


## Optional: Server starten / Modell vorladen.
func warm_up() -> void:
	pass


## Teilt eine Antwort in Sätze: Satz 1 kann schon laufen, während Satz 2 entsteht.
static func split_sentences(text: String) -> Array[String]:
	var sentences: Array[String] = []
	var pattern := RegEx.create_from_string("[^.!?…]+[.!?…]*[\"'”’]*")
	for found in pattern.search_all(text):
		var sentence := found.get_string().strip_edges()
		if not sentence.is_empty():
			sentences.append(sentence)
	return sentences


## Kurze Reaktionen zusammen sprechen, damit die Stimme nach „Oh.“ nicht neu ansetzt.
static func speech_units(text: String) -> Array[String]:
	var clean := text.replace("’","'").replace("…","...").replace("—",", ").replace("–",", ")
	var parts := split_sentences(clean)
	var units: Array[String] = []
	for line in parts:
		if not units.is_empty() and units.back().length()+line.length() <= 94 and (units.back().length() < 36 or line.length() < 22):
			units[-1] += " "+line
		else:
			units.append(line)
	return units
