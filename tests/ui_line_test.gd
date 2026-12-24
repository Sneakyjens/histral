extends Node
## Durchgängige Oberfläche: Farben und Schriftgrößen kommen nur aus UiTheme, Tasten nur als [E] in KeyLine.
## godot --headless --path . --quit-after 300 res://tests/ui_line_test.tscn

const FILES := ["scripts/menu.gd", "scripts/dialogue_box.gd", "scripts/chronicle_panel.gd", "scripts/main3d.gd", "scripts/combat/combat_controller.gd", "scripts/combat/revive_prompt.gd"]
## Bilder statt Bedienfläche: hier dürfen eigene Farben stehen
const PICTURES := ["ui_theme.gd", "round_sign.gd", "valley_map.gd"]

var _failures := 0


func _check(label: String, condition: bool) -> void:
	print(("PASS  " if condition else "FAIL  ") + label)
	if not condition:
		_failures += 1


func _ready() -> void:
	var files := PackedStringArray(FILES)
	for file in DirAccess.get_files_at("res://scripts/ui"):
		if file.ends_with(".gd") and file not in PICTURES:
			files.append("scripts/ui/" + file)
	var color := RegEx.create_from_string("Color\\(\\s*[\"0-9]|Color\\.(BLACK|RED|GOLD|YELLOW)")
	var size := RegEx.create_from_string("font_size\",\\s*[0-9]|HudLabel\\.new\\([0-9]")
	var key := RegEx.create_from_string("\"[A-Z]   |\\([A-Z]\\)\"|·  [A-Z]\"")
	for file in files:
		var code := FileAccess.get_file_as_string("res://" + file)
		_check("%s: colours from the theme" % file, color.search(code) == null)
		_check("%s: sizes from the theme" % file, size.search(code) == null)
		_check("%s: keys are shown as caps" % file, key.search(code) == null)
	var line := KeyLine.new()
	line.text = "Press [E] or [Esc], not [x]"
	add_child(line)
	var caps := 0
	for part: Array in line._rows[0][1]:
		caps += int(part[3])
	_check("known keys become caps, other brackets stay text", caps == 2)
	line.max_width = 80
	line._lay_out()
	_check("long lines wrap", line._rows.size() > 1 and line._rows.all(func(row: Array) -> bool: return row[0] <= 80))
	for item: String in World.content.items.items:
		_check("%s has its own picture" % item, FileAccess.get_file_as_string("res://scripts/ui/round_sign.gd").contains("\"%s\"" % item))
	for npc: String in ["mira", "elda", "bram", "hazel", "tess"]:
		_check("%s has a sign" % npc, RoundSign.mentioned("Ask %s about it" % World.content.npc_name(npc)) == npc)
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)
