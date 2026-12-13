extends Node
## Raumfunde überstehen Speichern und Laden (ohne Fenster, ohne Datei, ohne Modell):
##   godot --headless --path . --quit-after 300 res://tests/room_memory_test.tscn

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _work_events(state: WorldState, station: String, who: String) -> int:
	var count := 0
	for event: Dictionary in state.events:
		if event["type"] == "work" and event["actor"] == who and event["target"] == station:
			count += 1
	return count


func _occurrences(text: String, needle: String) -> int:
	return text.count(needle)


func _ready() -> void:
	World.save_enabled = false
	World.reset()
	var state := World.state
	var events_before := state.events.size()
	var claims_before := state.claims.size()
	var first := World.apply("p1", {"cmd": "work", "station": "Mill"})
	var after_first := state.events.size()
	var second := World.apply("p1", {"cmd": "work", "station": "Mill"})
	_check("mill: first reading works", bool(first.get("ok", false)))
	_check("mill: second reading works too", bool(second.get("ok", false)))
	_check("mill: exactly one extra work event", state.events.size() == events_before + 1 and after_first == events_before + 1 and _work_events(state, "Mill", "p1") == 1)
	_check("mill: p1 has the ledger fact", bool(state.facts.get("p1:ledger", false)))
	_check("mill: p2 has no ledger fact", not state.facts.has("p2:ledger"))
	_check("mill: no claim was created", state.claims.size() == claims_before)
	var herbs_before := TradeRules.count(state, World.content, "p1", "herbs")
	var herb_use := World.apply("p1", {"cmd": "work", "station": "Herbs"})
	var herbs_after := TradeRules.count(state, World.content, "p1", "herbs")
	var herb_tick := int(state.facts.get("p1:herb_tick", -1))
	_check("herbs: first use works and adds one bundle", bool(herb_use.get("ok", false)) and herbs_after == herbs_before + 1)
	_check("herbs: tick was recorded", herb_tick == state.tick)
	# Rundlauf über JSON wie beim Speichern
	var parsed: Variant = JSON.parse_string(JSON.stringify(state.to_dict()))
	_check("save: state serialises to a dictionary", parsed is Dictionary)
	var copy := WorldState.from_dict(parsed as Dictionary)
	_check("load: p1 ledger fact survives", bool(copy.facts.get("p1:ledger", false)))
	_check("load: p2 ledger fact still missing", not copy.facts.has("p2:ledger"))
	_check("load: herb count equal before and after", TradeRules.count(copy, World.content, "p1", "herbs") == herbs_after)
	_check("load: herb tick equal numerically", int(copy.facts.get("p1:herb_tick", -2)) == herb_tick)
	_check("load: tick equal numerically", int(copy.tick) == int(state.tick))
	_check("load: event count equal", copy.events.size() == state.events.size())
	_check("load: work events still counted once", _work_events(copy, "Mill", "p1") == 1)
	_check("load: still no claim", copy.claims.size() == claims_before)
	var p1_text := "\n".join(Chronicle.render(copy, World.content, "p1"))
	var p2_text := "\n".join(Chronicle.render(copy, World.content, "p2"))
	_check("chronicle: ledger text exactly once for p1", _occurrences(p1_text, World.LEDGER) == 1)
	_check("chronicle: ledger text never for p2", _occurrences(p2_text, World.LEDGER) == 0)
	_check("chronicle: ledger stays neutral without the scales (no mill-scales line)", not p1_text.contains("At the mill"))
	# Kräuter-Frist gilt auch nach dem Laden
	var again_after_load := _again_blocked(copy)
	_check("load: herb cooldown still blocks a second pickup the same day", again_after_load)
	var legacy := state.to_dict()
	legacy.erase("facts")
	var restored := WorldState.from_dict(legacy)
	_check("older world has no phantom ledger",not "\n".join(Chronicle.render(restored,World.content,"p1")).contains(World.LEDGER))
	_check("older world permits a first herb pickup",not _again_blocked(restored))
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## Prüft die Frist an der geladenen Kopie, ohne die echte Welt anzufassen
func _again_blocked(copy: WorldState) -> bool:
	var live := World.state
	World.state = copy
	var result := World.apply("p1", {"cmd": "work", "station": "Herbs"})
	World.state = live
	return not bool(result.get("ok", true))
