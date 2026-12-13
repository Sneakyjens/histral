extends "res://tests/residents_test.gd"
## Drei getrennte Godot-Prozesse, gemeinsamer isolierter Testordner.
const PATH := "user://aid_restart_probe.json"


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()!="headless" or args.size()!=1 or args[0] not in ["depart","arrive","return"]:
		get_tree().quit(2)
		return
	World._clock.paused = true
	if args[0]!="depart":
		var loaded := SaveGame.load_state(PATH)
		if loaded==null:
			get_tree().quit(3)
			return
		World.state = loaded
		WorldRules.reconcile_memory(loaded)
	main = preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	director = get_tree().get_first_node_in_group("resident_director")
	director.set_physics_process(false)
	main.get_node("Player").global_position = Vector3(3,0,6)
	var s := World.state
	match args[0]:
		"depart":
			s = herb_run()
			simulate(2.0)
			check("checkpoint away from home",s.facts["village:aid_run"].step>0 and s.stocks.mira.herbs==2)
		"arrive":
			simulate(0.1)
			check("resumed en route",director.journey().get("title")=="Bringing herbs" and main.get_node("Mira").global_position.distance_to(director.homes.mira)>0.4)
			simulate(7.5)
			check("single arrival",s.stocks.mira.herbs==1 and s.situations.illness_in_valley.assisted)
		"return":
			simulate(0.1)
			check("resumed return",director.journey().get("title")=="Heading home")
			simulate(15.0)
			check("home without second payment",s.stocks.mira.herbs==1 and s.facts["elda:since"]==-TradeRules.HERB_TICKS and not s.facts.has("village:aid_run"))
	if args[0]!="return":
		check("saved checkpoint",SaveGame.save(s,PATH))
	main.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
