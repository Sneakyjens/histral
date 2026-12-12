extends Node
## Live (braucht Ollama): Verkauft Elda Brot und nennt sie den richtigen Preis?
func _ready() -> void:
	await get_tree().process_frame
	AI.set_adapter("ollama")
	World.reset()
	var session := NpcSession.new(NpcProfile.load_file("res://data/npcs/elda.json"), "p1")
	session.begin()
	for line in ["Hello.", "What do you sell?", "I would like to buy two loaves of bread.", "Can I buy fish from you?"]:
		var reply: Dictionary = await session.reply_to(line)
		print("YOU: ", line, "\nELDA: ", reply["say"], "   [coins=", TradeRules.coins(World.state, World.content, "p1"), " bread=", TradeRules.count(World.state, World.content, "p1", "bread"), "]")
	get_tree().quit()
