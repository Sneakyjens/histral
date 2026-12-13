extends Node

const Pacts := preload("res://scripts/world/village_pacts.gd")
var failures := 0


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1


func _ready() -> void:
	await get_tree().process_frame
	var c := World.content
	var variants := {}
	var last := -1
	var different := true
	for seed_id in 120:
		var opening := WorldState.new()
		opening.seed = seed_id
		WorldEvents.harvest(opening,c,last)
		different = different and last != opening.facts.harvest
		last = opening.facts.harvest
		variants[last] = true
	check("different successive harvests",different and variants.size()==6)
	World.reset()
	var s := World.state
	World.apply("p1",{"cmd":"work","station":"Mill"})
	var cause := s.events.size()-1
	var rule := {"watch":"bram.grain","when":"above","threshold":4,"give":"bram.grain.elda","reserve":3}
	check("work informs decision",Pacts.history(s)[0].target == "Mill")
	check("impossible route refused",not World.adopt_pact(rule.merged({"give":"bram.herbs.elda"},true),cause))
	check("no invented operators",not World.adopt_pact(rule.merged({"when":"always"},true),cause))
	check("adopt",World.adopt_pact(rule,cause))
	check("no stacking",not World.adopt_pact(rule,cause))
	var original := JSON.stringify(s.to_dict())
	var other := WorldState.from_dict(JSON.parse_string(original))
	World.trade("p1","bram","buy","grain",2)
	check("real purchase",Economy.stock(s,c,"bram","grain")==4)
	s.tick += 1
	other.tick += 1
	Pacts.tick(s,c)
	Pacts.tick(other,c)
	check("purchase changes outcome",s.pact.uses==0 and other.pact.uses==1)
	var recalled := WorldState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	check("seller remembers delay","postpone" in NpcView.attitude_text(recalled,c,"bram","p1"))
	check("no false attribution","postpone" not in NpcView.attitude_text(recalled,c,"bram","p2") and "postpone" not in NpcView.attitude_text(other,c,"bram","p1"))
	check("delay linked to transaction",s.events[s.events.back().cause].type == "trade")
	check("stock conserved",Economy.stock(other,c,"bram","grain")==5 and Economy.stock(other,c,"elda","grain")==5)
	check("cause chain",other.events.back().cause == other.pact.seq and other.events[other.pact.seq].cause == cause)
	Pacts.tick(other,c)
	check("cooldown",other.pact.uses==1)
	for i in 35:
		other.tick += 1
		Economy.tick(other,c)
		Pacts.tick(other,c)
	check("limited uses",other.pact.uses==3)
	s.tick = s.pact.until
	Economy.put(s,c,"bram","grain",3)
	Pacts.tick(s,c)
	check("expired",s.pact.uses==0)
	check("different combination",World.adopt_pact({"watch":"bram.grain","when":"above","threshold":2,"give":"mira.wool.elda","reserve":2},cause))
	s.tick += 1
	Pacts.tick(s,c)
	check("independent condition and effect",Economy.stock(s,c,"elda","wool")==1)
	print("RESULT: %d failures"%failures)
	get_tree().quit(failures)
