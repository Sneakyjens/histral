class_name PlaytestAnalysis
extends RefCounted
## Wertet ein Spielprotokoll (PlayLog) aus. Liest nur, ändert nichts.

const GREETING := "Hello."  # automatische erste Zeile, kein Satz des Spielers


static func analyze(text: String) -> Dictionary:
	var result := {
		"duration_min": 0.0, "first_message_min": -1.0, "first_rumor_min": -1.0,
		"messages": 0, "typed": 0, "voice": 0, "fallbacks": 0,
		"rumors": [], "missed": [], "relations": [], "barks": [], "chronicle_min": [],
	}
	var start := -1
	var last_said := {}  # npc -> letzter Satz des Spielers
	for raw in text.split("\n", false):
		var parts := raw.strip_edges(false, true).split("  ", true, 1)
		if parts.size() < 2:
			continue
		var clock := parts[0].split(":")
		if clock.size() != 3:
			continue
		var seconds := int(clock[0]) * 3600 + int(clock[1]) * 60 + int(clock[2])
		if start < 0:
			start = seconds
		var minute := snappedf(posmod(seconds - start, 86400) / 60.0, 0.1)
		result["duration_min"] = minute
		_read_line(result, last_said, parts[1], minute)
	return result


## Reihenfolge zählt: Ereigniszeilen enthalten ebenfalls " -> ".
static func _read_line(result: Dictionary, last_said: Dictionary, line: String, minute: float) -> void:
	if line.begins_with(PlayLog.EVENT):
		if line.trim_prefix(PlayLog.EVENT).begins_with("relation_changed"):
			result["relations"].append(line.trim_prefix(PlayLog.EVENT))
	elif line.begins_with(PlayLog.BARK):
		result["barks"].append(line.trim_prefix(PlayLog.BARK))
	elif line.begins_with(PlayLog.INPUT):
		var kind := line.trim_prefix(PlayLog.INPUT)
		if result.has(kind):
			result[kind] += 1
	elif line == PlayLog.CHRONICLE:
		result["chronicle_min"].append(minute)
	else:
		_read_talk(result, last_said, line, minute)


## Zeilen eines Gesprächs: "<npc><Marke><Text>". Die Marke steht direkt nach dem Namen.
static func _read_talk(result: Dictionary, last_said: Dictionary, line: String, minute: float) -> void:
	var npc := line.get_slice(" ", 0)
	var rest := line.substr(npc.length())
	if rest.begins_with(PlayLog.RUMOR):
		if rest.trim_prefix(PlayLog.RUMOR) == PlayLog.NO_RUMOR:
			result["missed"].append(str(last_said.get(npc, "?")))
		else:
			result["rumors"].append("%s: %s" % [npc, last_said.get(npc, "?")])
			if result["first_rumor_min"] < 0:
				result["first_rumor_min"] = minute
	elif rest.begins_with(PlayLog.SAID):
		var said := rest.trim_prefix(PlayLog.SAID)
		last_said[npc] = said
		if said != GREETING:
			result["messages"] += 1
			if result["first_message_min"] < 0:
				result["first_message_min"] = minute
	elif rest.begins_with(PlayLog.REPLIED) and rest.ends_with(PlayLog.FALLBACK):
		result["fallbacks"] += 1
