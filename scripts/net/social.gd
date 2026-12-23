class_name Social
extends Node
## Tausch und Gruppen zwischen Spielern (/root/Net/Social). Clients schicken Wünsche, der Host entscheidet
## und schickt jedem seine Sicht. Regeln stehen in BarterDesk und PartyBook.

signal asked(ask: Dictionary)  # {"kind", "id", "name"} jemand fragt mich; leer = Frage erledigt
signal barter_changed
signal party_changed

const ASK_MSEC := 20000
const ASK_PAUSE_MSEC := 5000  # so lange bis zur nächsten Frage an dieselbe Person
const START_RANGE := 6.0
const KEEP_RANGE := 9.0
const PARTY_INTERVAL := 1.0

## Sicht des lokalen Spielers
var ask := {}
var barter := {}
var party: Array = []  # [{"id", "name", "hp", "max_hp", "pos", "here"}], der erste führt

var _desk := BarterDesk.new()
var _book := PartyBook.new()
var _asks := {}  # an wen -> {"kind", "from", "until"}
var _last_ask := {}  # "von>an" -> msec
var _wait := 0.0


func _ready() -> void:
	World.game_reset.connect(func() -> void:
		for pair: Array in _desk.pairs():
			_stop(pair[0], "The valley starts over."))


func reset() -> void:
	_desk = BarterDesk.new()
	_book = PartyBook.new()
	_asks.clear()
	_last_ask.clear()
	ask = {}
	barter = {}
	party = []
	asked.emit({})
	barter_changed.emit()
	party_changed.emit()


# --- Wünsche des lokalen Spielers ---

func request(action: String, data := {}) -> void:
	if _net().role == Net.Role.CLIENT:
		_rpc_request.rpc_id(1, action, data)
	elif _net().role == Net.Role.HOST:
		_handle(_net().local_player_id(), action, data)
	if action == "answer":
		ask = {}
		asked.emit({})


@rpc("any_peer", "reliable")
func _rpc_request(action: String, data: Dictionary) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if _net().role == Net.Role.HOST and _net()._may_act(peer_id):
		_handle(_net().player_id_of(peer_id), action, data)


# --- Host ---

