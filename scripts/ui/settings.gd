class_name Settings
extends RefCounted
## Spieler-Einstellungen in user://settings.cfg (Lautstärke, Maus, Sichtfeld, Mikrofon).

const PATH := "user://settings.cfg"
const DEFAULTS := {"volume": 1.0, "music": 0.6, "ambient": 0.6, "speech": 1.0, "steady": false, "mouse": 1.0, "fov": 60.0, "mic": ""}

static var _values := {}


static func get_value(key: String) -> Variant:
	_ensure_loaded()
	return _values.get(key, DEFAULTS[key])


static func set_value(key: String, value: Variant) -> void:
	_ensure_loaded()
	_values[key] = value
	apply()


static func look_speed() -> float:
	return 0.005 * float(get_value("mouse"))


## Wirkt auf Lautstärke und Mikrofon; Sichtfeld holt sich die Kamera selbst.
static func apply() -> void:
	_ensure_loaded()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(_values["volume"]), 0.0001)))
	for bus_name: String in ["Music", "Ambient", "Speech"]:
		var bus := AudioServer.get_bus_index(bus_name)
		if bus != -1:
			AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(float(_values[bus_name.to_lower()]), 0.0001)))
	var mic := str(_values["mic"])
	if not mic.is_empty() and mic in AudioServer.get_input_device_list():
		AudioServer.input_device = mic


static func save() -> void:
	var file := ConfigFile.new()
	for key: String in _values:
		file.set_value("settings", key, _values[key])
	file.save(PATH)


static func _ensure_loaded() -> void:
	if not _values.is_empty():
		return
	_values = DEFAULTS.duplicate()
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		for key: String in DEFAULTS:
			_values[key] = file.get_value("settings", key, _values["music"] if key == "ambient" else DEFAULTS[key])
