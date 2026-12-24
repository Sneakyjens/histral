extends Node
## Dieselbe Warteschlange wie im Betrieb. Nur die HTTP-Antwort ist nachgestellt.
const Gate := preload("res://scripts/ai/service_queue.gd")
class Fake extends OllamaTextGen:
	signal proceed
	var calls := []
	func _infer(request: TextGenRequest) -> TextGenResult:
		calls.append(request.player)
		await proceed
		var data := {"say":"The mill is quiet today.", "actions":[]}
		if request.schema.get("properties",{}).has("intent"):
			data = {"intent":"give","item":"bread","quantity":1}
		var r := TextGenResult.success(data, "fake", 0)
		r.tokens = 10
		return r

var failures := 0
var results := {}
var order := []
var model := Fake.new()

func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func ask(key: String, who: String, role := "main_npc") -> void:
	var r := TextGenRequest.new()
	r.player = who
	r.role = role
	results[key] = await model.generate(r)

func send_line(session: NpcSession, key: String, line := "Hello.") -> void:
	results[key] = await session.reply_to(line)

func take(q: RefCounted, who: String, lane: int) -> void:
	var j = await q.acquire(who, lane, Callable())
	order.append(who)
	q.release(j)

func _ready() -> void:
	await get_tree().process_frame
	World.reset()
	AI.remove_child(AI.text)
	AI.text.queue_free()
	AI.text = model
	AI.add_child(model)
	ask("a","a")
	check("solo starts in the same frame",model.calls == ["a"])
	ask("town","","resident")
	ask("again","a")
	ask("excess","a")
	ask("b","b")
	check("one running plus one waiting",results.excess.error == TextGenResult.ErrorKind.BUSY)
	for i in 4:
		model.proceed.emit()
	check("other speaker first and background last",model.calls == ["a","b","a",""])
	check("service totals include refused work without tokens",model.hourly().tokens == 40 and model.measurements.size()==5)
	var gate := Gate.new()
	var first := await gate.acquire("first",0,Callable())
	take(gate,"town",Gate.Lane.BACKGROUND)
	take(gate,"bark",Gate.Lane.BARK)
	take(gate,"reply",Gate.Lane.REPLY)
	gate.release(first)
	check("voice priorities",order == ["reply","bark","town"])
	var profile := NpcProfile.load_file("res://data/npcs/elda.json")
	var a := NpcSession.new(profile,"p1")
	a.begin()
	send_line(a,"old")
	a.begin()
	send_line(a,"new")
	model.proceed.emit()
	check("stale response cannot change memory",results.old.get("discard",false) and a.brain._history.is_empty())
	model.proceed.emit()
	check("new turn alone remembered",not results.new.fallback and a.brain._history.size()==2)
	ask("hold","block")
	var before := model.calls.size()
	Net._sessions["23:elda"] = a
	send_line(a,"left")
	Net._forget_talk(23)
	model.proceed.emit()
	check("disconnect cancels before inference",results.left.get("discard",false) and model.calls.size()==before)
	Net._sessions.clear()
	ask("oldworld","x")
	ask("waiting","y")
	World.reset()
	model.proceed.emit()
	check("world change invalidates both",results.oldworld.error==TextGenResult.ErrorKind.STALE and results.waiting.error==TextGenResult.ErrorKind.STALE)
	ask("hold","block")
	send_line(a,"expired")
	model.queue._pending[0].queued -= 9000
	model.queue.expire()
	check("overload visible without waiting for model",results.expired.get("busy",false) and results.expired.goes_on and not results.expired.say.is_empty())
	model.proceed.emit()
	World.extractor_mode = "llm"
	World.state.inventory["p1"] = {"coins":10, "items":{"bread":2}}
	var bram := NpcSession.new(NpcProfile.load_file("res://data/npcs/bram.json"),"p1")
	bram.begin()
	for question in ["Did you gather herbs yesterday?", "Have you baked bread this morning?"]:
		check(question, NpcSession._work_question(question))
	for question in ["Did you gather herbs for me?", "Have you baked bread and can I buy it?", "Did you make two bread?"]:
		check(question, not NpcSession._work_question(question))
	send_line(bram,"work","Did you gather herbs yesterday?")
	model.proceed.emit()
	check("one inference for work question",results.has("work") and not results.work.fallback)
	bram.begin()
	send_line(bram,"gift","hey, i made a bread for you")
	check("trade intent runs in foreground",model.queue._active.lane==Gate.Lane.REPLY)
	bram.cancel()
	model.proceed.emit()
	check("late trade after disconnect cannot move bread", results.gift.get("discard",false) and TradeRules.count(World.state,World.content,"p1","bread")==2)
	ask("hold","block")
	bram.listen_for_rumor("Mira cheats.")
	check("rumor runs in background",model.queue._pending.size()==1 and model.queue._pending[0].lane==Gate.Lane.BACKGROUND)
	var event_count := World.state.events.size()
	bram.cancel()
	model.proceed.emit()
	check("expired rumor cannot change facts",World.state.events.size()==event_count)
	ask("hold","block")
	send_line(bram,"wait_trade","hey, i made a bread for you")
	model.queue._pending[0].queued -= 9000
	model.queue.expire()
	check("trade timeout is explicit",results.wait_trade.get("busy",false) and TradeRules.count(World.state,World.content,"p1","bread")==2)
	model.proceed.emit()
	var nearby := [true]
	bram.in_reach = func(): return nearby[0]
	send_line(bram,"too_far","hey, i made a bread for you")
	nearby[0] = false
	model.proceed.emit()
	check("out of reach before trade",results.too_far.get("discard",false) and TradeRules.count(World.state,World.content,"p1","bread")==2)
	# Eigene Gerüchteprüfungen im Hintergrund dürfen die nächste Antwort nicht abweisen.
	ask("hold","block")
	for i in 2:
		ask("rumor%d"%i,"p7","extractor")
		model.queue._pending.back().lane = Gate.Lane.BACKGROUND
	ask("next","p7")
	ask("third","p7")
	check("own rumors never block the next answer",not results.has("next") and model.queue._pending.size()==4)
	ask("fourth","p7")
	check("but two answers per player remain the limit",results.fourth.error==TextGenResult.ErrorKind.BUSY)
	for i in 5:
		model.proceed.emit()
	check("answers came first",model.calls.slice(-4)==["p7","p7","p7","p7"] and results.next.ok)
	# Wer während der Antwort zu Boden geht, handelt nicht mehr und hört nichts mehr
	var lying := [false]
	var before_fall: Callable = World.is_down
	World.is_down = func(_who: String) -> bool: return lying[0]
	Net.players[77] = {"id":"p1", "name":"Tom"}
	var fallen := NpcSession.new(NpcProfile.load_file("res://data/npcs/bram.json"),"p1")
	fallen.in_reach = Net._can_hear.bind(77,"bram")
	fallen.begin()
	send_line(fallen,"fell","hey, i made a bread for you")
	check("standing, one is heard",Net._can_hear(77,"bram"))
	lying[0] = true
	model.proceed.emit()
	check("whoever falls cannot trade any more",results.has("fell") and results.fell.get("discard",false) and TradeRules.count(World.state,World.content,"p1","bread")==2)
	World.is_down = before_fall
	Net.players.erase(77)
	# Unter Hintergrundlast bleibt Platz für neue Spieler.
	ask("hold","block")
	for i in 17:
		ask("bg%d"%i,"","resident")
	check("background ceiling",results.bg16.error==TextGenResult.ErrorKind.BUSY)
	ask("reserved","p9")
	model.proceed.emit()
	check("foreground slot reserved",model.calls.back()=="p9")
	for i in 17:
		model.proceed.emit()
	check("queue drains",model.queue._pending.is_empty() and model.queue._active==null)
	var sessions := []
	for i in 16:
		sessions.append(NpcSession.new(profile,"bot%d"%i))
	for i in 4:
		sessions[i].begin()
		send_line(sessions[i],"bot%d"%i)
	for i in 4:
		model.proceed.emit()
	for i in 16:
		check("isolated history %d"%i,sessions[i].brain._history.size()==(2 if i<4 else 0))
	print("RESULT: %d failures"%failures)
	get_tree().quit(int(failures>0))
