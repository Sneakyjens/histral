class_name BarterDesk
extends RefCounted
## Tausch zwischen zwei Spielern, nur beim Host. Beide sehen beide Angebote.
## Jede Änderung löscht beide Zusagen und erhöht "rev". Eine Zusage gilt nur für die gesehene Fassung
## und erst nach einer kurzen Pause, damit niemand im letzten Moment etwas austauschen kann.

const LOOK_MSEC := 1000

var _deals := {}  # player_id -> Deal (derselbe für beide)


class Deal:
	var people: Array[String] = []
	var offers := {}  # player_id -> {"coins", "items"}
	var agreed := {}  # player_id -> true
	var rev := 0
	var changed_msec := 0

	func other(id: String) -> String:
		return people[1] if people[0] == id else people[0]


func busy(id: String) -> bool:
	return _deals.has(id)


func partner(id: String) -> String:
	return _deals[id].other(id) if _deals.has(id) else ""


## Jedes laufende Paar einmal
func pairs() -> Array:
	var found := []
	for id: String in _deals:
		if _deals[id].people[0] == id:
			found.append(_deals[id].people)
	return found


func open(a: String, b: String, now: int) -> bool:
	if a == b or busy(a) or busy(b):
		return false
	var deal := Deal.new()
	deal.people = [a, b]
	for id in deal.people:
		deal.offers[id] = {"coins": 0, "items": {}}
		_deals[id] = deal
	deal.changed_msec = now
	return true


func close(id: String) -> void:
	if _deals.has(id):
		var other := partner(id)
		_deals.erase(id)
		_deals.erase(other)


## Angebot ersetzen. Nur was der Spieler wirklich hat.
func offer(state: WorldState, content: WorldContent, id: String, raw: Variant, now: int) -> bool:
	if not busy(id):
		return false
	var clean := read_offer(raw)
	if clean.is_empty() or not TradeRules.owns(state, content, id, clean):
		return false
	var deal: Deal = _deals[id]
	if deal.offers[id] == clean:
		return true
	deal.offers[id] = clean
	deal.agreed.clear()
	deal.rev += 1
	deal.changed_msec = now
	return true


## Zusage zu Fassung "rev". Liefert "", "wait" oder "done" (beide einig, bereit zum Buchen).
func agree(id: String, rev: Variant, now: int) -> String:
	if not busy(id) or not rev is int:
		return ""
	var deal: Deal = _deals[id]
	if rev != deal.rev or now - deal.changed_msec < LOOK_MSEC or _empty(deal):
		return ""
	deal.agreed[id] = true
	return "done" if deal.agreed.size() == 2 else "wait"


func offer_of(id: String) -> Dictionary:
	return _deals[id].offers[id]


## Buchen ging nicht (Ware inzwischen weg): neu verhandeln
func reopen(id: String, now: int) -> void:
	var deal: Deal = _deals[id]
	for person in deal.people:
		deal.offers[person] = {"coins": 0, "items": {}}
	deal.agreed.clear()
	deal.rev += 1
	deal.changed_msec = now


## Was "id" sehen darf
func view(id: String) -> Dictionary:
	if not busy(id):
		return {}
	var deal: Deal = _deals[id]
	var other := deal.other(id)
	return {"with": other, "rev": deal.rev, "mine": deal.offers[id].duplicate(true), "theirs": deal.offers[other].duplicate(true), "i_agree": deal.agreed.has(id), "they_agree": deal.agreed.has(other)}


## Fremde Daten in ein sauberes Angebot wandeln; leer = unbrauchbar
static func read_offer(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("coins") is int or not raw.get("items") is Dictionary or raw["coins"] < 0 or raw["items"].size() > 32:
		return {}
	var items := {}
	for item: Variant in raw["items"]:
		var quantity: Variant = raw["items"][item]
		if not item is String or not quantity is int or quantity < 0:
			return {}
		if quantity > 0:
			items[item] = quantity
	return {"coins": raw["coins"], "items": items}


static func _empty(deal: Deal) -> bool:
	return deal.offers.values().all(func(o: Dictionary) -> bool: return o["coins"] == 0 and o["items"].is_empty())
