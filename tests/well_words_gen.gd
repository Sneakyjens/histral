extends TextGen
## Test-Adapter nur für den Brunnen: antwortet sofort, auf Abruf oder mit Ausfall.
signal released
var words := {}
var hold := false
var fail := false
var requests: Array[TextGenRequest] = []
## Eldas Entschluss danach. Leer heißt Ausfall.
var choice := ""
var hold_choice := false
var choices: Array[TextGenRequest] = []


func generate(request: TextGenRequest) -> TextGenResult:
	if "ask_for_grain" in request.schema.get("properties",{}).get("action",{}).get("enum",[]):
		choices.append(request)
		var picked := choice
		if hold_choice:
			await released
		if picked.is_empty():
			return TextGenResult.failure(TextGenResult.ErrorKind.TIMEOUT,"scripted timeout")
		return TextGenResult.success({"action":picked},"scripted",0)
	# Andere Bewohnerfragen laufen über dieselbe Rolle und bekommen hier keine Antwort.
	if not request.schema.get("properties",{}).has_all(["elda","mira"]):
		return TextGenResult.failure(TextGenResult.ErrorKind.UNAVAILABLE,"not scripted")
	requests.append(request)
	var answer := words.duplicate()
	if hold:
		await released
	if fail:
		return TextGenResult.failure(TextGenResult.ErrorKind.TIMEOUT,"scripted timeout")
	return TextGenResult.success(answer,"scripted",0)


static func plug_in() -> Node:
	var gen = load("res://tests/well_words_gen.gd").new()
	AI.remove_child(AI.text)
	AI.text.queue_free()
	AI.text = gen
	AI.add_child(gen)
	return gen
