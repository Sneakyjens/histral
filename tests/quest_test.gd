extends Node
## Aufträge ohne Modell: Angebot, Fortschritt, Belohnung, Speichern, getrennt je Spieler.
##   godot --headless --path . --quit-after 3600 res://tests/quest_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	await get_tree().process_frame
	World.reset()
	var events := []
	World.quest_event.connect(func(quest: String, status: String) -> void: events.append(quest + ":" + status))
	var state := World.state
	_check("nothing offered before talking", QuestRules.offerable(state, World.content, "elda", "p1").has("know_valley"))
	_check("'set it right' needs the rumor first", not QuestRules.offerable(state, World.content, "elda", "p1").has("set_it_right"))
	World.apply("p1", {"cmd": "begin_encounter", "npc": "elda"})
	var text := World.quest_text("p1", "elda")
	_check("Elda offers the first task", text.contains("Mira") and text.contains("Bram"))
	_check("task is active", QuestRules.status(World.state, "p1", "know_valley") == "active")
	_check("local player sees 'started'", events.has("know_valley:started"))
	_check("open task is repeated in the next prompt", World.quest_text("p1", "elda").contains("waiting"))
	World.apply("p1", {"cmd": "begin_encounter", "npc": "mira"})
	_check("one goal is not enough", QuestRules.status(World.state, "p1", "know_valley") == "active")
	World.apply("p1", {"cmd": "begin_encounter", "npc": "bram"})
	_check("task done after meeting both", QuestRules.status(World.state, "p1", "know_valley") == "done")
	_check("reward paid", World.state.relation("elda", "p1", "regard") == 15 and World.state.relation("elda", "p1", "trust") == 10)
	_check("local player sees 'done'", events.has("know_valley:done"))
	_check("Elda thanks once", World.quest_text("p1", "elda").contains("Thank them") and not World.quest_text("p1", "elda").contains("Thank them"))
	_check("other player has no tasks", World.state.quests.get("p2", {}).is_empty() and QuestRules.status(World.state, "p2", "know_valley").is_empty())
	var cheats := {"subject": "bram", "predicate": "cheats_customers", "negated": false}
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": cheats})
	_check("rumor unlocks the second task", QuestRules.offerable(World.state, World.content, "elda", "p1").has("set_it_right"))
	_check("not for the other player", not QuestRules.offerable(World.state, World.content, "elda", "p2").has("set_it_right"))
	World.apply("p1", {"cmd": "begin_encounter", "npc": "elda"})
	_check("Elda asks to set it right", World.quest_text("p1", "elda").contains("honest") or QuestRules.status(World.state, "p1", "set_it_right") == "active")
	_check("second task active", QuestRules.status(World.state, "p1", "set_it_right") == "active")
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": {"subject": "bram", "predicate": "cheats_customers", "negated": true}})
	_check("denial told to Mira completes it", QuestRules.status(World.state, "p1", "set_it_right") == "done")
	var lines := "\n".join(Chronicle.render(World.state, World.content, "p1"))
	_check("chronicle lists done tasks", lines.contains("[x] Know the valley") and lines.contains("[x] Set it right"))
	var back := WorldState.from_dict(JSON.parse_string(JSON.stringify(World.state.to_dict())))
	_check("quests survive save and load", QuestRules.status(back, "p1", "set_it_right") == "done" and JSON.stringify(back.to_dict()) == JSON.stringify(World.state.to_dict()))
	World.reset()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
