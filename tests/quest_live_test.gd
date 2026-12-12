extends Node
## Live (braucht Ollama): Erwähnt Elda den Auftrag? godot --headless --path . res://tests/quest_live_test.tscn
func _ready() -> void:
	await get_tree().process_frame
	AI.set_adapter("ollama")
	World.reset()
	var session := NpcSession.new(NpcProfile.load_file("res://data/npcs/elda.json"), "p1")
	session.begin()
	var reply: Dictionary = await session.reply_to("Hello.")
	print("ELDA SAYS: ", reply["say"], " fallback=", reply["fallback"])
	var again: Dictionary = await session.reply_to("What should I do here?")
	print("ELDA SAYS: ", again["say"])
	get_tree().quit()
