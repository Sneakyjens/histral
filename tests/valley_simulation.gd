extends Node
## Zwei Durchläufe pro Welt. Keine KI, keine realen Spieler und kein Speichern.
const WORLDS := 100
const TICKS := 30


func _new_world(key: int) -> WorldState:
	var state := WorldState.new()
	state.seed = key
	state.set_initial_relations(World.content.rules.relations)
	Ecology.ensure(state, int(World.content.rules.day_ticks))
	WorldEvents.opening(state, World.content)
	return state


func _ready() -> void:
	World.set_in_menu(true)
	var first := {}
	var totals := {}
	var delays: Array[int] = []
	var c := World.content
	for key in range(1, WORLDS + 1):
		var state := _new_world(key)
		for tick in TICKS:
			RumorSpread.tick(state, c)
		var opening := "none"
		for event: Dictionary in state.events:
			if event.type == "situation" and event.data.phase == "news_started":
				opening = event.data.id
				break
		first[opening] = first.get(opening, 0) + 1
		for id: String in state.situations:
			totals[id] = totals.get(id, 0) + 1

		state = _new_world(key)
		var claim := WorldRules.claim_id(state, "bram", "cheats_customers", false, "p1")
		WorldRules.tell(state, c, "mira", "p1", claim, "p1")
		for tick in range(1, TICKS + 1):
			RumorSpread.tick(state, c)
			if NpcView.mood(state, c, "bram", "p1") == "hostile":
				delays.append(tick * int(c.rules.tick_seconds))
				break
	delays.sort()
	print("First situations: ", first, "   worlds with each: ", totals)
	print("Bram hostile: ", delays.size(), "/", WORLDS)
	if not delays.is_empty():
		print("Delay (seconds), median: ", (delays[(delays.size() - 1) / 2] + delays[delays.size() / 2]) / 2.0, "   max: ", delays.back())
	get_tree().quit()
