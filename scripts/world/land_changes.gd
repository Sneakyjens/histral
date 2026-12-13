extends RefCounted
## Lokale Geländeoperationen in Metern. Nur der Host erzeugt neue Formen.
const SITES := {"north":Vector2(0,-64),"east":Vector2(64,0),"south":Vector2(0,64),"west":Vector2(-64,0)}
const VALUES := {"core":[-4,-3,-2,2,3],"radius":[8,9,10],"rim":[0,1,2]}


static func valid(plan: Dictionary) -> bool:
	if plan.size() != 4 or not plan.get("site") is String or not SITES.has(plan.site):
		return false
	for key in VALUES:
		var n: Variant = plan.get(key)
		if not (n is float or n is int) or not is_finite(float(n)) or absf(float(n)) > 10 or float(n) != floorf(float(n)) or not int(n) in VALUES[key]:
			return false
	return true


static func restore(raw: Variant, tick: int) -> Dictionary:
	var forms := {}
	if raw is Dictionary:
		for site in SITES:
			var entry: Variant = raw.get(site)
			if not entry is Dictionary or not entry.get("tick") is int or entry.tick < 0 or entry.tick > tick:
				continue
			var plan: Variant = entry.get("plan")
			if plan is Dictionary and valid(plan) and plan.site == site:
				forms[site] = {"tick":entry.tick,"plan":plan}
	return forms


static func request(s: WorldState, sites: Array) -> TextGenRequest:
	var r := TextGenRequest.new()
	r.role = "resident"
	r.seed_value = Dice.below(2147483647,s.seed,s.tick,920,0)
	var options := {}
	for site in sites:
		var p: Vector2 = SITES[site]
		var trees := 0
		for tree in s.flora:
			if p.distance_to(Vector2(tree.x,tree.z)*0.1) <= 10:
				trees += 1
		options[site] = {"trees":trees,"forage":s.forage[Ecology.tile_index(int(p.x*10),int(p.y*10))]}
	r.system_prompt = "Design one terrain change after a tremor. Choose a site based on the story seed and local habitat. Core is signed vertical displacement in metres, rim is raised rock around it. Negative cores make hollows. Larger radii displace more trees and grazing animals. Return only the four specified fields."
	var themes := ["an old buried spring gives way","a ridge pushes through the pasture","a ring of stone rises around a hollow","a forest clearing splits open"]
	r.messages = [{"role":"user","content":JSON.stringify({"sites":options,"seed":themes[Dice.below(themes.size(),s.seed,s.tick,920,1)]})}]
	var props := {"site":{"type":"string","enum":sites}}
	for key in VALUES:
		props[key] = {"type":"integer","enum":VALUES[key]}
	r.schema = {"type":"object","properties":props,"required":props.keys(),"additionalProperties":false}
	r.max_tokens = 75
	return r


static func fallback(s: WorldState, sites: Array) -> Dictionary:
	var plan := {"site":sites[Dice.below(sites.size(),s.seed,s.tick,921,0)]}
	for key in VALUES:
		var choices: Array = VALUES[key]
		plan[key] = choices[Dice.below(choices.size(),s.seed,s.tick,921,plan.size())]
	return plan


static func describe(plan: Dictionary) -> String:
	var feature := "ridge" if plan.core > 0 else ("crater" if plan.rim > 0 else "hollow")
	return "A tremor left a new %s %s of the village." % [feature,plan.site]


static func apply(s: WorldState, plan: Dictionary) -> bool:
	if not valid(plan) or s.landforms.has(plan.site):
		return false
	var p: Vector2 = SITES[plan.site]
	var radius := int(plan.radius)
	var clean := {"site":plan.site,"radius":radius,"core":int(plan.core),"rim":int(plan.rim)}
	s.landforms[plan.site] = {"tick":s.tick,"plan":clean}
	var old := s.flora.size()
	s.flora = s.flora.filter(func(tree: Dictionary) -> bool: return p.distance_to(Vector2(tree.x,tree.z)*0.1) > radius)
	s.flora_rev += 1
	Ecology.ensure_forage(s)
	var tiles := []
	for i in s.forage.size():
		var tile := Vector2(i % Ecology.TILES,i / Ecology.TILES) + Vector2.ONE * (0.5 - Ecology.TILES*0.5)
		if p.distance_to(tile * Ecology.TILE_DM * 0.1) <= radius:
			s.forage[i] = 0
			tiles.append(i)
	var line := describe(clean)
	s.nature_log.append({"tick":s.tick,"text":line})
	if s.nature_log.size() > 40:
		s.nature_log.pop_front()
	s.add_event("land_change","world",plan.site,"",-1,{"text":line,"trees":old-s.flora.size(),"tiles":tiles,"plan":clean})
	return true
