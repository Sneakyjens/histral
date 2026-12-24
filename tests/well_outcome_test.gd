extends "res://tests/well_talk_test.gd"
## Aus dem Gespräch am Brunnen wird Eldas Einkauf. Das Modell wählt, die Regeln buchen.
const Oven := preload("res://scripts/world/bakery.gd")
const COLD := {"elda":"Firewood stacked high, and not a bit of grain.","mira":"That oven must feel neglected."}
var price := 0


## Holz ist da, Korn nicht. Den Einkauf hatte Elda vorher selbst aufgeschoben.
func stuck(choice := "ask_for_grain",bread := 5) -> WorldState:
	var s := noon(false)
	var c := World.content
	s.stocks.elda.merge({"grain":0,"wood":0,"bread":bread},true)
	Economy.stock(s,c,"bram","grain")
	s.stocks.bram.grain = 5
	Economy.purse(s,c,"elda")
	Economy.purse(s,c,"bram")
	TradeRules.wallet(s,c,"p1").items["wood"] = 1
	check("wood sold",World.trade("p1","elda","sell","wood",1).ok)
	price = TradeRules.shop_price(s,c,"bram","grain")
	World.bakery_decision("save")
	gen.words = COLD
	gen.choices.clear()
	gen.choice = choice
	gen.hold_choice = false
	return s


func orders(s: WorldState) -> Array:
	return s.events.filter(func(e): return e.type=="bakery" and e.data.action=="order")


func goods(s: WorldState) -> String:
	return JSON.stringify([s.stocks,s.purses,s.inventory,s.relations])


func until_talk(s: WorldState) -> void:
	for i in 1500:
		if not talks(s).is_empty():
			return
		director._physics_process(1.0/60)


func test_chain() -> void:
	var s := stuck()
	var before := goods(s)
	var cash: Array = [s.purses.elda,s.purses.bram]
	check("she had put it off",s.facts.has("bakery:held") and Oven.choices(s,World.content).is_empty())
	until_talk(s)
	check("they talk about the empty bin",talks(s).size()==1 and talks(s)[0].data.exchange[0]==COLD.elda)
	simulate(4)
	check("asked once, nothing during the talk",gen.choices.size()==1 and orders(s).is_empty() and goods(s)==before)
	var sent: String = gen.choices[0].messages.back().content
	check("request holds no player","p1" not in sent)
	simulate(5)
	check("order follows the talk",orders(s).size()==1 and s.facts["bakery:trip"].phase=="out" and goods(s)==before)
	var order: Dictionary = orders(s)[0]
	var talk: Dictionary = s.events[order.cause]
	check("chain leads back to the player",talk.type=="well_talk" and s.events[talk.cause].type=="trade" and s.events[talk.cause].actor=="p1")
	check("trip keeps credit for the wood",s.events[s.facts["bakery:trip"].cause].actor=="p1")
	check("survives saving",WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))).facts["bakery:trip"].phase=="out")
	simulate(60)
	check("bought once, baked once",s.stocks.elda.bread==7 and s.stocks.elda.wood==0 and s.stocks.elda.grain==0 and s.stocks.bram.grain==4 and s.purses.elda==cash[0]-price and s.purses.bram==cash[1]+price and not s.facts.has("bakery:trip"))
	check("one order in all",orders(s).size()==1 and not World.well_outcome(order.cause,"ask_for_grain"))


func quiet(label: String,s: WorldState) -> void:
	simulate(40)
	check(label,talks(s).size()==1 and orders(s).is_empty() and not s.facts.has("bakery:trip") and s.stocks.bram.grain==5)


func test_refusals() -> void:
	var s := stuck("nothing")
	quiet("nothing means nothing",s)
	s = stuck("")
	quiet("outage means nothing",s)
	s = stuck("bake_for_free")
	quiet("unknown action means nothing",s)
	# Antwort erst nach dem Abschied
	s = stuck()
	gen.hold_choice = true
	until_talk(s)
	simulate(9)
	gen.released.emit()
	quiet("late answer is dropped",s)
	# Andere Welt während der Anfrage
	s = stuck()
	gen.hold_choice = true
	until_talk(s)
	World.reset()
	simulate(0.1)
	gen.released.emit()
	simulate(12)
	check("other world stays untouched",orders(World.state).is_empty() and orders(s).is_empty() and director._outcome.is_empty())


func test_countercheck() -> void:
	# Gleiche Lage. Diesmal kommt während des Gesprächs Korn an.
	var s := stuck()
	until_talk(s)
	simulate(2)
	TradeRules.wallet(s,World.content,"p1").items["grain"] = 1
	check("grain handed over",World.gift("p1","elda","grain",1).ok)
	simulate(20)
	check("gift during the talk cancels the plan",orders(s).is_empty() and s.stocks.elda.grain==1 and s.stocks.bram.grain==5)
	# Bram verkauft seinen Vorrat, während sie schon unterwegs ist.
	s = stuck()
	var cash: int = s.purses.elda
	until_talk(s)
	simulate(18)
	check("already under way",orders(s).size()==1 and s.facts["bakery:trip"].step>0)
	s.stocks.bram.grain = 1
	simulate(40)
	check("turns back with a reason",s.events.any(func(e): return e.type=="bakery" and e.data.action=="cancel" and "no spare grain" in e.data.text) and s.purses.elda==cash and s.stocks.bram.grain==1 and not s.facts.has("bakery:trip"))


func test_single_order() -> void:
	# Die eigene Entscheidung der Backstube kommt dem Gespräch zuvor.
	var s := stuck()
	until_talk(s)
	simulate(2)
	s.facts.erase("bakery:held")
	s.facts.erase("bakery:next")
	World.bakery_decision("buy_and_bake")
	simulate(50)
	check("own order wins, no second one",orders(s).size()==1 and s.stocks.bram.grain==4 and s.stocks.elda.bread==7)
	# Umgekehrt: nach dem Gespräch bietet die Backstube nichts mehr an.
	s = stuck()
	until_talk(s)
	simulate(9)
	s.facts.erase("bakery:next")
	World.bakery_decision("buy_and_bake")
	check("talk order blocks the other",orders(s).size()==1 and Oven.choices(s,World.content).is_empty())
	# Mit Korn im Haus wird der Einkauf gar nicht erst angeboten.
	s = stuck()
	s.stocks.elda.grain = 2
	until_talk(s)
	simulate(12)
	check("not offered with grain at home",gen.choices.is_empty() and orders(s).is_empty())


func _ready() -> void:
	main = preload("res://scenes/main3d.tscn").instantiate()
	add_child(main)
	await get_tree().physics_frame
	director = get_tree().get_first_node_in_group("resident_director")
	director.people.erase("tess")  # bleibt hier daheim: Ihr Weg hat einen eigenen Test (road_test)
	director.set_physics_process(false)
	World._clock.paused = true
	main.get_node("Player").global_position = Vector3(0,0,12)
	gen = Gen.plug_in()
	var s := stuck()
	var topic := Plans.well_topic(s,World.content)
	check("rule lines pass the own check",Plans.well_words(s,World.content,topic,{"elda":topic.lines[0],"mira":topic.lines[1]}).size()==2)
	test_chain()
	test_refusals()
	test_countercheck()
	test_single_order()
	main.queue_free()
	await get_tree().create_timer(0.3).timeout
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
