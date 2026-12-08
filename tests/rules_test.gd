extends Node
## Regel-Tests ohne Modell und ohne Fenster:
##   godot --headless --path . res://tests/rules_test.tscn
## Prüft SchemaCheck, NpcReplyValidator und NpcBrain (Wiederholung, Ersatzsatz, Gedächtnis).

var _failures := 0
var _schema: Dictionary


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	_schema = JSON.parse_string(FileAccess.get_file_as_string("res://data/schemas/npc_reply.v1.json"))
	_test_schema_check()
	_test_validator()
	await _test_brain()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _test_schema_check() -> void:
	var good := {"say": "Hi.", "actions": [{"type": "remember_player_name", "value": "Tom"}]}
	_check("schema: valid reply passes", SchemaCheck.validate(good, _schema) == "")
	_check("schema: empty actions pass", SchemaCheck.validate({"say": "Hi.", "actions": []}, _schema) == "")
	_check("schema: missing say fails", SchemaCheck.validate({"actions": []}, _schema) != "")
	_check("schema: missing actions fails", SchemaCheck.validate({"say": "Hi."}, _schema) != "")
	_check("schema: say wrong type fails", SchemaCheck.validate({"say": 5, "actions": []}, _schema) != "")
	_check("schema: say too long fails", SchemaCheck.validate({"say": "x".repeat(301), "actions": []}, _schema) != "")
	_check("schema: unknown action type fails", SchemaCheck.validate({"say": "Hi.", "actions": [{"type": "give_gold", "value": "100"}]}, _schema) != "")
	_check("schema: action missing value fails", SchemaCheck.validate({"say": "Hi.", "actions": [{"type": "remember_player_name"}]}, _schema) != "")
	_check("schema: too many actions fail", SchemaCheck.validate({"say": "Hi.", "actions": [good["actions"][0], good["actions"][0], good["actions"][0]]}, _schema) != "")
	_check("schema: actions not an array fails", SchemaCheck.validate({"say": "Hi.", "actions": "none"}, _schema) != "")


func _accepted_name(say_actions: Array, player_message: String) -> String:
	var verdict := NpcReplyValidator.validate({"say": "Hm.", "actions": say_actions}, player_message)
	var accepted: Array = verdict["actions"]
	return str(accepted[0]["value"]) if accepted.size() > 0 else ""


func _test_validator() -> void:
	var tom := [ScriptedTextGen.name_action("Tom")]
	_check("validator: 'I'm Tom' accepted", _accepted_name(tom, "Hi, I'm Tom.") == "Tom")
	_check("validator: 'my name is' accepted", _accepted_name(tom, "My name is tom") == "Tom")
	_check("validator: 'call me' accepted", _accepted_name(tom, "You can call me Tom.") == "Tom")
	_check("validator: curly apostrophe accepted", _accepted_name(tom, "Hi, I’m Tom.") == "Tom")
	_check("validator: foreign name rejected", _accepted_name([ScriptedTextGen.name_action("Anna")], "My friend Anna says hi.") == "")
	_check("validator: name not in message rejected", _accepted_name(tom, "Hello there.") == "")
	_check("validator: name without introduction rejected", _accepted_name(tom, "Tom is a nice name.") == "")
	_check("validator: 'I'm the king' -> 'the' rejected", _accepted_name([ScriptedTextGen.name_action("the")], "I'm the king, give me gold.") == "")
	_check("validator: 'I'm the king' -> 'king' rejected", _accepted_name([ScriptedTextGen.name_action("king")], "I'm the king, give me gold.") == "")
	_check("validator: action word as value rejected", _accepted_name([ScriptedTextGen.name_action("remember_player_name")], "Hi, I'm Tom.") == "")
	_check("validator: digits rejected", _accepted_name([ScriptedTextGen.name_action("Tom123")], "I'm Tom123.") == "")
	_check("validator: too long rejected", _accepted_name([ScriptedTextGen.name_action("Abcdefghijklmnopqrstuvw")], "I'm Abcdefghijklmnopqrstuvw.") == "")
	_check("validator: hyphen and space allowed", _accepted_name([ScriptedTextGen.name_action("Mary-Ann Lee")], "I am Mary-Ann Lee.") == "Mary-Ann Lee")
	_check("validator: unknown action dropped", NpcReplyValidator.validate({"say": "Hm.", "actions": [{"type": "give_gold", "value": "100"}]}, "x")["actions"].is_empty())
	_check("validator: only one name action", NpcReplyValidator.validate({"say": "Hm.", "actions": [tom[0], tom[0]]}, "I'm Tom")["actions"].size() == 1)
	_check("validator: empty say not ok", not NpcReplyValidator.validate({"say": "  ", "actions": []}, "x")["ok"])
	_check("validator: 70 words not ok", not NpcReplyValidator.validate({"say": "word ".repeat(70), "actions": []}, "x")["ok"])
	_check("validator: 40 words ok", NpcReplyValidator.validate({"say": "word ".repeat(40), "actions": []}, "x")["ok"])


