class_name RumorSpread
extends RefCounted
## Ein Takt der Gerüchteküche. Entscheidet erst für alle, dann wirkt es –
## so wandert ein Gerücht pro Takt höchstens einen Schritt.


static func tick(state: WorldState, content: WorldContent) -> void:
	state.tick += 1
	WorldEvents.roll(state, content)
	Economy.tick(state, content)
	Projects.tick(state, content)
	preload("res://scripts/world/village_pacts.gd").tick(state,content)
	SituationRules.tick(state, content)
	PromiseRules.tick(state, content)
	Ecology.tick(state, int(content.rules.get("day_ticks", 36)), content)
	var plans: Array = []
	var ids: Array = content.npcs.keys()
	ids.sort()
	for npc: String in ids:
		var plan := _next_telling(state, content, npc)
		if not plan.is_empty():
			plans.append(plan)
	for plan: Dictionary in plans:
		var entry: Dictionary = state.knowledge[plan["source"]][plan["claim"]]
		WorldRules.tell(state, content, plan["target"], plan["source"], plan["claim"], entry["origin"], entry["event"])
	Road.tick(state, content)


static func _next_telling(state: WorldState, content: WorldContent, npc: String) -> Dictionary:
	var profile: Dictionary = content.npcs[npc]
	if not _feels_like_talking(state, npc, int(profile.get("gossip", 0))):
		return {}
	var known: Dictionary = state.knowledge.get(npc, {})
	for claim: String in known:
		var entry: Dictionary = known[claim]
		if int(entry["belief"]) < WorldRules.BELIEVED:
			continue
		for target: String in Road.neighbours(state, content, npc):
			if target in entry["told_to"] or state.knowledge.get(target, {}).has(claim):
				continue
			return {"source": npc, "target": target, "claim": claim}
	return {}


## Pro Takt würfelt jeder NPC mit "gossip" Prozent Wahrscheinlichkeit, ob er etwas erzählt.
## Der Würfel hängt nur an Seed, Takt und Name: reproduzierbar, aber jede Partie anders.
static func _feels_like_talking(state: WorldState, npc: String, gossip: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([state.seed, state.tick, npc])
	return rng.randi_range(0, 99) < gossip
