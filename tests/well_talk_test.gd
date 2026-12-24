extends Node
## Brunnengespräch mit vorbereiteten Modellantworten, ohne echtes Modell.
const Plans := preload("res://scripts/world/resident_plans.gd")
const Gen := preload("res://tests/well_words_gen.gd")
const GOOD := {"elda":"Someone left a warm loaf on my shelf.","mira":"And you haven't eaten it yet?"}
const FALLBACK := "Someone left me a loaf from the shared oven."
var failures := 0
var director
var main
var gen


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1


func simulate(seconds: float) -> void:
	for i in roundi(seconds*60):
		director._physics_process(1.0/60)


func share_loaf() -> void:
	var items: Dictionary = TradeRules.wallet(World.state,World.content,"p1").items
	items.merge({"grain":1,"wood":1},true)
	check("loaf really baked",World.Firewood.batch(World.state,World.content,"p1").ok)


func noon(gift := true) -> WorldState:
	World.reset()
	var s := World.state
	s.tick = 6
	while Dice.below(3,s.seed,0,905,13)==0:
		s.seed += 1
	Economy.stock(s,World.content,"elda","grain")
	Economy.stock(s,World.content,"elda","bread")
	s.stocks.elda.merge({"grain":4,"bread":5},true)
	gen.requests.clear()
	gen.words = GOOD
	gen.hold = false
	gen.fail = false
	if gift:
		share_loaf()
	return s


func talks(s: WorldState) -> Array:
	return s.events.filter(func(e): return e.type=="well_talk")


func test_rules() -> void:
	var s := noon()
	var c := World.content
	var topic := Plans.well_topic(s,c)
	check("topic is the gift",s.events[topic.cause].type=="gift")
	var sent: String = Plans.well_request(s,c,topic).messages.back().content
	check("request holds no player and no third neighbour","p1" not in sent and "Bram" not in sent and "bram" not in sent)
	check("good words pass",Plans.well_words(s,c,topic,GOOD)==["Someone left a warm loaf on my shelf.","And you haven’t eaten it yet?"])
	for bad in [
		{"elda":"*smiles* Someone left me a loaf."},
		{"elda":"Elda: Someone left me a loaf."},
		{"elda":"Someone left me a loaf for 3 coins."},
		{"elda":"Bram must have left that loaf."},
		{"elda":"Someone left me something nice."},
		{"elda":"Someone left me a loaf\nand ran."},
		{"elda":GOOD.mira},
		{"mira":"I'll bring you some butter for it."},
		{"mira":"Then sell it to me."},
		{"mira":"Loaf? Did you eat it?"},
		{"mira":"He must like you."},
		{"mira":"And you haven't eaten it y"},
		{"mira":""},
		{"mira":7},
		{"mira":"a".repeat(200)}]:
		var data := GOOD.duplicate()
		data.merge(bad,true)
		check("rejected "+JSON.stringify(bad).left(60),Plans.well_words(s,c,topic,data).is_empty())


func test_well_context() -> void:
	var s := noon(false)
	var c := World.content
	var previous := {}
	for count in 3:
		s.stocks.elda.bread = count
		var topic := Plans.well_topic(s,c)
		var prompt: Dictionary = JSON.parse_string(Plans.well_request(s,c,topic).messages.back().content)
		var retry: Dictionary = JSON.parse_string(Plans.well_request(s,c,topic,1).messages.back().content)
		check("reply stays on topic %d"%count,prompt.mira_reply in topic.reactions and retry.mira_reply in topic.reactions and prompt.mira_reply!=retry.mira_reply and prompt.news==retry.news)
		var words := {"elda":topic.lines[0],"mira":topic.lines[1]}
		check("stock line fits %d"%count,Plans.well_words(s,c,topic,words).size()==2)
		if count>0:
			check("stock change invalidates draft %d"%count,not Plans.same_topic(previous,topic) and Plans.well_words(s,c,previous,words).is_empty())
		previous = topic
	s.stocks.elda.bread = 5
	s.add_event("bakery","elda","oven","",-1,{"action":"gift_bake"})
	var gift := Plans.well_topic(s,c)
	for line in ["Grain waited right by my door.","I gave someone a grainy loaf.","A stranger gave me grain on the road home."]:
		check("reject "+line,Plans.well_words(s,c,gift,{"elda":line,"mira":"Good timing."}).is_empty())
	check("gift remains a handover",Plans.well_words(s,c,gift,{"elda":"Someone handed me grain on the road.","mira":"That saved you a walk."}).size()==2)
	# Zwischen Anfrage und Ankunft kauft der Spieler einen der letzten zwei Laibe.
	s = noon(false)
	s.stocks.elda.bread = 2
	var draft := {"topic":Plans.well_topic(s,c),"words":{"elda":"Only two loaves left.","mira":"What about supper?"}}
	check("player buys a loaf",World.trade("p1","elda","buy","bread",1).ok and s.stocks.elda.bread==1)
	check("meeting uses current shelf",World.well_meeting(draft) and talks(s)[0].data.exchange[0]=="I’m down to my last loaf.")


