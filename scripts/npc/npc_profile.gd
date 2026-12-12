class_name NpcProfile
extends RefCounted
## Unveränderliche Daten eines NPCs aus data/npcs/<name>.json. Wird von allen
## Spielern geteilt; das Gespräch eines Spielers liegt in NpcSession.

var id := ""
var display_name := "???"
var color := Color(0.35, 0.5, 0.9)
var voice := "default"  # logische Stimme, Zuordnung steht in config/ai.cfg
var lines: Array[String] = []  # fester Text (NPC ohne KI)
var persona := ""
var speech_style := ""
var fallback_lines: Array[String] = []


## Lädt eine Profildatei; null bei Fehler.
static func load_file(data_path: String) -> NpcProfile:
	var file := FileAccess.open(data_path, FileAccess.READ)
	if file == null:
		push_error("NPC data not found: " + data_path)
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return null
	var profile := NpcProfile.new()
	profile.display_name = str(parsed.get("name", "???"))
	profile.id = str(parsed.get("id", profile.display_name.to_lower()))
	profile.color = Color(str(parsed.get("color", "5980e6")))
	profile.voice = str(parsed.get("voice", "default"))
	for line in parsed.get("lines", []):
		profile.lines.append(str(line))
	profile.persona = str(parsed.get("persona", ""))
	profile.speech_style = str(parsed.get("speech_style", ""))
	for line in parsed.get("fallback_lines", []):
		profile.fallback_lines.append(str(line))
	return profile


## NPCs mit persona sprechen über die KI, die anderen sagen festen Text.
func has_brain() -> bool:
	return not persona.is_empty()
