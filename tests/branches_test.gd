extends Node
## Gepaarte Läufe mit der im Modellversuch gefundenen Regel.
const Pacts := preload("res://scripts/world/village_pacts.gd")
const RULE := {"watch":"bram.grain","when":"above","threshold":4,"give":"bram.grain.elda","reserve":3}


func _ready() -> void:
	await get_tree().process_frame
	var c := World.content
	var eligible := 0
	var different := 0
	var changed_shelf := 0
	var persistent := 0
	var remembered := 0
	var histories := {}
	var failures := 0
	for seed_id in range(1,121):
		var s := WorldState.new()
		s.seed = seed_id
		s.set_initial_relations(c.rules.relations)
		WorldEvents.opening(s,c)
		WorldEvents.harvest(s,c,-1)
		if not Pacts.adopt(s,c,RULE,s.events.size()-1):
			continue
		eligible += 1
		var b := WorldState.from_dict(s.to_dict())
		if not TradeRules.buy(b,c,"p1","bram","grain",2).ok:
			failures += 1
			continue
		var changed := false
		var timing := []
		for step in int(c.rules.day_ticks):
			var before: int = s.pact.uses
			RumorSpread.tick(s,c)
			RumorSpread.tick(b,c)
			if before != s.pact.uses:
				timing.append(s.tick)
			changed = changed or Economy.stock(s,c,"elda","bread") != Economy.stock(b,c,"elda","bread")
		var other := b.events.filter(func(ev): return ev.type=="pact_delivery").map(func(ev): return ev.tick)
		histories[str(timing)] = true
		if "postpone" in NpcView.attitude_text(b,c,"bram","p1"):
			remembered += 1
		if timing != other:
			different += 1
		if changed:
			changed_shelf += 1
		if s.pact.uses != b.pact.uses:
			persistent += 1
	print("120 worlds, eligible ",eligible,", distinct baseline schedules ",histories.size(),", changed schedule ",different,", changed bread shelf ",changed_shelf,", changed delivery total ",persistent,", seller memories ",remembered)
	if eligible == 0 or different == 0 or remembered != different:
		failures += 1
	print("RESULT: %d failures"%failures)
	get_tree().quit(failures)
