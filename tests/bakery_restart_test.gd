extends "res://tests/residents_test.gd"
## Fünf getrennte Godot-Prozesse spielen Eldas Einkauf mit dem echten Spielstand von World durch.
## order, pay und home beenden normal, crash bricht nach der Zahlung hart ab, ohne zu speichern.
## Braucht einen leeren, isolierten APPDATA-Ordner. Ein vorhandener Spielstand wird nie angefasst.
const PHASES := ["order","crash","pay","home","done"]
const MARK := "user://bakery_restart_probe"


func money(s: WorldState) -> Array:
	return [int(s.purses.elda),int(s.purses.bram)]


func notes(s: WorldState,action: String) -> int:
	return s.events.filter(func(e): return e.type=="bakery" and e.data.action==action).size()


func walk_until(done: Callable) -> bool:
	for i in 2400:
		if done.call():
			return true
		director._physics_process(1.0/60)
	return false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var phase: String = args[0] if args.size()==1 else ""
	var save_there := FileAccess.file_exists(SaveGame.DEFAULT_PATH)
	var ours := FileAccess.file_exists(MARK)
	if DisplayServer.get_name()!="headless" or phase not in PHASES or (phase=="order" and save_there) or (phase!="order" and not (ours and save_there)):
		print("Refused: needs an empty APPDATA and the phases in order ",PHASES)
		get_tree().quit(2)
		return
	World._clock.paused = true
	if phase=="order":
		FileAccess.open(MARK,FileAccess.WRITE).store_string("{}")
	else:
		World.state = SaveGame.load_state()
		WorldRules.reconcile_memory(World.state)
	var start: Array = JSON.parse_string(FileAccess.get_file_as_string(MARK)).get("money",[]).map(func(v): return int(v)) if phase!="order" else []
	World.save_enabled = true
	main = preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	director = get_tree().get_first_node_in_group("resident_director")
	director.set_physics_process(false)
	main.get_node("Player").global_position = Vector3(3,0,6)
	var s := World.state
	var c := World.content
	var elda = main.get_node("Elda")
	var price := TradeRules.shop_price(s,c,"bram","grain")
	match phase:
		"order":
			Economy.stock(s,c,"elda","bread")
			Economy.stock(s,c,"bram","grain")
			Economy.purse(s,c,"elda")
			Economy.purse(s,c,"bram")
			s.stocks.elda.merge({"bread":2,"grain":0,"wood":1},true)
			s.stocks.bram.grain = 5
			FileAccess.open(MARK,FileAccess.WRITE).store_string(JSON.stringify({"money":money(s)}))
			simulate(0.1)
			World.bakery_decision("buy_and_bake")
			check("walks to the mill",walk_until(func(): return s.facts["bakery:trip"].step>=2) and s.facts["bakery:trip"].phase=="out")
		"crash","pay":
			simulate(0.1)
			check("resumes on the way out",elda.errand=="Going to the mill" and elda.global_position.distance_to(director.homes.elda)>1.0)
			check("nothing paid yet",money(s)==start and s.stocks.bram.grain==5 and notes(s,"pickup")==0)
			World._dirty = true
			World.flush_save()
			World._save_wait = 0.0  # der Zeitspeicher darf den Absturz nicht auffangen
			check("pays at the mill",walk_until(func(): return s.facts["bakery:trip"].phase=="carrying"))
			check("one sack for one price",money(s)==[start[0]-price,start[1]+price] and s.stocks.bram.grain==4 and notes(s,"pickup")==1)
			if phase=="crash":
				print("RESULT: %d failures"%failures)
				# Gibt die Ausgabe frei, bevor der Prozess hart endet. Kein Speichern mehr.
				await get_tree().create_timer(0.2).timeout
				OS.kill(OS.get_process_id())
				return
			check("starts home",walk_until(func(): return director._runs.elda.returning and director._runs.elda.route.size()<=3))
		"home":
			simulate(0.1)
			check("resumes with the sack",elda.errand=="Carrying grain" and elda._grain_pack!=null and elda._grain_pack.visible and elda.global_position.distance_to(director.homes.elda)>1.0)
			check("payment kept",money(s)==[start[0]-price,start[1]+price] and s.stocks.elda.bread==2 and s.stocks.elda.grain==0)
			check("arrives",walk_until(func(): return not director._runs.has("elda")))
			check("bakes once",s.stocks.elda.bread==4 and s.stocks.elda.wood==0 and not elda._grain_pack.visible)
		"done":
			simulate(40)
			check("nothing repeats",not s.facts.has("bakery:trip") and s.stocks.elda.bread==4 and s.stocks.bram.grain==4 and money(s)==[start[0]-price,start[1]+price])
			check("each step noted once",notes(s,"order")==1 and notes(s,"pickup")==1 and notes(s,"buy_and_bake")==1)
	main.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT: %d failures"%failures)
	# Kein eigener Speicherbefehl: hier muss World beim Beenden selbst sichern.
	get_tree().quit(1 if failures else 0)
