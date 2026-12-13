extends Node
## Autoload "AI": liest config/ai.cfg und hält den aktuell eingesteckten Adapter.

const CONFIG_PATH := "res://config/ai.cfg"
const USER_CONFIG_PATH := "user://ai.cfg"

var text: TextGen
var speech: SpeechToText
var voice: TextToSpeech

## Modelle, die noch laden (für die Anzeige im Spiel).
var loading: int:
	get:
		# Ausgetauschte Adapter zählen nicht mehr mit
		return _warming.filter(func(adapter: Variant) -> bool: return is_instance_valid(adapter)).size()
var _warming: Array = []
var _warm_now := true
var _warmed := false
var unavailable: Array[String] = []
const MENU_SCENE := "res://scenes/menu.tscn"
var preview := false

var _config := ConfigFile.new()


func _ready() -> void:
	for arg in OS.get_cmdline_args():
		if arg.get_file().begins_with("screenshot") and arg.ends_with(".tscn"):
			preview = true
	_load_config()
	# Koop-Client (join=...): die KI läuft beim Host, hier keine Modelle laden
	var client_only := false
	# Startet das Spiel im Menü, laden die Modelle erst, wenn feststeht, dass dieser PC die KI hostet
	_warm_now = str(ProjectSettings.get_setting("application/run/main_scene", "")) != MENU_SCENE
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("join="):
			client_only = true
			_warm_now = false
	var adapter := str(get_setting("text_gen", "adapter", "mock"))
	# Ohne Fenster (Tests, automatische Prüfung) nie das echte Modell wecken.
	# Tests, die Ollama brauchen, rufen set_adapter("ollama") ausdrücklich auf.
	if DisplayServer.get_name() == "headless" or client_only or preview:
		adapter = "mock"
	set_adapter(adapter)
	if _warm_now:
		_warm(text)
	var stt_adapter := str(get_setting("stt", "adapter", "mock"))
	if DisplayServer.get_name() == "headless" or client_only or preview:
		stt_adapter = "mock"
	set_stt_adapter(stt_adapter)
	if _warm_now:
		_warm(speech)
	var tts_adapter := str(get_setting("tts", "adapter", "mock"))
	if DisplayServer.get_name() == "headless" or client_only or preview:
		tts_adapter = "mock"
	set_tts_adapter(tts_adapter)
	if _warm_now:
		_warm(voice)


## Tauscht den Adapter der Sprachausgabe.
func set_tts_adapter(kind: String) -> void:
	if voice != null:
		remove_child(voice)
		voice.queue_free()
	match kind:
		"pocket_tts":
			var pocket := PocketTts.new()
			pocket.server_exe = str(get_setting("tts", "server_exe", ""))
			pocket.cache_dir = str(get_setting("tts", "cache_dir", ""))
			pocket.port = int(get_setting("tts", "port", pocket.port))
			pocket.timeout_sec = float(get_setting("tts", "timeout_sec", pocket.timeout_sec))
			if _config.has_section("tts.voices"):
				for key in _config.get_section_keys("tts.voices"):
					pocket.voices[key] = str(_config.get_value("tts.voices", key))
			voice = pocket
		_:
			voice = MockTts.new()
	add_child(voice)


## Lädt ein Modell im Hintergrund und zählt mit.
func _warm(adapter: Node) -> void:
	_warming.append(adapter)
	await adapter.warm_up()
	if is_instance_valid(adapter) and adapter.has_method("is_available") and not await adapter.is_available():
		var label := "Dialogue" if adapter == text else ("Microphone recognition" if adapter == speech else "Voices")
		unavailable.append(label)
	_warming.erase(adapter)


## Tauscht den Adapter der Spracherkennung.
func set_stt_adapter(kind: String) -> void:
	if speech != null:
		remove_child(speech)
		speech.queue_free()
	match kind:
		"whisper_server":
			var whisper := WhisperServerStt.new()
			whisper.server_exe = str(get_setting("stt", "server_exe", ""))
			whisper.model_path = str(get_setting("stt", "model", ""))
			whisper.port = int(get_setting("stt", "port", whisper.port))
			whisper.timeout_sec = float(get_setting("stt", "timeout_sec", whisper.timeout_sec))
			whisper.warmup_timeout_sec = float(get_setting("stt", "warmup_timeout_sec", whisper.warmup_timeout_sec))
			whisper.use_hints = bool(get_setting("stt", "use_hints", whisper.use_hints))
			speech = whisper
		_:
			speech = MockStt.new()
	add_child(speech)


## Tauscht den Adapter. Die Spiellogik merkt davon nichts.
func set_adapter(kind: String) -> void:
	if text != null:
		remove_child(text)
		text.queue_free()
	match kind:
		"ollama":
			var ollama := OllamaTextGen.new()
			ollama.base_url = str(get_setting("text_gen", "base_url", ollama.base_url))
			ollama.timeout_sec = float(get_setting("text_gen", "timeout_sec", ollama.timeout_sec))
			ollama.warmup_timeout_sec = float(get_setting("text_gen", "warmup_timeout_sec", ollama.warmup_timeout_sec))
			ollama.keep_alive = str(get_setting("text_gen", "keep_alive", ollama.keep_alive))
			ollama.roles = _collect_roles()
			text = ollama
		_:
			text = MockTextGen.new()
	add_child(text)


func get_setting(section: String, key: String, default: Variant) -> Variant:
	return _config.get_value(section, key, default)


func _load_config() -> void:
	if _config.load(CONFIG_PATH) != OK:
		push_warning("AI: %s not found, using defaults" % CONFIG_PATH)
	if FileAccess.file_exists(USER_CONFIG_PATH):
		var user_config := ConfigFile.new()
		if user_config.load(USER_CONFIG_PATH) == OK:
			for section in user_config.get_sections():
				for key in user_config.get_section_keys(section):
					_config.set_value(section, key, user_config.get_value(section, key))


## Alle Abschnitte "role.xyz" als Dictionary {xyz: {Einstellung: Wert}}.
func _collect_roles() -> Dictionary:
	var roles := {}
	for section in _config.get_sections():
		if not section.begins_with("role."):
			continue
		var settings := {}
		for key in _config.get_section_keys(section):
			settings[key] = _config.get_value(section, key)
		roles[section.trim_prefix("role.")] = settings
	return roles


## Modelle laden (einmal). Das Menü ruft das erst für Solo/Host auf, Clients brauchen keine.
func warm_up_all() -> void:
	if _warmed or DisplayServer.get_name() == "headless":
		return
	_warmed = true
	_warm(text)
	_warm(speech)
	_warm(voice)
