class_name TextGen
extends Node
## Die "Steckdose" für Sprachmodelle. Adapter (Mock, Ollama, ...) erben davon.
## Das Spiel kennt nur diese Schnittstelle, nie ein konkretes Modell.


## Coroutine: mit `await` aufrufen. Wirft nie – Fehler stehen im Ergebnis.
func generate(_request: TextGenRequest) -> TextGenResult:
	push_error("TextGen.generate() must be implemented by an adapter")
	return TextGenResult.failure(TextGenResult.ErrorKind.UNAVAILABLE, "not implemented")


## Mit `await` aufrufen (manche Adapter müssen dafür den Server fragen).
func is_available() -> bool:
	return false


## Optional: Modell vorladen (Kaltstart abfangen).
func warm_up() -> void:
	pass