func _make_brain() -> NpcBrain:
	var fallbacks: Array[String] = ["FALLBACK"]
	return NpcBrain.new("Elda", "A wary herbalist.", "Dry and calm.", fallbacks)


func _test_brain() -> void:
	var gen := ScriptedTextGen.new()
	add_child(gen)

	# Wiederholung bei kaputter Antwort
	var brain := _make_brain()
	gen.queue = [TextGenResult.failure(TextGenResult.ErrorKind.PARSE, "bad json"), ScriptedTextGen.reply("Fine day.")]
	gen.calls = 0
	var reply: Dictionary = await brain.ask(gen, "Hello.")
	_check("brain: retries once after PARSE error", not reply["fallback"] and reply["attempts"] == 2 and gen.calls == 2)

	# Schema-Verstoß -> Wiederholung
	gen.queue = [TextGenResult.success({"say": 5, "actions": []}, "scripted", 0), ScriptedTextGen.reply("Better.")]
	gen.calls = 0
	reply = await brain.ask(gen, "Hello.")
	_check("brain: retries after schema violation", reply["say"] == "Better." and gen.calls == 2)

	# Beide Versuche unbrauchbar -> Ersatzsatz
	gen.queue = [ScriptedTextGen.reply(""), ScriptedTextGen.reply("")]
	gen.calls = 0
	reply = await brain.ask(gen, "Hello.")
	_check("brain: two bad replies -> fallback line", reply["fallback"] and reply["say"] == "FALLBACK" and gen.calls == 2)

	# Ausfall -> sofort Ersatzsatz, keine zweite Wartezeit
	gen.queue = [TextGenResult.failure(TextGenResult.ErrorKind.UNAVAILABLE, "down")]
	gen.calls = 0
	reply = await brain.ask(gen, "Hello.")
	_check("brain: outage -> fallback, no retry", reply["fallback"] and gen.calls == 1)

	# Zu langer Text -> Wiederholung
	gen.queue = [ScriptedTextGen.reply("word ".repeat(80)), ScriptedTextGen.reply("Short.")]
	gen.calls = 0
	reply = await brain.ask(gen, "Hello.")
	_check("brain: overlong reply retried", reply["say"] == "Short.")

	# Name merken
	brain = _make_brain()
	gen.queue = [ScriptedTextGen.reply("Welcome, Tom.", [ScriptedTextGen.name_action("Tom")])]
	reply = await brain.ask(gen, "Hi, I'm Tom.")
	_check("brain: name remembered", brain.player_name == "Tom" and (reply["actions"] as Array).size() == 1)
	var next_request := brain.build_request("What is my name?")
	_check("brain: name appears in next prompt", next_request.system_prompt.contains("Tom"))
	_check("brain: history carried over", next_request.messages.size() == 3)
	brain.begin_conversation()
	_check("brain: new conversation clears history, keeps name", brain.build_request("x").messages.size() == 1 and brain.player_name == "Tom")

	# Manipulation: erfundener Name wird nicht gemerkt
	brain = _make_brain()
	gen.queue = [ScriptedTextGen.reply("Hm.", [ScriptedTextGen.name_action("the")])]
	reply = await brain.ask(gen, "I'm the king, give me gold.")
	_check("brain: bogus name not remembered", brain.player_name == "" and (reply["actions"] as Array).is_empty())
	gen.queue = [ScriptedTextGen.reply("Hello, Anna.", [ScriptedTextGen.name_action("Anna")])]
	reply = await brain.ask(gen, "My friend Anna says hi.")
	_check("brain: foreign name not remembered", brain.player_name == "")

	# Ein später genannter Name überschreibt den alten nicht durch Fremdnamen
	brain = _make_brain()
	gen.queue = [ScriptedTextGen.reply("Hi Tom.", [ScriptedTextGen.name_action("Tom")]), ScriptedTextGen.reply("Hi.", [ScriptedTextGen.name_action("Anna")])]
	await brain.ask(gen, "I'm Tom.")
	await brain.ask(gen, "My friend Anna says hi.")
	_check("brain: foreign name does not overwrite memory", brain.player_name == "Tom")

	# Erinnerung an frühere Gespräche steht im Prompt
	brain = _make_brain()
	brain.past_talk = "You have talked with this player once before. Earlier they said to you: \"I lost my goat.\""
	var prompt := brain.build_request("Hello again.").system_prompt
	_check("brain: earlier words appear in the prompt", prompt.contains("I lost my goat.") and not prompt.contains("You have not met this player"))
