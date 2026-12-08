extends Node
## Autoload "World": hält Inhalt und Zustand, lässt die Zeit vergehen.
## Alle Änderungen laufen über WorldRules / RumorSpread.

signal changed

const PLAYER_ID := "p1"

var content: WorldContent
var state := WorldState.new()
var extractor_mode := "llm"  # "llm" oder "rules" (Tests)

var _clock := Timer.new()


func _ready() -> void:
	content = WorldContent.load_default()
	extractor_mode = str(content.rules.get("extractor", "llm"))
	reset()
	add_child(_clock)
	_clock.timeout.connect(advance)
	_clock.start(float(content.rules.get("tick_seconds", 20)))


func reset() -> void:
	state = WorldState.new()
	state.set_initial_relations(content.rules.get("relations", {}))


## Ein Takt: Gerüchte wandern einen Schritt.
func advance() -> void:
	var before := state.events.size()
	RumorSpread.tick(state, content)
	if state.events.size() > before:
		changed.emit()


## Der Spieler erzählt "npc" etwas (bereits geprüft).
func player_tells(npc: String, claim: Dictionary) -> void:
	var id := WorldRules.claim_id(state, claim["subject"], claim["predicate"], claim["negated"], PLAYER_ID)
	if WorldRules.tell(state, content, npc, PLAYER_ID, id, PLAYER_ID) >= 0:
		print("World: %s heard '%s'" % [npc, content.claim_text(state.claims[id])])
		changed.emit()


func _unhandled_input(event: InputEvent) -> void:
	# F9: Zeit vorspulen (zum Testen)
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F9:
		advance()
