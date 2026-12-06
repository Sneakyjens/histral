class_name NpcReplyValidator
extends RefCounted
## Spielregeln für NPC-Antworten. Kennt keine Modelle.
## KI schlägt vor, Regeln entscheiden: nur was hier durchkommt, ändert den Weltzustand.

const MAX_WORDS := 60
const MAX_NAME_LENGTH := 20
## Wörter, die nach einer Vorstellung vorkommen können, aber keine Namen sind
const NOT_NAMES: Array[String] = [
	"the", "a", "an", "not", "just", "here", "there", "very", "so", "going",
	"looking", "sorry", "fine", "good", "tired", "new", "lost", "afraid",
	"hungry", "back", "ready", "sure", "also", "only",
]
## Vorstellungsformeln (gerade und geschweifte Apostrophe)
const INTRO := "(?:i['’]m|i am|my name is|my name['’]s|call me|name['’]s)"


## Gibt {"ok", "say", "actions", "problems"} zurück. ok=false nur, wenn der
## gesprochene Text unbrauchbar ist; ungültige Aktionen werden still verworfen.
static func validate(reply: Dictionary, player_message: String) -> Dictionary:
	var problems: Array[String] = []
	var say := str(reply.get("say", "")).strip_edges()
	if say.is_empty():
		return {"ok": false, "say": "", "actions": [], "problems": ["say is empty"]}
	var word_count := say.split(" ", false).size()
	if word_count > MAX_WORDS:
		return {"ok": false, "say": say, "actions": [], "problems": ["say has %d words (max %d)" % [word_count, MAX_WORDS]]}

	var accepted: Array = []
	var actions: Variant = reply.get("actions", [])
	if actions is Array:
		for action in actions:
			if not action is Dictionary:
				problems.append("action is not an object")
				continue
			var action_type := str(action.get("type", ""))
			match action_type:
				"remember_player_name":
					var name_value := str(action.get("value", "")).strip_edges()
					var problem := _check_name(name_value, player_message)
					if not problem.is_empty():
						problems.append("remember_player_name '%s' rejected: %s" % [name_value, problem])
					elif _has_action(accepted, action_type):
						problems.append("duplicate remember_player_name")
					else:
						accepted.append({"type": action_type, "value": name_value})
				_:
					problems.append("unknown action '%s'" % action_type)
	return {"ok": true, "say": say, "actions": accepted, "problems": problems}


static func _check_name(candidate: String, player_message: String) -> String:
	if candidate.is_empty() or candidate.length() > MAX_NAME_LENGTH:
		return "empty or longer than %d" % MAX_NAME_LENGTH
	var allowed := RegEx.new()
	allowed.compile("^[A-Za-z][A-Za-z\\- ]*$")
	if allowed.search(candidate) == null:
		return "only letters, hyphen and space allowed"
	if candidate.to_lower() in NOT_NAMES:
		return "not a name"
	# Der Name muss direkt nach einer Vorstellung in der Spielernachricht stehen
	var introduced := RegEx.new()
	introduced.compile("(?i)\\b" + INTRO + "\\s+" + candidate + "\\b")
	if introduced.search(player_message) == null:
		return "player did not introduce themselves with this name"
	return ""


static func _has_action(actions: Array, action_type: String) -> bool:
	for action in actions:
		if action["type"] == action_type:
			return true
	return false
