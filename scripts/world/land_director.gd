extends Node
## Ein Versuch pro Zeitfenster. Eine späte Antwort darf keine zweite Änderung auslösen.
const Land := preload("res://scripts/world/land_changes.gd")
var _pending: WorldState
var _remaining := 0.0
var _sites := []


func _ready() -> void:
	World.changed.connect(_consider)


func _consider() -> void:
	var s := World.state
	if not Net.is_authority() or s.landforms.size() >= Land.SITES.size() or s.facts.get("terrain:last",-1) == s.tick:
		return
	var duration := int(World.content.rules.day_ticks)
	var day := s.tick / duration
	if s.tick % duration != 6 + Dice.below(5,s.seed,day,922,0):
		return
	if not Dice.chance(45 if day == 0 else 12,s.seed,day,922,1):
		return
	s.facts["terrain:last"] = s.tick
	World.save()
	_sites = Land.SITES.keys().filter(func(site: String) -> bool: return not s.landforms.has(site))
	_pending = s
	_remaining = 6.0
	if AI.text is MockTextGen or AI.loading > 0:
		_finish({})
		return
	var tick := s.tick
	var result := await AI.text.generate(Land.request(s,_sites))
	if is_inside_tree() and s == _pending and tick == s.tick:
		_finish(result.data if result.ok else {})


func _process(delta: float) -> void:
	if _pending != null:
		_remaining -= delta
		if _remaining <= 0:
			_finish({})


func _finish(plan: Dictionary) -> void:
	var s := _pending
	_pending = null
	if s != World.state or not Net.is_authority():
		return
	if not Land.valid(plan) or plan.site not in _sites:
		plan = Land.fallback(s,_sites)
	World.reshape(plan)