func _handle(who: String, action: String, data: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	match action:
		"ask":
			_ask(who, str(data.get("kind", "")), str(data.get("to", "")), now)
		"answer":
			_answer(who, data.get("yes") is bool and data["yes"], now)
		"offer":
			if _desk.busy(who):
				if not _desk.offer(World.state, World.content, who, data.get("offer"), now):
					_note(who, "You do not have that to offer.")
				_show_barter(who)
		"agree":
			match _desk.agree(who, data.get("rev"), now):
				"wait":
					_show_barter(who)
				"done":
					_settle(who, now)
		"stop":
			_stop(who, "%s ended the trade." % _name(who))
		"leave":
			_leave(who)
		"remove":
			var target := str(data.get("id", ""))
			if target != who and _book.leader(who) == who and _book.same(who, target):
				_note(target, "You were removed from the group.")
				_leave(target)


func _ask(from: String, kind: String, to: String, now: int) -> void:
	if not kind in ["trade", "party"] or from == to or _net().peer_of(to) == 0:
		return
	# Beide fragen einander: das ist schon die Antwort
	var open: Dictionary = _asks.get(from, {})
	if not open.is_empty() and open["from"] == to and open["kind"] == kind and now < int(open["until"]):
		_answer(from, true, now)
		return
	var problem := _trade_problem(from, to, START_RANGE) if kind == "trade" else _book.problem(from, to)
	if problem.is_empty() and _asks.has(to) and now < int(_asks[to]["until"]):
		problem = "%s is still thinking about another request." % _name(to)
	if problem.is_empty() and now - int(_last_ask.get(from + ">" + to, -ASK_PAUSE_MSEC)) < ASK_PAUSE_MSEC:
		problem = "Give %s a moment." % _name(to)
	if not problem.is_empty():
		_note(from, problem)
		return
	_last_ask[from + ">" + to] = now
	_asks[to] = {"kind": kind, "from": from, "until": now + ASK_MSEC}
	_send(to, "ask", {"kind": kind, "id": from, "name": _name(from)})
	_note(from, ("You ask %s to trade." if kind == "trade" else "You invite %s to your group.") % _name(to))


func _answer(who: String, yes: bool, now: int) -> void:
	var open: Dictionary = _asks.get(who, {})
	_asks.erase(who)
	_send(who, "ask", {})
	if open.is_empty() or now >= int(open["until"]) or _net().peer_of(open["from"]) == 0:
		return
	var from: String = open["from"]
	if not yes:
		_note(from, "%s declined." % _name(who))
		return
	if open["kind"] == "trade":
		var problem := _trade_problem(from, who, START_RANGE)
		if problem.is_empty() and _desk.open(from, who, now):
			_show_barter(who)
		else:
			_note(from, problem)
			_note(who, problem)
		return
	if _book.add(from, who):
		for id in _book.members(who):
			_note(id, "%s joined the group." % _name(who))
		_show_party(who)
	else:
		_note(who, "That group is no longer open.")


func _trade_problem(a: String, b: String, reach: float) -> String:
	if _desk.busy(a) or _desk.busy(b):
		return "One of you is already trading."
	return "" if _near(a, b, reach) else "Stand closer together to trade."


func _near(a: String, b: String, reach: float) -> bool:
	var first: Vector3 = _net().position_of(_net().peer_of(a))
	var second: Vector3 = _net().position_of(_net().peer_of(b))
	return first.is_finite() and second.is_finite() and first.distance_to(second) <= reach


func _settle(who: String, now: int) -> void:
	var other := _desk.partner(who)
	var done: Dictionary = World.swap(who, other, _desk.offer_of(who), _desk.offer_of(other))
	if not done["ok"]:
		_desk.reopen(who, now)
		for id in [who, other]:
			_note(id, "Something offered is no longer there. Nothing changed hands.")
		_show_barter(who)
		return
	_desk.close(who)
	for id in [who, other]:
		_send(id, "barter", {})
		_note(id, "The trade is done.")


func _stop(who: String, reason: String) -> void:
	if not _desk.busy(who):
		return
	var other := _desk.partner(who)
	_desk.close(who)
	for id in [who, other]:
		_send(id, "barter", {})
		_note(id, reason)


func _leave(who: String) -> void:
	var touched := _book.remove(who)
	for id in touched:
		_note(id, "You left the group." if id == who else "%s left the group." % _name(who))
		_show_party(id, false)


## Ein Spieler kommt (zurück)
func joined(id: String) -> void:
	_book.set_away(id, false, 0)
	_show_party(id)


## Vor dem Entfernen aus "players" aufrufen
func left(id: String) -> void:
	_stop(id, "%s left. Nothing changed hands." % _name(id))
	_asks.erase(id)
	for to: String in _asks.keys():
		if _asks[to]["from"] == id:
			_asks.erase(to)
			_send(to, "ask", {})
	_book.set_away(id, true, Time.get_ticks_msec())


## Gruppenchat: wer hört mit? Leer = keine Gruppe
func listeners(id: String) -> Array[int]:
	var peers: Array[int] = []
	for member in _book.members(id):
		if _net().peer_of(member) != 0:
			peers.append(_net().peer_of(member))
	return peers


func _process(delta: float) -> void:
	if _net().role != Net.Role.HOST:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = PARTY_INTERVAL
	var now := Time.get_ticks_msec()
	for pair: Array in _desk.pairs():
		if not _near(pair[0], pair[1], KEEP_RANGE):
			_stop(pair[0], "You moved apart. Nothing changed hands.")
	for to: String in _asks.keys():
		if now >= int(_asks[to]["until"]):
			_asks.erase(to)
			_send(to, "ask", {})
	for key: String in _last_ask.keys():
		if now - int(_last_ask[key]) > ASK_PAUSE_MSEC:
			_last_ask.erase(key)
	for id in _book.expired(now):
		_leave(id)
	for entry: Dictionary in _net().players.values():
		if not _book.members(entry["id"]).is_empty():
			_show_party(entry["id"], false)


func _show_barter(who: String) -> void:
	for id in [who, _desk.partner(who)]:
		var view := _desk.view(id)
		view["name"] = _name(view["with"])
		_send(id, "barter", view)


func _show_party(who: String, everyone := true) -> void:
	var members := _book.members(who)
	var list := []
	var combat := get_tree().get_first_node_in_group("combat_controller") as CombatController
	for id in members:
		var peer_id: int = _net().peer_of(id)
		var entry := {"id": id, "name": _name(id), "here": peer_id != 0}
		if peer_id != 0:
			entry["pos"] = _net().position_of(peer_id)
			if combat != null and combat.sim != null and combat.sim.players.has(id):
				entry["hp"] = combat.sim.hp_of(id)
				entry["max_hp"] = combat.sim.max_hp_of(id)
		list.append(entry)
	for id: String in (members if everyone and not members.is_empty() else [who]):
		_send(id, "party", {"members": list})


func _name(id: String) -> String:
	var peer_id: int = _net().peer_of(id)
	return str(_net().players[peer_id]["name"]) if peer_id != 0 else str(World.state.roster.get(id, {}).get("name", "Someone"))


func _note(id: String, text: String) -> void:
	if not text.is_empty():
		_send(id, "note", {"text": text})


func _send(id: String, kind: String, data: Dictionary) -> void:
	var peer_id: int = _net().peer_of(id)
	if peer_id == 1:
		_take(kind, data)
	elif peer_id != 0 and _net().reachable(peer_id):
		_rpc_view.rpc_id(peer_id, kind, data)


# --- Sicht des lokalen Spielers ---

@rpc("authority", "reliable")
func _rpc_view(kind: String, data: Dictionary) -> void:
	_take(kind, data)


func _take(kind: String, data: Dictionary) -> void:
	match kind:
		"ask":
			if data.has("id") and _net().chat.is_muted(data["id"]):
				request("answer", {"yes": false})
				return
			ask = data
			asked.emit(data)
		"barter":
			barter = data
			barter_changed.emit()
		"party":
			party = data["members"]
			party_changed.emit()
		"note":
			_net().chat._note(data["text"])


func _net() -> Node:
	return get_parent()
