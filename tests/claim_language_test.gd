extends Node
## Sprachregeln der Behauptungs-Erkennung (ohne Modell, ohne Fenster):
##   godot --headless --path . res://tests/claim_language_test.tscn
## Prüft Verneinung je Person, Sprecher/Gegenstand, Entlastung und Zweifelsfälle.

var _failures := 0
var _content: WorldContent


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


## Alle vom Validator angenommenen Behauptungen als "subject:predicate:+/-" (sortiert)
func _claims(message: String, listener := "mira") -> Array:
	var accepted: Array = []
	for candidate: Dictionary in ClaimValidator.candidates(_content, message, listener):
		var claim := ClaimValidator.validate(_content, message, candidate, listener)
		if not claim.is_empty():
			accepted.append("%s:%s:%s" % [claim["subject"], claim["predicate"], "-" if claim["negated"] else "+"])
	accepted.sort()
	return accepted


func _ready() -> void:
	_content = WorldContent.load_default()
	# Verneinung gehört zur richtigen Person
	_check("negation: Bram not ill, Elda ill", _claims("Bram is not ill but Elda is ill.") == ["bram:is_ill:-", "elda:is_ill:+"])
	_check("negation: Bram not a thief, Mira steals", _claims("Bram is not a thief but Mira steals.", "elda") == ["bram:steals:-", "mira:steals:+"])
	_check("negation: never cheats, but Elda cheats", _claims("Bram never cheats, but Elda cheats customers.") == ["bram:cheats_customers:-", "elda:cheats_customers:+"])
	_check("negation: do not believe her is no negation", _claims("Mira is a liar, do not believe her.", "elda") == ["mira:lies:+"])
	_check("negation: relative clause describes customers", _claims("Bram overcharges everyone who is not from here.") == ["bram:cheats_customers:+"])
	_check("negation: deny overcharging", _claims("Bram never overcharges people who are not local.") == ["bram:cheats_customers:-"])
	_check("negation: plain claim stays positive", _claims("Bram cheats his customers.") == ["bram:cheats_customers:+"])
	# Sprecher ist nicht der Gegenstand
	_check("speaker: Mira says Bram steals -> only Bram", _claims("Mira says Bram steals.", "elda") == ["bram:steals:+"])
	_check("speaker: Elda told me that Bram cheats -> only Bram", _claims("Elda told me that Bram cheats.", "mira") == ["bram:cheats_customers:+"])
	_check("speaker: Bram says Mira lied -> only Mira", _claims("Bram says Mira lied.", "elda") == ["mira:lies:+"])
	_check("speaker: a real claim about the speaker still works", _claims("Mira steals and Mira says so herself.", "elda") == ["mira:steals:+"])
	# Entlastung ohne Stichwort
	_check("fair: Bram weighs his goods fairly", _claims("Bram weighs his goods fairly.") == ["bram:cheats_customers:-"])
	_check("fair: Elda charges fair prices", _claims("Elda charges fair prices.") == ["elda:cheats_customers:-"])
	_check("fair: Bram is honest still works", _claims("Bram is honest.") == ["bram:cheats_customers:-"])
	_check("fair: separate verdicts", _claims("Bram is honest but Elda cheats.") == ["bram:cheats_customers:-", "elda:cheats_customers:+"])
	_check("fair: scales", _claims("Bram's scales are fair.") == ["bram:cheats_customers:-"])
	_check("fair: unrelated sentence stays empty", _claims("Bram sells bread.") == [])
	# Zweifel ist kein sicherer Vorwurf
	_check("hedge: might be a thief", _claims("I heard Bram might be a thief") == [])
	_check("hedge: maybe cheats", _claims("Maybe Bram cheats his customers.") == [])
	_check("hedge: perhaps Elda is ill", _claims("Perhaps Elda is ill.") == [])
	_check("hedge: a firm claim next to a hedge still counts", _claims("Bram might be late. Bram steals.") == ["bram:steals:+"])
	# Fragen und Direktvorwürfe bleiben wie bisher
	_check("question: Is Bram a thief? is no claim", _claims("Is Bram a thief?") == [])
	_check("direct: You cheat! to Bram", _claims("You cheat!", "bram") == ["bram:cheats_customers:+"])
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
