extends "res://tests/screenshot_ui.gd"
## Charakterfenster eines Neulings und einer erfahrenen Bäckerin. godot --path . res://tests/screenshot_skills.tscn -- preview


func _ready() -> void:
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.5).timeout
	_key(KEY_C)
	await get_tree().create_timer(0.3).timeout
	await _shot("skills_new")
	_key(KEY_C)
	await get_tree().create_timer(0.3).timeout
	var s := World.state
	for i in 24:
		s.tick += 9
		s.add_event("work", "p1", "Inn", "", -1, {"text": ""})
	for i in 6:
		s.add_event("tend", "p1", "p1", "", -1, {"heal": 20, "self": true})
	s.add_event("loot", "p1", "", "", -1, {"coins": 3, "reason": "kill"})
	for npc in ["elda", "mira", "bram"]:
		s.set_relation(npc, "p1", "regard", 60)
		s.set_relation(npc, "p1", "trust", 40)
	TradeRules.wallet(s, World.content, "p1")["items"] = {"wool_wrap": 1, "leather_vest": 1, "iron_sword": 1, "wool": 5, "blanket": 1}
	World.changed.emit()
	await _shot("skills_notice")
	_key(KEY_C)
	await get_tree().create_timer(0.3).timeout
	await _shot("skills_known")
	_key(KEY_I)
	scene.get_node("Chronicle")._travel._select("blanket")
	await _shot("skills_bag")
	_key(KEY_K)
	await _shot("skills_craft")
	get_tree().quit()
