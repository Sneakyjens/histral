extends Node
## Nach Neuigkeiten kann der Rat eine neue Regel erfinden. Erfolgreiche
## Absprachen liefern selbst wieder einen Anlass für die nächste Beratung.
const Pacts := preload("res://scripts/world/village_pacts.gd")
var _last: WorldState
var _tick := -1


func _ready() -> void:
	World.changed.connect(_consider)


func _consider() -> void:
	var s := World.state
	if not Net.is_authority() or AI.text is MockTextGen or AI.loading > 0 or (s == _last and _tick == s.tick):
		return
	_last = s
	_tick = s.tick
	if s.tick < s.pact.get("until",0):
		return
	var previous := int(s.facts.get("council:seen",-1))
	for i in range(s.events.size()-1,previous,-1):
		var event: Dictionary = s.events[i]
		if event.tick >= s.tick or (event.type not in ["neighbour_help","land_change","pact_delivery"] and event.type not in Pacts.ACTIONS):
			continue
		if event.type == "draw_water" and event.data.witnesses.is_empty():
			continue
		if Pacts.routes(s,World.content).is_empty():
			return
		s.facts["council:seen"] = i
		World.save()
		var started := s.tick
		var result := await AI.text.generate(Pacts.request(s,World.content,i))
		if is_inside_tree() and s == World.state and s.tick == started and result.ok and Net.is_authority():
			World.adopt_pact(result.data,i)
		return
