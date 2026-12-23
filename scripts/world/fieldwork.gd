extends RefCounted
## Die erste Meldung pro Geländeform wird bezahlt. Die Ortskenntnis bleibt persönlich.
const REWARD := 3
const WOOL := 2
const STATIONS := {"weave":"Herbs","report":"Mill","batch":"Inn","blanket":"Herbs"}


static func visited(s: WorldState, who: String, site: String) -> bool:
	return s.facts.has(who+":survey:"+site)


static func survey(s: WorldState, who: String, pos: Vector3) -> void:
	for site in s.landforms:
		if visited(s,who,site):
			continue
		var plan: Dictionary = s.landforms[site].plan
		var center: Vector2 = Terrain3D.Land.SITES[site]
		if center.distance_to(Vector2(pos.x,pos.z)) > plan.radius+1 or absf(pos.y-Terrain3D.height(pos.x,pos.z,s))>1.5:
			continue
		var line := "Surveyed the %s site."%site
		if not s.facts.has("report:"+site):
			line += " Take your notes to the mill."
		var seq := s.add_event("survey",who,site,"",-1,{"text":line})
		s.facts[who+":survey:"+site] = seq


static func pending(s: WorldState, who: String) -> String:
	for site in s.landforms:
		if visited(s,who,site) and not s.facts.has("report:"+site):
			return site
	return ""


static func perform(s: WorldState, c: WorldContent, who: String, station: String, task: String, site: String) -> Dictionary:
	if not STATIONS.has(task) or STATIONS[task] != station:
		return {"ok":false,"text":"This work belongs at another station."}
	if task=="batch":
		return preload("res://scripts/world/firewood.gd").batch(s,c,who)
	var cause := -1
	var line := ""
	if task == "weave":
		var items: Dictionary = TradeRules.wallet(s,c,who).items
		if items.get("wool_wrap",0)>0:
			return {"ok":false,"text":"You already have a shawl."}
		if items.get("wool",0)<WOOL:
			return {"ok":false,"text":"You need two balls of wool. Mira sells wool."}
		items.wool -= WOOL
		if items.wool == 0:
			items.erase("wool")
		items.wool_wrap = 1
		line = "You made a woollen shawl. It is now on your shoulders."
	elif task == "blanket":
		var need := Skills.effect(s,c,who,"weaving","blanket_wool")
		var items: Dictionary = TradeRules.wallet(s,c,who).items
		if items.get("wool",0)<need:
			return {"ok":false,"text":"You need %d balls of wool. Mira sells wool."%need}
		items.wool -= need
		if items.wool == 0:
			items.erase("wool")
		items.blanket = int(items.get("blanket",0))+1
		line = "You wove a blanket. Elda and Bram buy them."
	else:
		if not s.landforms.has(site) or not visited(s,who,site):
			return {"ok":false,"text":"Visit the site first."}
		if s.facts.has("report:"+site):
			return {"ok":false,"text":"The mill already has that report."}
		if Economy.is_ill(s,"bram") or Economy.purse(s,c,"bram") < REWARD:
			return {"ok":false,"text":"Bram cannot pay today. Your notes are still good."}
		cause = int(s.facts[who+":survey:"+site])
		Economy.pay(s,c,"bram",REWARD)
		TradeRules.add_coins(s,c,who,REWARD)
		s.facts["report:"+site] = who
		line = "Bram paid %d coins for the first survey of the %s site."%[REWARD,site]
	s.add_event("work",who,station,"",cause,{"text":line,"task":task,"site":site if task=="report" else "","item":{"weave":"wool_wrap","blanket":"blanket"}.get(task,"coins")})
	return {"ok":true,"text":line}
