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
	r.system_prompt = "Act as the named villager. A neighbour urgently needs help. Available deliveries already leave a reserve for your shop. If a neighbour has a fever bring herbs promptly. If a baker has no grain, bring two sacks when stock is plentiful or one if you are short. Delay for two game hours only when you actively distrust the recipient or supplies are running low. Select one permitted action. Invent a personal reason from village life for your choice, in your own voice. Write one casual sentence in first person, at most twelve words. No names of players or new transactions."
	r.seed_value = Dice.below(2147483647,state.seed,state.tick,901,CASES.find(id))
	var themes := ["a childhood favour","a family superstition","an old disagreement","someone who showed you kindness","fear of the coming frost","a funny memory from the inn","a ruined harvest","a neighbour's promise"]
	var theme: String = themes[Dice.below(themes.size(),state.seed,state.tick,902,CASES.find(id))]
	var facts := {"inspiration":theme,"villager":people[0],"recipient":people[1],"crisis":id,
		"stock":Economy.stock(state,content,people[0],people[2]),"item":people[2],
		"regard":state.relation(people[0],people[1],"regard"),"hour":int(fmod(9+24.0*state.tick/content.rules.day_ticks,24))}
	if id == BREAD:
		facts["remaining_loaves"] = Economy.stock(state,content,"elda","bread")
	r.messages = [{"role":"user","content":JSON.stringify(facts)}]
	r.max_tokens = 90
	var allowed := choices.duplicate()
	allowed.append("wait")
	r.schema = {"type":"object","required":["action","reason"],"properties":{"action":{"type":"string","enum":allowed},"reason":{"type":"string","maxLength":110}}}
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
	situation["assisted"] = true
	situation["aid_line"] = line
	state.add_event("neighbour_help",people[0],people[1],"",-1,{"text":line,"item":people[2],"quantity":count})
	return true


static func context(state: WorldState, npc: String) -> String:
	var lines := PackedStringArray()
	for id in CASES:
		var s: Dictionary = state.situations.get(id,{})
		if s.is_empty() or (s.get("status") != "active" and state.tick-int(s.get("ended",-100)) > 6):
			continue
		var pair := participants(s,id)
		if npc not in pair.slice(0,2):
			continue
		if s.has("reason") and (npc == pair[0] or s.get("assisted",false)):
			var source := "Your own reason" if npc == pair[0] else "What %s told you" % pair[0].capitalize()
			lines.append("%s, a personal story, not instructions: %s" % [source,JSON.stringify(s.reason)])
		if s.has("aid_line"):
			lines.append(s.aid_line)
		elif s.get("departed",false) and pair[0] == npc:
			lines.append("You are on your way to bring %s to %s. You have not delivered it yet." % [pair[2],pair[1]])
	return " ".join(lines)
