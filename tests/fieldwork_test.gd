extends "res://tests/flow3d_test.gd"
const Work := preload("res://scripts/world/fieldwork.gd")


func _ready() -> void:
	get_viewport().size = Vector2i(1280,720)
	World.reset()
	var main := preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await _wait(0.35)
	var player := main.get_node("Player") as CharacterBody3D
	var c := World.content
	var s := World.state
	var who := Net.local_player_id()
	var pages = main.get_node("Chronicle")._travel
	var rooms := {}
	for room in get_tree().get_nodes_in_group("village_rooms"):
		rooms[room.shop] = room
	_check("no free shawl",not Work.perform(s,c,who,"Herbs","weave","").ok)
	var wallet := TradeRules.wallet(s,c,who)
	var stock := Economy.stock(s,c,"mira","wool")
	_check("buy wool from Mira",World.trade(who,"mira","buy","wool",2).ok and Economy.stock(s,c,"mira","wool")==stock-2)
	_check("correct station only",not Work.perform(s,c,who,"Inn","weave","").ok and wallet.items.wool == 2)
	await _go_to(player,rooms.Herbs.to_global(Vector3.ZERO))
	await _key(KEY_C)
	_check("character page",pages.character.is_visible_in_tree() and not pages.weave.disabled)
	pages.weave.pressed.emit()
	await _wait(0.2)
	_check("wool turned into shawl",not wallet.items.has("wool") and wallet.items.get("wool_wrap")==1)
	_check("shawl attached",player.figure()._shawl!=null and player.figure()._shawl.visible)
	_check("visible to villagers","woollen shawl" in NpcView.attitude_text(s,c,"mira",who))
	_check("equipped and active",pages.combat._max_hp == 56 and pages.weave.disabled)
	wallet.items.wool = 2
	_check("no duplicate cost",not Work.perform(s,c,who,"Herbs","weave","").ok and wallet.items.wool == 2)
	await _key(KEY_ESCAPE)
	_check("new site",World.reshape({"site":"north","core":-3,"radius":9,"rim":1}))
	_check("cannot claim from map",not Work.perform(s,c,who,"Mill","report","north").ok)
	World.survey_positions({who:Vector3(0,40,-64)})
	_check("must be on ground",not Work.visited(s,who,"north"))
	await _go_to(player,Vector3(0,Terrain3D.height(0,-64)+0.3,-64))
	await _wait(0.5)
	_check("personal field notes",Work.visited(s,who,"north") and not Work.visited(s,"p2","north"))
	_check("journal", "North site explored" in " ".join(Chronicle.render(s,c,who)))
	await _go_to(player,rooms.Mill.to_global(Vector3.ZERO))
	await _key(KEY_C)
	var coins: int = wallet.coins
	var purse := Economy.purse(s,c,"bram")
	s.purses.bram = 0
	pages.submit.pressed.emit()
	_check("no payment without money",wallet.coins == coins and Work.pending(s,who)=="north")
	s.purses.bram = purse
	pages.submit.pressed.emit()
	_check("finite payment",wallet.coins == coins+3 and s.purses.bram == purse-3)
	World.survey_positions({"p2":Vector3(0,Terrain3D.height(0,-64),-64)})
	_check("first report only",Work.visited(s,"p2","north") and not Work.perform(s,c,"p2","Mill","report","north").ok)
	var restored := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check("remembered after load",Work.pending(restored,who)=="" and "first survey" in NpcView.attitude_text(restored,c,"bram",who) and "first survey" not in NpcView.attitude_text(restored,c,"bram","p2"))
	_check("equipment saved",TradeRules.bonus(restored,c,who,"max_hp")==6)
	_check("can give shawl away",World.gift(who,"mira","wool_wrap",1).ok)
	await _wait(0.2)
	_check("removed appearance and bonus",not player.figure()._shawl.visible and pages.combat._max_hp==50 and "woollen shawl" not in NpcView.attitude_text(s,c,"mira",who))
	main.queue_free()
	await _wait(0.3)
	print("RESULT: %d failures"%_failures)
	get_tree().quit(_failures)
