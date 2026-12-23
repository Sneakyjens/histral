class_name Chat
extends Node
## Textchat zwischen Spielern. Der Host prüft, begrenzt und verteilt; "say" hört man nur in der Nähe.
## Stummschalten gilt für den Charakter und bleibt auf dem eigenen Rechner.

signal line_added(line: Dictionary)  # {"channel", "id", "name", "text"}

const SAY_RANGE := 25.0  # Meter
const MAX_TEXT := 200
const BURST := 5.0
const PER_SECOND := 0.7
const KEEP := 60
const MUTED_PATH := "user://muted.cfg"
const HELP := "Enter: talk nearby.  /v whole valley.  /g group.  /who  /trade name  /invite name  /remove name  /leave  /mute name  /unmute name"

var lines: Array[Dictionary] = []
var _muted := {}  # Kennung -> Name
var _budget := {}  # peer_id -> [Guthaben, msec]


func _ready() -> void:
	var file := ConfigFile.new()
	if file.load(MUTED_PATH) == OK and file.has_section("muted"):
		for id in file.get_section_keys("muted"):
			_muted[id] = str(file.get_value("muted", id))


## Eingabe des lokalen Spielers, mit Befehlen
func submit(raw: String) -> void:
	var text := clean(raw)
	if text.is_empty() or not _net().is_online():
		return
	if not text.begins_with("/"):
		_send("say", text)
		return
	var command := text.get_slice(" ", 0).to_lower()
	var rest := text.substr(command.length()).strip_edges()
	match command:
		"/v", "/valley":
			_send("valley", rest)
		"/say", "/s":
			_send("say", rest)
		"/g", "/group":
			_send("group", rest)
		"/trade", "/invite":
			var to := _id_of(rest)
			if not to.is_empty():
				_net().social.request("ask", {"kind": "trade" if command == "/trade" else "party", "to": to})
		"/remove":
			var member := _id_of(rest)
			if not member.is_empty():
				_net().social.request("remove", {"id": member})
		"/leave":
			_net().social.request("leave")
		"/who":
			var names := []
			for entry: Dictionary in _net().players.values():
				names.append(entry["name"])
			_note("In the valley: " + ", ".join(names))
		"/mute", "/unmute":
			_mute(rest, command == "/mute")
		_:
			_note(HELP)


func _id_of(who: String) -> String:
	for entry: Dictionary in _net().players.values():
		if str(entry["name"]).to_lower() == who.to_lower() and entry["id"] != _net().local_player_id():
			return entry["id"]
	_note("Nobody called “%s” is here." % who)
	return ""


func is_muted(id: String) -> bool:
	return _muted.has(id)


## Host: Hinweis für alle, zum Beispiel wer kommt und geht
func announce(text: String) -> void:
	for peer_id: int in _net().players:
		_deliver(peer_id, "note", "", "", text)


## Eine Zeile, ohne Steuerzeichen und ohne unsichtbare Zeichen, die Text umdrehen oder verstecken
static func clean(raw: String) -> String:
	var text := RegEx.create_from_string("[\\p{C}\\p{Zl}\\p{Zp}]").sub(raw.left(MAX_TEXT * 4), " ", true)
	return RegEx.create_from_string("\\s{2,}").sub(text, " ", true).strip_edges().left(MAX_TEXT)


func forget(peer_id: int) -> void:
	_budget.erase(peer_id)


func _net() -> Node:
	return get_parent()


func _send(channel: String, text: String) -> void:
	if text.is_empty():
		return
	if _net().role == Net.Role.CLIENT:
		_rpc_say.rpc_id(1, channel, text)
	else:
		_spread(1, channel, text)


@rpc("any_peer", "reliable")
func _rpc_say(channel: String, text: String) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if _net().role == Net.Role.HOST and _net().players.has(peer_id):
		_spread(peer_id, channel, text)


func _spread(from: int, channel: String, raw: String) -> void:
	var text := clean(raw)
	if text.is_empty() or not channel in ["say", "valley", "group"]:
		return
	if not _may_talk(from, Time.get_ticks_msec()):
		_deliver(from, "note", "", "", "Slow down a little.")
		return
	var sender: Dictionary = _net().players[from]
	if channel == "group":
		var group: Array[int] = _net().social.listeners(sender["id"])
		if group.is_empty():
			_deliver(from, "note", "", "", "You are not in a group.")
		for peer_id in group:
			_deliver(peer_id, channel, sender["id"], sender["name"], text)
		return
	var here: Vector3 = _net().position_of(from)
	for peer_id: int in _net().players:
		if channel == "say" and peer_id != from:
			var there: Vector3 = _net().position_of(peer_id)
			if not here.is_finite() or not there.is_finite() or here.distance_to(there) > SAY_RANGE:
				continue
		_deliver(peer_id, channel, sender["id"], sender["name"], text)


func _may_talk(peer_id: int, now: int) -> bool:
	var entry: Array = _budget.get(peer_id, [BURST, now])
	var left := minf(BURST, float(entry[0]) + (now - int(entry[1])) * 0.001 * PER_SECOND)
	_budget[peer_id] = [left - 1.0 if left >= 1.0 else left, now]
	return left >= 1.0


func _deliver(peer_id: int, channel: String, id: String, who: String, text: String) -> void:
	if peer_id == 1:
		_add(channel, id, who, text)
	elif _net().reachable(peer_id):
		_rpc_line.rpc_id(peer_id, channel, id, who, text)


@rpc("authority", "reliable")
func _rpc_line(channel: String, id: String, who: String, text: String) -> void:
	_add(channel, id, who, text)


func _note(text: String) -> void:
	_add("note", "", "", text)


func _add(channel: String, id: String, who: String, text: String) -> void:
	if is_muted(id):
		return
	var line := {"channel": channel, "id": id, "name": who, "text": text}
	lines.append(line)
	if lines.size() > KEEP:
		lines.pop_front()
	line_added.emit(line)


func _mute(who: String, on: bool) -> void:
	var found := ""
	var known := {}
	for entry: Dictionary in _net().players.values():
		known[entry["id"]] = entry["name"]
	if not on:
		known = _muted  # auch wer gerade nicht da ist
	for id: String in known:
		if str(known[id]).to_lower() == who.to_lower():
			found = id
	if found.is_empty() or found == _net().local_player_id():
		_note("Nobody called “%s” to %s." % [who, "mute" if on else "unmute"])
		return
	var shown := str(known[found])
	if on:
		_muted[found] = shown
	else:
		_muted.erase(found)
	var file := ConfigFile.new()
	for id: String in _muted:
		file.set_value("muted", id, _muted[id])
	file.save(MUTED_PATH)
	_note(("%s is muted." if on else "%s can be heard again.") % shown)
