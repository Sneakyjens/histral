class_name ServerArgs
extends RefCounted
## Startoptionen des eigenen Servers. Ein Aufruf ohne "server" ist das normale Spiel.
##   godot --headless --path . -- server port=7777 max=16 world=valley
## ai=off lässt die Modelle aus, zum Beispiel für Tests.

static var forced := false  # Tests im selben Prozess


static func active() -> bool:
	return forced or OS.get_cmdline_user_args().has("server")


## Verknüpfung zum Mitspielen: "-- name=Tom host" oder "-- name=Anna join=100.1.2.3"
static func goes_online() -> bool:
	return Array(OS.get_cmdline_user_args()).any(func(arg: String) -> bool: return arg == "host" or arg.begins_with("join="))


static func value(key: String, default: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(key + "="):
			return arg.trim_prefix(key + "=")
	return default


static func world_path() -> String:
	var world := value("world", "valley")
	return "user://server/%s.json" % (world if world.is_valid_identifier() else "valley")