func test_spoken() -> void:
	var s := noon()
	var before := JSON.stringify([s.stocks,s.purses,s.inventory,s.relations])
	simulate(1)
	check("asked while walking",gen.requests.size()==1 and talks(s).is_empty() and director._runs.elda.linger<=0)
	simulate(9.5)
	var said := talks(s)
	check("model words spoken once",said.size()==1 and said[0].data.exchange[0]==GOOD.elda and gen.requests.size()==1)
	check("cause stays with the gift",s.events[said[0].cause].type=="gift" and said[0].data.keys()==["exchange"])
	check("only both remember","warm loaf" in Plans.context(s,"elda") and "warm loaf" in Plans.context(s,"mira") and "warm loaf" not in Plans.context(s,"bram"))
	check("talk moves no goods",JSON.stringify([s.stocks,s.purses,s.inventory,s.relations])==before)
	var copy := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	check("words survive saving",talks(copy)[0].data.exchange==said[0].data.exchange and Plans.well_topic(copy,World.content).is_empty())
	simulate(30)
	check("not again the same day",not World.well_meeting({}) and talks(s).size()==1)
	s.tick += int(World.content.rules.day_ticks)
	check("yesterday's words are not repeated",Plans.well_words(s,World.content,{"key":["loaf"]},GOOD).is_empty())
	check("another topic the next day",Plans.well_topic(s,World.content).get("cause",0)==-1)


func test_trouble() -> void:
	var s := noon()
	gen.fail = true
	simulate(10.5)
	check("no second call after an outage",gen.requests.size()==1)
	check("failure falls back",talks(s).size()==1 and talks(s)[0].data.exchange[0]==FALLBACK)
	s = noon()
	gen.words = {"elda":"I'll give you this loaf.","mira":"Thanks!"}
	simulate(10.5)
	check("one new attempt, then stop",gen.requests.size()==2 and gen.requests[0].seed_value!=gen.requests[1].seed_value)
	check("invented promise falls back",talks(s).size()==1 and talks(s)[0].data.exchange[0]==FALLBACK)
	# Antwort kommt erst nach dem Gespräch
	s = noon()
	gen.hold = true
	simulate(14)
	check("slow model falls back in time",talks(s).size()==1 and talks(s)[0].data.exchange[0]==FALLBACK and director._runs.elda.title=="Talking to Mira")
	gen.released.emit()
	simulate(2)
	check("late words are dropped",talks(s).size()==1 and talks(s)[0].data.exchange[0]==FALLBACK)
	# Antwort kommt, während beide schon Wasser schöpfen
	s = noon()
	gen.hold = true
	simulate(0.1)
	while director._runs.is_empty() or director._runs.mira.linger<=0 or director._runs.elda.linger<=0:
		simulate(0.1)
	check("both wait for the words",talks(s).is_empty())
	gen.released.emit()
	simulate(0.1)
	check("words just in time",talks(s).size()==1 and talks(s)[0].data.exchange[0]==GOOD.elda)
	# Neue Welt während der Anfrage
	s = noon()
	gen.hold = true
	simulate(2)
	World.reset()
	simulate(0.1)
	gen.released.emit()
	simulate(0.1)
	check("other world stays untouched",talks(World.state).is_empty() and talks(s).is_empty() and director._talk.is_empty())
	# Neuer Anlass unterwegs: die alte Antwort passt nicht mehr
	s = noon(false)
	gen.hold = true
	gen.words = {"elda":"This handle is loose, my flour hands and mint agree.","mira":"What a mouthful."}
	simulate(1)
	share_loaf()
	gen.hold = false
	gen.words = GOOD
	simulate(0.1)
	gen.released.emit()
	simulate(9.5)
	check("fresh gift replaces the topic",gen.requests.size()==2 and talks(s).size()==1 and talks(s)[0].data.exchange[0]==GOOD.elda and s.events[talks(s)[0].cause].type=="gift")
	# Mira wird aufgehalten, das Treffen findet nicht statt
	s = noon()
	simulate(2)
	var box = main.get_node("DialogueBox")
	box.open_thinking("Mira")
	box.focus_3d = main.get_node("Mira")
	simulate(20)
	box.close()
	simulate(20)
	check("missed meeting makes no talk",talks(s).is_empty() and not s.facts.has("well:conversation") and director._talk.is_empty())
	# Krankheit unterwegs
	s = noon()
	simulate(2)
	s.facts["mira:is_ill"] = true
	simulate(20)
	check("no talk with a sick neighbour",Economy.is_ill(s,"mira") and talks(s).is_empty())
	# Entwurf aus einem anderen Thema darf nicht durchrutschen
	s = noon()
	var stale := Plans.well_topic(s,World.content)
	stale.cause = -1
	World.well_meeting({"topic":stale,"words":GOOD})
	check("draft for another cause is ignored",talks(s)[0].data.exchange[0]==FALLBACK)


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
	test_rules()
	test_well_context()
	test_spoken()
	test_trouble()
	main.queue_free()
	await get_tree().create_timer(0.3).timeout
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
