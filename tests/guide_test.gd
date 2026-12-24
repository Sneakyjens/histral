extends Node
## Geführter Einstieg, Auftragsliste, NPC dreht sich zum Spieler. godot --headless --path . --quit-after 900 res://tests/guide_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	# Ohne Fenster setzt Godot den Viewport auf 64 × 64.
	get_viewport().size = Vector2i(1280, 720)
	World.reset()
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(0.6).timeout
	var guide := scene.get_node("HUD").get_children().filter(func(n: Node) -> bool: return n is Guide)[0] as Guide
	_check("guide: first hint names a villager and a distance", guide.hint_text().begins_with("Walk to") and guide.hint_text().contains(" m)"))
	var screen := get_viewport().get_visible_rect()
	_check("guide: first hint is on screen", guide._hint.is_visible_in_tree() and screen.encloses(guide._hint.get_global_rect()))
	World.apply("p1", {"cmd": "begin_encounter", "npc": "elda"})
	_check("guide: after the greeting it explains speaking", guide.hint_text().contains("Ctrl"))
	World.apply("p1", {"cmd": "note_said", "npc": "elda", "said": "Hello there."})
	_check("guide: after speaking it points to what is stirring in the valley", guide.hint_text().contains("stirring in the valley"))
	World.apply("p1", {"cmd": "tell", "npc": "mira", "claim": {"subject": "bram", "predicate": "cheats_customers", "negated": false}})
	_check("guide: after a rumor it points at the chronicle", guide.hint_text().contains("J"))
	# Echter Tastendruck: J zählt nur, wenn sich die Chronik auch öffnet.
	var key := InputEventKey.new()
	key.keycode = KEY_J
	key.pressed = true
	var journal = scene.get_node("Chronicle")
	var box := scene.get_node("DialogueBox") as DialogueBox
	box.open_thinking("Elda")
	get_viewport().push_input(key)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("guide: J during a conversation neither opens the chronicle nor counts", not journal.is_showing() and guide.hint_text().contains("J"))
	box.close()
	get_viewport().push_input(key)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("guide: J opens the chronicle", journal.is_showing())
	journal._switch(0)
	_check("guide: hint disappears after the chronicle was opened", guide.hint_text().is_empty())
	World.apply("p1", {"cmd": "begin_encounter", "npc": "elda"})
	World.quest_text("p1", "elda")
	await get_tree().process_frame
	var quests_label: HudLabel = guide._quests
	_check("tracker: task is on screen", quests_label.is_visible_in_tree() and screen.encloses(quests_label.get_global_rect()))
	_check("tracker: active task is listed", quests_label.text.contains("Meet Mira and Bram"))
	var npcs := get_tree().get_nodes_in_group("npcs")
	_check("npcs: three villagers and two from Stonefold are in the group", npcs.size() == 5)
	World.reset()
	scene.queue_free()
	await get_tree().create_timer(0.25).timeout
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
