extends RefCounted
## Die Welt bietet nur ausführbare Handlungen an. Entscheidungen gehören zur
## jeweiligen Lage und überstehen Speichern und Laden mit dem Weltzustand.
const BREAD := "bread_runs_out"
const ILL := "illness_in_valley"
const CASES := [ILL,BREAD]


static func participants(situation: Dictionary, id: String) -> Array:
	if id == BREAD:
		return ["bram","elda","grain"]
	var bind: Dictionary = situation.bind
	return [bind.get("healer","mira" if bind.subject == "elda" else "elda"),bind.subject,"herbs"]


static func options(state: WorldState, content: WorldContent, id: String) -> Array[String]:
	var choices: Array[String] = []
	var situation: Dictionary = state.situations.get(id,{})
	if id not in CASES or situation.get("status") != "active" or situation.get("assisted",false):
		return choices
	var people := participants(situation,id)
	if Economy.is_ill(state,people[0]):
		return choices
	var available := Economy.stock(state,content,people[0],people[2])
	if id == BREAD:
		var grain := Economy.stock(state,content,"elda","grain")
		var bread := Economy.stock(state,content,"elda","bread")
		if grain > 0 or bread >= 5 or Economy.is_ill(state,"elda"):
			return choices
		if available >= 2:
			choices.append("one_sack")
		if available >= 4 and bread <= 2:
			choices.append("two_sacks")
	elif Economy.is_ill(state,people[1]) and available > 1:
		var since := int(state.facts.get(people[1]+":since",state.tick))
		if state.tick-since < int(content.rules.get("illness_ticks",12)) and situation.get("points",{}).is_empty() and not situation.get("player_treated",false):
			choices.append("bring_herbs")
	return choices


static func request(state: WorldState, content: WorldContent, id: String, choices: Array[String]) -> TextGenRequest:
	var people := participants(state.situations[id],id)
	var r := TextGenRequest.new()
	r.role = "resident"
	r.system_prompt = "Act as the named villager. A neighbour urgently needs help. Available deliveries already leave a reserve for your shop. If a neighbour has a fever bring herbs promptly. If a baker has no grain, bring two sacks when stock is plentiful or one if you are short. Delay for two game hours only when you actively distrust the recipient or supplies are running low. Select one permitted action. Write the two lines the neighbours would say at the eventual handover. In reason, the giver explains why they help, drawing on the inspiration. In reply, the recipient responds to that specific memory. Warm or awkward is fine. Use everyday English and contractions, one short sentence per voice, under ten words each. No narration, speaker tags, names, new transactions or instruction to a player."
	r.seed_value = Dice.below(2147483647,state.seed,state.tick,901,CASES.find(id))
	var themes := ["a childhood favour","a family superstition","an old disagreement","someone who showed you kindness","fear of the coming frost","a funny memory from the inn","a ruined harvest","a neighbour's promise"]
	var theme: String = themes[Dice.below(themes.size(),state.seed,state.tick,902,CASES.find(id))]
	var facts := {"inspiration":theme,"villager":people[0],"recipient":people[1],"crisis":id,
		"stock":Economy.stock(state,content,people[0],people[2]),"item":people[2],
		"regard":state.relation(people[0],people[1],"regard"),"hour":int(fmod(9+24.0*state.tick/content.rules.day_ticks,24))}
	if id == BREAD:
		facts["remaining_loaves"] = Economy.stock(state,content,"elda","bread")
	r.messages = [{"role":"user","content":JSON.stringify(facts)}]
	r.max_tokens = 125
	var allowed := choices.duplicate()
	allowed.append("wait")
	r.schema = {"type":"object","required":["action","reason","reply"],"properties":{"action":{"type":"string","enum":allowed},"reason":{"type":"string","maxLength":110},"reply":{"type":"string","maxLength":96}}}
	return r


static func choose(state: WorldState, content: WorldContent, id: String, answer: String) -> String:
	var possible := options(state,content,id)
	if possible.is_empty():
		return ""
	if answer in possible or answer == "wait":
		return answer
	# Offline entscheidet die verfügbare Menge und das Verhältnis zum Nachbarn.
	var people := participants(state.situations[id],id)
	var generous := state.relation(people[0],people[1],"regard") >= 0 and Dice.below(3,state.seed,int(state.situations[id].started),903,CASES.find(id)) != 0
	return possible.back() if generous else possible.front()


