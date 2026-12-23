class_name PartyBook
extends RefCounted
## Gruppen, nur beim Host und nicht gespeichert. Wer die Verbindung verliert, behält seinen Platz eine Weile.

const MAX_MEMBERS := 5
const HOLD_MSEC := 5 * 60 * 1000

var _parties := {}  # player_id -> Party (dieselbe für alle Mitglieder)


class Party:
	var members: Array[String] = []  # der erste führt die Gruppe
	var away := {}  # player_id -> seit wann (msec)


func members(id: String) -> Array[String]:
	return _parties[id].members if _parties.has(id) else ([] as Array[String])


func leader(id: String) -> String:
	return _parties[id].members[0] if _parties.has(id) else ""


func same(a: String, b: String) -> bool:
	return _parties.has(a) and _parties.get(a) == _parties.get(b)


## Leer = darf einladen, sonst der Grund
func problem(from: String, to: String) -> String:
	if from == to:
		return "You cannot invite yourself."
	if _parties.has(to):
		return "They are already in a group."
	if _parties.has(from):
		if leader(from) != from:
			return "Only the group leader can invite."
		if members(from).size() >= MAX_MEMBERS:
			return "Your group is full."
	return ""


func add(from: String, to: String) -> bool:
	if not problem(from, to).is_empty():
		return false
	if not _parties.has(from):
		var party := Party.new()
		party.members = [from]
		_parties[from] = party
	_parties[from].members.append(to)
	_parties[to] = _parties[from]
	return true


## Verlässt die Gruppe. Liefert alle, deren Anzeige sich ändert. Eine Person allein ist keine Gruppe.
func remove(id: String) -> Array[String]:
	if not _parties.has(id):
		return []
	var party: Party = _parties[id]
	var touched := party.members.duplicate()
	party.members.erase(id)
	party.away.erase(id)
	_parties.erase(id)
	if party.members.size() == 1:
		_parties.erase(party.members[0])
	return touched


func set_away(id: String, away: bool, now: int) -> void:
	if not _parties.has(id):
		return
	var party: Party = _parties[id]
	if not away:
		party.away.erase(id)
		return
	party.away[id] = now
	# Führen kann nur, wer da ist
	if party.members[0] == id:
		for other in party.members:
			if not party.away.has(other):
				party.members.erase(other)
				party.members.push_front(other)
				break


## Wer zu lange weg ist, verliert den Platz
func expired(now: int) -> Array[String]:
	var gone: Array[String] = []
	for id: String in _parties:
		if _parties[id].away.has(id) and now - int(_parties[id].away[id]) > HOLD_MSEC:
			gone.append(id)
	return gone
