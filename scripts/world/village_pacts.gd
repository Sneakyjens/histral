extends RefCounted
## Eine befristete Absprache verknüpft zwei Lager, auch quer zu Lieferketten.
## Bedingung, Schwelle und Wirkung sind unabhängig kombinierbar.
const GOODS := ["grain","bread","fish","herbs","wool","wood"]
const LIMIT := 3


static func vocabulary(content: WorldContent) -> Dictionary:
	var watch := []
	var give := []
	var shops: Dictionary = content.items.shops
	for npc in shops:
		for item in GOODS:
			if not shops[npc].stock.has(item):
				continue
			watch.append(npc+"."+item)
			for other in shops:
				if other != npc and shops[other].stock.has(item):
					give.append(npc+"."+item+"."+other)
	return {"watch":watch,"when":["below","above"],"threshold":[1,2,3,4],"give":give,"reserve":[1,2,3]}


static func valid(content: WorldContent, rule: Dictionary) -> bool:
	var words := vocabulary(content)
	if rule.size() != words.size():
		return false
	for key in words:
		var v: Variant = rule.get(key)
		if key in ["threshold","reserve"]:
			if not (v is int or v is float) or not (v >= 1 and v <= 4) or float(v) != floorf(v):
				return false
			v = int(v)
		if v not in words[key]:
			return false
	return true


const ACTIONS := ["trade","gift","promise_made","claim_told","inspected","work","quest_done","draw_water"]


static func history(s: WorldState) -> Array:
	var recent := []
	for i in range(s.events.size()-1,-1,-1):
		var ev: Dictionary = s.events[i]
		if s.tick-ev.tick > 36 or recent.size() >= 8:
			break
		if ev.type in ACTIONS and (ev.type != "draw_water" or not ev.data.witnesses.is_empty()):
			recent.append({"action":ev.data.get("deal",ev.type),"target":ev.target,"item":ev.data.get("item",""),"count":ev.data.get("quantity",1),"seq":ev.seq})
	return recent


static func routes(s: WorldState, content: WorldContent) -> Array:
	var available := []
	for route: String in vocabulary(content).give:
		var g := route.split(".")
		if not Economy.is_ill(s,g[0]) and Economy.stock(s,content,g[0],g[1]) > 1 and Economy.room_for(s,content,g[2],g[1]) > 0:
			available.append(route)
	return available


static func request(s: WorldState, content: WorldContent, cause: int) -> TextGenRequest:
	var words := vocabulary(content)
	words.give = routes(s,content)
	var stocks := {}
	for watch: String in words.watch:
		var pair := watch.split(".")
		stocks[watch] = Economy.stock(s,content,pair[0],pair[1])
	var props := {}
	for key in words:
		props[key] = {"type":"integer" if key in ["threshold","reserve"] else "string","enum":words[key]}
	var r := TextGenRequest.new()
	r.role = "resident"
	r.seed_value = Dice.below(2147483647,s.seed,s.tick,925,cause)
	r.system_prompt = "As the village council, invent a one-day mutual aid custom after the news. Watch one stock (owner.item). While it is strictly below or above your threshold, give one unit (donor.item.recipient), up to three times, keeping a reserve. Choose a useful combination with enough donor stock. Grain makes bread. Elda can bake an extra batch with firewood and grain. Herbs help sick neighbours. A surplus can trigger a return favour. Prefer a condition that is true now. Respond to recent player actions and consider the results of the previous custom."
	r.messages = [{"role":"user","content":JSON.stringify({"player_actions":history(s),"news":s.events[cause].data.get("text",s.events[cause].type),"stocks":stocks,"previous":s.pact.get("rule",{}),"uses":s.pact.get("uses",0)})}]
	r.schema = {"type":"object","properties":props,"required":props.keys(),"additionalProperties":false}
	r.max_tokens = 95
	return r


static func adopt(s: WorldState, content: WorldContent, rule: Dictionary, cause: int) -> bool:
	if not valid(content,rule) or rule.give not in routes(s,content) or cause < 0 or cause >= s.events.size() or s.tick < s.pact.get("until",0):
		return false
	var clean := rule.duplicate()
	clean.threshold = int(clean.threshold)
	clean.reserve = int(clean.reserve)
	var w: PackedStringArray = clean.watch.split(".")
	var g: PackedStringArray = clean.give.split(".")
	var line := "For a day, while %s's %s stock is %s %d, %s will share %s with %s, keeping %d in reserve." % [content.npc_name(w[0]),w[1],clean.when,clean.threshold,content.npc_name(g[0]),g[1],content.npc_name(g[2]),clean.reserve]
	var donor := g[0]
	if Economy.stock(s,content,donor,g[1]) <= clean.reserve:
		return false
	var seq := s.add_event("pact",g[0],g[2],"",cause,{"text":line,"rule":clean,"considered":history(s).map(func(entry): return entry.seq)})
	s.pact = {"rule":clean,"seq":seq,"until":s.tick+int(content.rules.day_ticks),"uses":0,"next":s.tick+1}
	return true


static func tick(s: WorldState, content: WorldContent) -> void:
	var pact := s.pact
	if pact.is_empty() or s.tick >= pact.until or pact.uses >= LIMIT or s.tick < pact.next:
		return
	var rule: Dictionary = pact.rule
	if not valid(content,rule):
		return
	var w: PackedStringArray = rule.watch.split(".")
	var g: PackedStringArray = rule.give.split(".")
	var stock := Economy.stock(s,content,w[0],w[1])
	if Economy.is_ill(s,g[0]) or Economy.room_for(s,content,g[2],g[1]) < 1:
		return
	if (stock >= rule.threshold if rule.when == "below" else stock <= rule.threshold) or Economy.stock(s,content,g[0],g[1]) <= rule.reserve:
		if rule.when == "above" and w[0] == g[0] and w[1] == g[1]:
			_remember_delay(s,content,g,stock,maxi(rule.threshold,rule.reserve))
		return
	if not Economy.take(s,content,g[0],g[1],1):
		return
	Economy.put(s,content,g[2],g[1],1)
	pact.uses += 1
	pact.next = s.tick+4
	var line := "Under the village pact, %s shared one %s with %s." % [content.npc_name(g[0]),content.items.items[g[1]].name,content.npc_name(g[2])]
	s.add_event("pact_delivery",g[0],g[2],"",pact.seq,{"text":line,"item":g[1],"observed":stock,"quantity":1})


## Nur eine gerade erfolgte, ausschlaggebende Entnahme aus dem eigenen
## Lager merken. Nach Wiederauffüllung oder bei Krankheit keine Zuschreibung.
static func _remember_delay(s: WorldState, content: WorldContent, g: PackedStringArray, stock: int, limit: int) -> void:
	for i in range(s.events.size()-1,s.pact.seq,-1):
		var ev: Dictionary = s.events[i]
		if ev.tick != s.tick-1:
			return
		if ev.type != "trade" or ev.target != g[0] or ev.data.item != g[1]:
			continue
		if ev.data.deal != "buy" or ev.data.get("remaining",-1) != stock or stock+ev.data.quantity <= limit:
			return
		var text := "%s postponed a delivery of %s to %s after a sale." % [content.npc_name(g[0]),g[1],content.npc_name(g[2])]
		var seq := s.add_event("pact_delay",g[0],g[2],"",i,{"text":text,"pact":s.pact.seq,"item":g[1]})
		s.facts[ev.actor+":delay:"+g[0]] = seq
		return
