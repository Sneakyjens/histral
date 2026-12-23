extends Node
## Bausteine des gemeinsamen Spiels ohne Netz: Schlüssel, Datenabgleich, Bewegung, Chat, Verzeichnis.

const A := "c_aaaaaaaaaaaaaaaaaaaa"
const B := "c_bbbbbbbbbbbbbbbbbbbb"

var _failures := 0


func _check(label: String, ok: bool) -> void:
	print(("PASS  " if ok else "FAIL  ") + label)
	if not ok:
		_failures += 1


func _ready() -> void:
	await get_tree().process_frame
	World.reset()
	_identity()
	_sync()
	_movement()
	_chat()
	_names()
	_roster()
	_barter()
	_party()
	print("RESULT: %d failure(s)" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _identity() -> void:
	var path := "user://online_test.key"
	var me := PlayerIdentity.load_or_create(path)
	var again := PlayerIdentity.load_or_create(path)
	var other := PlayerIdentity.load_or_create("user://online_test_other.key")
	_check("the key survives a restart", me.public_pem == again.public_pem and not me.public_pem.is_empty())
	_check("only the public half is shared", me.public_pem.contains("PUBLIC") and not me.public_pem.contains("PRIVATE"))
	var pem := PlayerIdentity.clean(me.public_pem)
	_check("a real key is accepted", not pem.is_empty())
	_check("spelling does not create a second character", PlayerIdentity.id_of(PlayerIdentity.clean(me.public_pem + "\n\n")) == PlayerIdentity.id_of(pem))
	_check("two keys are two characters", PlayerIdentity.id_of(pem) != PlayerIdentity.id_of(PlayerIdentity.clean(other.public_pem)))
	_check("garbage is no key", PlayerIdentity.clean("hello").is_empty() and PlayerIdentity.clean("-----BEGIN PUBLIC KEY-----" + "A".repeat(5000)).is_empty())
	var nonce := Crypto.new().generate_random_bytes(32)
	var proof := again.sign(nonce)
	_check("the owner can prove it", PlayerIdentity.verify(pem, nonce, proof))
	_check("someone else cannot", not PlayerIdentity.verify(pem, nonce, other.sign(nonce)))
	_check("an old proof is worthless", not PlayerIdentity.verify(pem, Crypto.new().generate_random_bytes(32), proof))
	var broken := FileAccess.open("user://online_test_broken.key", FileAccess.WRITE)
	broken.store_string("damaged")
	broken.close()
	PlayerIdentity.load_or_create("user://online_test_broken.key")
	var kept := Array(DirAccess.get_files_at("user://")).any(func(f: String) -> bool: return f.begins_with("online_test_broken.key.broken-"))
	_check("an unreadable key file is kept aside", kept)


func _sync() -> void:
	var state := World.state
	for id: String in [A, B]:
		World.character_joined(id, "Anna" if id == A else "Ben")
		World.apply(id, {"cmd": "begin_encounter", "npc": "elda"})
		state.facts[id + ":scales"] = true
		state.players[id] = {"hp": 40, "pos": [1.5, 0.25, 3.0]}
	state.inventory[A] = {"coins": 7, "items": {"bread": 3, "wool_wrap": 1}}
	World.apply(A, {"cmd": "tell", "npc": "elda", "claim": {"subject": "bram", "predicate": "cheats", "negated": false}})
	state.promises.append({"player": A, "npc": "elda", "item": "bread", "quantity": 1, "due": 99, "status": "open", "made": 0, "since_seq": state.events.size()})
	var original := JSON.stringify(state.to_dict())
	var sync := StateSync.new()
	sync.private_views = true
	sync.step(state, [A, B])
	_check("splitting leaves the world alone", JSON.stringify(state.to_dict()) == original)
	var views := {}
	for id: String in [A, B]:
		var whole: Dictionary = JSON.parse_string(JSON.stringify(sync.full(id)))
		views[id] = {"common": {}, "own": {}}
		StateSync.patch(views[id]["common"], whole["common"])
		StateSync.patch(views[id]["own"], whole["own"])
	var mine := WorldState.from_dict(StateSync.join(views[A]["common"], views[A]["own"]))
	var theirs_raw := StateSync.join(views[B]["common"], views[B]["own"]).duplicate(true)
	var theirs := WorldState.from_dict(theirs_raw)
	_check("I see my own bag", mine.inventory[A]["coins"] == 7 and mine.inventory[A]["items"]["bread"] == 3)
	_check("others see only what I wear", theirs.inventory[A] == {"coins": 0, "items": {"wool_wrap": 1}})
	_check("a newcomer still sees the starting money", TradeRules.coins(theirs, World.content, B) == 10)
	_check("I keep my facts, promises and place", mine.facts.has(A + ":scales") and mine.promises.size() == 1 and mine.players.has(A))
	theirs_raw["inventory"].erase(A)
	_check("nothing else about me reaches others", not JSON.stringify(theirs_raw).contains(A))
	_check("event numbers stay in place", mine.events.size() == state.events.size() and theirs.events.size() == state.events.size())
	_check("my rumour is mine in my view", JSON.stringify(mine.claims).contains(A) or JSON.stringify(mine.knowledge).contains(A))
	# Viele Schritte: Änderungen ergeben immer genau den ganzen Stand
	var exact := true
	var changes := 0
	var wholes := 0
	for i in 60:
		World.advance()
		if i % 7 == 0:
			state.inventory[A]["coins"] = i
			World.apply(B, {"cmd": "begin_encounter", "npc": "mira"})
		if i % 11 == 0 and not state.flora.is_empty():
			state.flora.pop_front()  # Listen werden auch kürzer
		if i % 13 == 0:
			state.facts.erase(B + ":scales")
		var change := sync.step(state, [A, B])
		for id: String in [A, B]:
			var sent := JSON.stringify({"common": change["common"], "own": change["own"][id]})
			var got: Dictionary = JSON.parse_string(sent)
			StateSync.patch(views[id]["common"], got["common"])
			StateSync.patch(views[id]["own"], got["own"])
			changes += sent.length()
			var fresh: Dictionary = JSON.parse_string(JSON.stringify(sync.full(id)))
			var target := {"common": {}, "own": {}}
			StateSync.patch(target["common"], fresh["common"])
			StateSync.patch(target["own"], fresh["own"])
			wholes += JSON.stringify(fresh).length()
			if exact and target != views[id]:
				_explain("step %d %s" % [i, id], target, views[id])
			exact = exact and target == views[id]
	_check("changes add up to the whole world", exact)
	_check("changes are small (%d of %d bytes)" % [changes, wholes], changes * 4 < wholes)
	_check("nothing new, nothing sent", sync.step(state, [A, B]) == {"common": {}, "own": {A: {}, B: {}}})
	var open := StateSync.split(state.to_dict(), [A, B], false)
	_check("friends in co-op share everything but the guest list", open["common"]["inventory"].has(A) and not open["common"].has("roster"))


## Zeigt bei einer Abweichung den genauen Ort
func _explain(path: String, want: Variant, got: Variant) -> void:
	if want is Dictionary and got is Dictionary:
		for key: String in want.merged(got):
			if not want.has(key) or not got.has(key):
				print("  %s/%s only in %s" % [path, key, "target" if want.has(key) else "view"])
			elif want[key] != got[key]:
				_explain(path + "/" + key, want[key], got[key])
	else:
		print("  %s want %s got %s" % [path, str(want).left(300), str(got).left(300)])


func _movement() -> void:
	var guard := MoveGuard.new()
	_check("nobody moves before joining", not guard.accept(5, Vector3.ZERO, 0))
	var at := Vector3(0, Terrain3D.height(0, 0), 0)
	guard.place(5, at, 0)
	var fine := true
	var now := 0
	for i in 300:  # 20 Sekunden Rennen, einmal rollen
		now += 66
		at.x += 0.066 * (8.5 if i % 60 < 6 else 5.4) * (1.0 if i < 150 else -1.0)
		at.y = Terrain3D.height(at.x, at.z)
		fine = fine and guard.accept(5, at, now)
	_check("running and rolling is allowed", fine)
	at.y += 0.95
	_check("jumping is allowed", guard.accept(5, at, now + 66))
	_check("teleporting is not", not guard.accept(5, at + Vector3(30, 0, 0), now + 132))
	_check("the last honest place is kept", guard.position_of(5).is_equal_approx(at))
	_check("flying is not", not guard.accept(5, at + Vector3(0, 12, 0), now + 10000))
	var reached := at
	var clock := now + 20000
	for i in 150:  # 10 Sekunden mit doppeltem Tempo
		clock += 66
		var next := reached + Vector3(0.066 * 14.0, 0, 0)
		next.y = Terrain3D.height(next.x, next.z)
		if guard.accept(5, next, clock):
			reached = next
	_check("double speed gains nothing (%.0f m in 10 s)" % (reached.x - at.x), reached.x - at.x < 10.0 * MoveGuard.TOP_SPEED + MoveGuard.SLACK + 1.0)
	guard.place(6, Vector3(97, Terrain3D.height(97, 0), 0), 0)
	_check("the edge of the valley holds", not guard.accept(6, Vector3(99, Terrain3D.height(99, 0), 0), 1000))
	var poses := [[7, Vector3(1.5, 2, -3), 0.5, true], [1900000000, Vector3.ZERO, -1.0, false]]
	_check("poses survive packing", PlayerSync.unpack(PlayerSync.pack(poses)) == poses)
	_check("a full pose packet fits one datagram", PlayerSync.MOST_SEEN * PlayerSync.RECORD < 1200)


func _chat() -> void:
	_check("chat text becomes one clean line", Chat.clean("  hi\n\tthere\u202Eevil ") == "hi there evil")
	_check("chat text is cut", Chat.clean("x".repeat(5000)).length() == Chat.MAX_TEXT)
	var sent := 0
	for i in 40:  # 4 Sekunden lang zehnmal pro Sekunde
		if Net.chat._may_talk(9, 1000 + i * 100):
			sent += 1
	_check("chat flood is held back (%d of 40)" % sent, sent >= 5 and sent <= 8)
	Net.chat._muted[B] = "Ben"
	var before := Net.chat.lines.size()
	Net.chat._add("say", B, "Ben", "hello")
	Net.chat._add("say", A, "Anna", "hello")
	_check("muted characters stay silent", Net.chat.lines.size() == before + 1)
	Net.chat._muted.clear()


func _barter() -> void:
	var s := World.state
	var c := World.content
	s.inventory[A] = {"coins": 7, "items": {"bread": 3}}
	s.inventory[B] = {"coins": 10, "items": {"fish": 2, "iron_sword": 1}}
	var desk := BarterDesk.new()
	_check("a trade opens for two", desk.open(A, B, 0) and not desk.open(A, "c_third", 0) and not desk.open(B, B, 0))
	_check("an empty trade cannot be agreed", desk.agree(A, 0, 5000).is_empty())
	_check("offers need the goods", desk.offer(s, c, A, {"coins": 2, "items": {"bread": 2}}, 5000) and not desk.offer(s, c, A, {"coins": 8, "items": {}}, 5000) and not desk.offer(s, c, A, {"coins": 0, "items": {"fish": 1}}, 5000))
	var nonsense := [null, [], {}, {"coins": -1, "items": {}}, {"coins": 1.5, "items": {}}, {"coins": 0, "items": {"bread": -2}}, {"coins": 0, "items": {"bread": "2"}}, {"coins": 0, "items": {7: 1}}, {"coins": 0, "items": {"gold": 1}}]
	_check("nonsense offers are refused", nonsense.all(func(raw: Variant) -> bool: return not desk.offer(s, c, A, raw, 5000)))
	desk.offer(s, c, B, {"coins": 0, "items": {"iron_sword": 1}}, 6000)
	var rev: int = desk.view(A)["rev"]
	_check("no agreeing in the first moment", desk.agree(A, rev, 6500).is_empty())
	_check("one side agrees", desk.agree(A, rev, 7100) == "wait" and desk.view(B)["they_agree"])
	desk.offer(s, c, B, {"coins": 0, "items": {"fish": 1}}, 7200)  # Schwert gegen Fisch tauschen
	_check("a late switch cancels the agreement", not desk.view(A)["i_agree"] and desk.agree(B, desk.view(B)["rev"], 8300) == "wait")
	_check("agreeing to the old version does nothing", desk.agree(A, rev, 8400).is_empty())
	_check("agreeing to the new one settles", desk.agree(A, desk.view(A)["rev"], 8400) == "done")
	var done := World.swap(A, B, desk.offer_of(A), desk.offer_of(B))
	_check("everything moves at once", done["ok"] and s.inventory[A] == {"coins": 5, "items": {"bread": 1, "fish": 1}} and s.inventory[B] == {"coins": 12, "items": {"fish": 1, "iron_sword": 1, "bread": 2}})
	var before := JSON.stringify(s.inventory)
	_check("a missing item stops the whole swap", not World.swap(A, B, {"coins": 1, "items": {"bread": 2}}, {"coins": 1, "items": {}})["ok"] and JSON.stringify(s.inventory) == before)
	_check("others do not learn of the trade", not JSON.stringify(StateSync.split(s.to_dict(), ["c_third"], true)["common"]["events"]).contains("barter"))
	desk.close(B)
	_check("closing frees both", not desk.busy(A) and not desk.busy(B))


func _party() -> void:
	var book := PartyBook.new()
	_check("two make a group", book.add("a", "b") and book.leader("b") == "a" and book.same("a", "b"))
	_check("only the leader invites", not book.add("b", "c") and book.add("a", "c"))
	_check("nobody is in two groups", book.add("x", "y") and not book.add("a", "y"))
	book.add("a", "d")
	book.add("a", "e")
	_check("a group has a limit", not book.add("a", "f") and book.members("a").size() == PartyBook.MAX_MEMBERS)
	book.set_away("a", true, 1000)
	_check("a missing leader hands over", book.leader("a") == "b" and book.members("b").size() == 5)
	_check("a place is held for a while", book.expired(2000).is_empty() and book.expired(1001 + PartyBook.HOLD_MSEC) == (["a"] as Array[String]))
	book.set_away("a", false, 0)
	_check("coming back keeps the place", book.expired(9999999).is_empty())
	_check("one person alone is no group", book.remove("x").size() == 2 and book.members("y").is_empty())


func _names() -> void:
	_check("names keep letters of any language", Net.clean_name("  Zoë  O'Neil-7 ") == "Zoë O'Neil-7")
	_check("names lose tricks", Net.clean_name("[b]An\u202Ena[/b]\n") == "bAnnab")
	_check("friends with the same name are numbered", Net._free_name("c_new", "Anna") == "Anna 2")
	Net.dedicated = true
	_check("on a server a name belongs to one character", Net._free_name("c_new", "anna").is_empty() and Net._free_name(A, "Anna") == "Anna")
	_check("nobody can pose as a villager", Net._free_name("c_new", "Elda").is_empty())
	Net.dedicated = false


func _roster() -> void:
	World.state.players[A] = {"hp": 23, "pos": [4.25, 1.5, -6.75]}
	World.state.roster[A].erase("pos")
	World.character_left(A)
	_check("leaving clears the present list", not World.state.players.has(A))
	var path := "user://online_test_world.json"
	SaveGame.save(World.state, path)
	var back := SaveGame.load_state(path)
	_check("place, health and name survive saving", back != null and back.roster[A]["pos"] == [4.25, 1.5, -6.75] and int(back.roster[A]["hp"]) == 23 and back.roster[A]["name"] == "Anna")
	var old := World.state.to_dict()
	old.erase("roster")
	_check("older saves still load", WorldState.from_dict(JSON.parse_string(JSON.stringify(old))).roster.is_empty())
	SaveGame.backup(path, 2)
	_check("a backup is written", DirAccess.get_files_at("user://backups").size() == 1)
