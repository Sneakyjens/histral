extends Node
## Live (braucht Ollama): Verhör, Versprechen, Geschenk, Feilschen, Lagen im Gespräch. Gibt Antworten zur Sichtprüfung aus.
## godot --headless --path . --quit-after 9000 res://tests/social_live_test.tscn

var _session: NpcSession


func _say(line: String) -> void:
	var reply: Dictionary = await _session.reply_to(line)
	print("YOU:  ", line, "\nNPC:  ", reply["say"], "   [coins=", TradeRules.coins(World.state, World.content, "p1"), " promises=", World.state.promises.size(), "]")


func _ready() -> void:
	await get_tree().process_frame
	AI.set_adapter("ollama")
	World.reset()
	World.extractor_mode = "rules"
	print("--- Verhör ---")
	World.apply("p1", {"cmd": "learn_name", "npc": "mira", "name": "Tom"})
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": {"subject": "bram", "predicate": "cheats_customers", "negated": false}})
	for i in 3:
		RumorSpread.tick(World.state, World.content)
	_session = NpcSession.new(NpcProfile.load_file("res://data/npcs/elda.json"), "p2")
	_session.begin()
	await _say("Hello.")
	await _say("I heard some talk about Bram. Who told you that?")
	print("--- Versprechen ---")
	_session = NpcSession.new(NpcProfile.load_file("res://data/npcs/bram.json"), "p1")
	_session.begin()
	await _say("Hello Bram.")
	await _say("I promise to bring you two loaves of bread tomorrow.")
	await _say("Do you remember what I promised?")
	print("--- Geschenk und Feilschen ---")
	World.state.inventory["p1"] = {"coins": 20, "items": {"fish": 2}}
	_session = NpcSession.new(NpcProfile.load_file("res://data/npcs/mira.json"), "p1")
	_session.begin()
	await _say("Hello Mira.")
	await _say("I want to give you two fish as a gift.")
	World.state.set_relation("mira", "p1", "regard", 40)
	await _say("Can I buy some wool cheaper?")
	print("--- Lage im Gespräch ---")
	World.state.stocks["elda"] = {"bread": 0, "grain": 0, "herbs": 4, "wool": 0, "leather_vest": 1}
	RumorSpread.tick(World.state, World.content)
	_session = NpcSession.new(NpcProfile.load_file("res://data/npcs/elda.json"), "p1")
	_session.begin()
	await _say("Hello Elda. Do you have any bread?")
	await _say("What can I do to help?")
	get_tree().quit()