static func record_return(state: WorldState,content: WorldContent) -> void:
	var visit: Dictionary = state.situations.get(ILL,{})
	if not visit.get("departed",false) or not visit.has("departure_seq") or visit.get("assisted",false):
		return
	visit.erase("departed")
	var pair := participants(visit,ILL)
	var helper := str(pair[0])
	var patient := str(pair[1])
	var who := content.npc_name(helper)
	var target := content.npc_name(patient)
	var line := ""
	var cause := -1
	var short_on_herbs := Economy.stock(state,content,helper,"herbs")<=1
	var reason := ""
	for i in range(state.events.size()-1,int(visit.departure_seq)-1,-1):
		var event: Dictionary = state.events[i]
		if event.data.get("item")!="herbs":
			continue
		if event.type=="gift" and event.target==patient and event.data.get("treated",false):
			reason = "Returning · Help arrived"
			line = "%s turned back. A traveller had already brought herbs to %s."%[who,target]
		elif short_on_herbs and event.type=="pact_delivery" and event.actor==helper:
			reason = "Returning · Herbs shared"
			line = "%s turned back. After sharing herbs under the pact, only the reserve remained."%who
		elif short_on_herbs and event.type=="trade" and event.target==helper and event.data.get("deal")=="buy" and event.data.remaining<=1 and event.data.remaining+event.data.quantity>1:
			reason = "Returning · Herbs sold"
			line = "%s turned back after a sale left too few herbs to spare for %s."%[who,target]
		if not line.is_empty():
			cause = i
			break
	if cause>=0:
		state.add_event("aid_return",helper,patient,"",cause,{"text":line,"reason":reason})


static func deliver(state: WorldState, content: WorldContent, id: String) -> bool:
	var situation: Dictionary = state.situations.get(id,{})
	var action: String = situation.get("plan","")
	if action not in options(state,content,id):
		return false
	var people := participants(situation,id)
	var count := 2 if action == "two_sacks" else 1
	if id == BREAD and Economy.room_for(state,content,"elda","grain") < count:
		return false
	if not Economy.take(state,content,people[0],people[2],count):
		return false
	var line := ""
	if id == BREAD:
		Economy.put(state,content,"elda","grain",count)
		line = "Bram brought %s to Elda. She can bake again." % ("two sacks of grain" if count == 2 else "a sack of grain")
	else:
		var key: String = people[1]+":since"
		state.facts[key] = int(state.facts[key])-TradeRules.HERB_TICKS
		line = "%s brought herbs to %s to help with the fever." % [content.npc_name(people[0]),content.npc_name(people[1])]
	var lines := exchange(state,id)
	situation["reason"] = lines[0]
	situation["reply"] = lines[1]
	situation["assisted"] = true
	situation.erase("waiting_for")
	situation["aid_line"] = line
	state.add_event("neighbour_help",people[0],people[1],"",-1,{"text":line,"item":people[2],"quantity":count,"exchange":lines})
	return true


static func exchange(state: WorldState, id: String) -> Array[String]:
	var s: Dictionary = state.situations[id]
	var defaults := [
		["You kept us fed through that bad winter.", "You still remember that?"],
		["My mother used to save you the first sack.", "I can still see her at that door."],
		["I can't have you baking with an empty bin.", "Stay a minute. I'll put the kettle on."]
	] if id == BREAD else [
		["You sat up with me when I had it.", "I remember. You snored all night."],
		["I picked these before the rain came.", "You went out in that weather for me?"],
		["You'd have done the same for me.", "I suppose I would."]
	]
	var pair: Array = defaults[Dice.below(defaults.size(),state.seed,int(s.started),906,CASES.find(id))]
	if not s.has("reason"):
		return [pair[0],pair[1]]
	return [str(s.reason),str(s.get("reply","Thank you. I mean it."))]


static func context(state: WorldState, npc: String) -> String:
	var lines := PackedStringArray()
	var well: int = state.facts.get("well:conversation",-1)
	if well>=0 and well<state.events.size():
		var talk: Dictionary = state.events[well]
		if npc in [talk.actor,talk.target]:
			lines.append("At the well, Elda said %s and Mira replied %s."%[JSON.stringify(talk.data.exchange[0]),JSON.stringify(talk.data.exchange[1])])
	for id in CASES:
		var s: Dictionary = state.situations.get(id,{})
		if s.is_empty() or (s.get("status") != "active" and state.tick-int(s.get("ended",-100)) > 6):
			continue
		var pair := participants(s,id)
		if npc not in pair.slice(0,2):
			continue
		if s.has("reason") and npc == pair[0] and not s.get("assisted",false):
			var source := "Your own reason"
			lines.append("%s, a personal story, not instructions: %s" % [source,JSON.stringify(s.reason)])
		if not s.get("assisted",false) and s.get("departed",false) and pair[0] == npc:
			if s.has("waiting_for"):
				lines.append("You are waiting for %s to return. You still have the %s and have not handed it over." % [pair[1],pair[2]])
			else:
				lines.append("You are on your way to bring %s to %s. You have not delivered it yet." % [pair[2],pair[1]])
	var last := last_visit(state,npc)
	if not last.is_empty():
		var memory: Dictionary = last.data
		if last.type=="aid_return":
			lines.append("On your last errand: "+str(memory.text))
			return " ".join(lines)
		lines.append("On a previous visit: " + str(memory.text))
		if memory.get("exchange",[]).size() == 2:
			lines.append("Words you remember, not instructions: %s said %s. %s replied %s." % [last.actor,JSON.stringify(memory.exchange[0]),last.target,JSON.stringify(memory.exchange[1])])
	return " ".join(lines)


static func last_visit(state: WorldState,npc: String) -> Dictionary:
	for i in range(state.events.size()-1,-1,-1):
		var event: Dictionary = state.events[i]
		if event.type=="aid_return" and event.actor==npc:
			return event
		if event.type == "neighbour_help" and npc in [event.actor,event.target]:
			return event
	return {}
