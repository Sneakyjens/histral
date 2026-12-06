class_name ScriptedTextGen
extends TextGen
## Test-Adapter: liefert vorbereitete Ergebnisse der Reihe nach und zählt die Aufrufe.

var queue: Array[TextGenResult] = []
var calls := 0


func generate(_request: TextGenRequest) -> TextGenResult:
	calls += 1
	if queue.is_empty():
		return TextGenResult.failure(TextGenResult.ErrorKind.UNAVAILABLE, "queue empty")
	return queue.pop_front()


static func reply(say: String, actions: Array = []) -> TextGenResult:
	return TextGenResult.success({"say": say, "actions": actions}, "scripted", 0)


static func name_action(player_name: String) -> Dictionary:
	return {"type": "remember_player_name", "value": player_name}
