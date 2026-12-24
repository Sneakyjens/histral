extends Node
## Der Host führt pro Bewohner einen eigenen Weg aus. Übergaben brauchen beide Personen vor Ort.
const Plans := preload("res://scripts/world/resident_plans.gd")
const Oven := preload("res://scripts/world/bakery.gd")
const MILL_RUN := "bakery:trip"
const AID_RUN := "village:aid_run"
const CIRCLE := Vector3(0,0,-1.32)
const PATHS := {
	"bram":[Vector3(8.18,0,-3.65),Vector3(4.0,0,-2.36),CIRCLE],
	"mira":[Vector3(-5.38,0,-0.58),CIRCLE],
	"elda":[Vector3(1.63,0,1.2),Vector3(1.65,0,-0.75),CIRCLE]
}
const ROUTINES := {
	11:["bram",Vector3(2.94,0,-3.53),"Checking the scales"],
	13:["mira",Vector3(-3.06,0,3.55),"Fetching water"],
	16:["elda",Vector3(-1.48,0,4.7),"Fetching water"],
	19:["mira",Vector3(-2.01,0,4.04),"Fetching water"]
}
var people := {}
var homes := {}
class Trip:
	var actor: String
	var task: String
	var title: String
	var route: Array
	var steps: Array
	var returning := false
	var linger := 0.0
	var waiting := ""
	var passing := ""
	var side := 1.0

	func label() -> String:
		return title if waiting.is_empty() else waiting


var _runs := {}
var _hour := -1
var _pending := ""
var _wait := 0.0
var _broadcast := 0.0
var _remote := {}
var _world: WorldState
## Vorbereitetes Brunnengespräch. Gehört genau zu diesen beiden Wegen und diesem Thema.
var _talk := {}
## Was Elda aus dem laufenden Gespräch macht. Gilt nur, bis sie den Brunnen verlässt.
var _outcome := {}



func _ready() -> void:
	add_to_group("resident_director")
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc is StaticBody3D:
			people[npc.npc_id()] = npc
			homes[npc.npc_id()] = npc.global_position
	_world = World.state


func _physics_process(delta: float) -> void:
	if not Net.is_authority():
		for id in _remote:
			var npc = people[id]
			var data: Array = _remote[id]
			var d: float = npc.global_position.distance_to(data[0])
			npc.global_position = data[0] if d > 2.0 else npc.global_position.move_toward(data[0],delta*1.65)
			npc.set_errand(data[1],d > 0.035,data[2])
		return
	if _world != World.state:
		_world = World.state
		_runs.clear()
		_pending = ""
		_talk = {}
		_outcome = {}
		_hour = -1
		for id in people:
			people[id].global_position = homes[id]
			people[id].set_errand("",false,PI)
	_plan(delta)
	for id in _runs.keys():
		_follow(_runs[id],delta)
	_meet_at_well()
	_leave_well()
	_broadcast -= delta
	if Net.role == Net.Role.HOST and _broadcast <= 0.0 and not Net.guests().is_empty():
		_broadcast = 0.1
		var poses := {}
		for id in people:
			var npc = people[id]
			poses[id] = [npc.global_position,npc.errand,npc._figure.rotation.y]
			if _runs.has(id):
				var run: Trip = _runs[id]
				poses[id].append([run.label(),PackedVector3Array(run.route),run.task])
		for peer_id in Net.guests():
			_poses.rpc_id(peer_id,poses)


func _meet_at_well() -> void:
	var elda: Trip = _runs.get("elda")
	var mira: Trip = _runs.get("mira")
	if not elda or not mira or elda.title!="Fetching water" or mira.title!="Fetching water" or Economy.is_ill(_world,"elda") or Economy.is_ill(_world,"mira"):
		_talk = {}
		return
	_prepare_talk(elda,mira)
	if elda.linger<=0 or mira.linger<=0 or _in_conversation("elda") or _in_conversation("mira"):
		return
	var offset: Vector3 = people.mira.global_position-people.elda.global_position
	if offset.length()>2.4:
		return
	# Auf eine späte Antwort nur warten, solange beide ohnehin noch Wasser schöpfen.
	if _talk.get("open",false) and minf(elda.linger,mira.linger)>0.5:
		return
	var draft := _talk
	_talk = {}
	if not World.well_meeting(draft):
		return
	elda.linger = 8.5
	mira.linger = 8.5
	elda.title = "Talking to Mira"
	mira.title = "Talking to Elda"
	people.elda.face(atan2(-offset.x,-offset.z))
	people.mira.face(atan2(offset.x,offset.z))
	_outcome = {"run":elda,"talk":int(_world.facts["well:conversation"]),"action":""}
	_ask_outcome(_outcome)


## Eigene Anfrage nach dem Wortlaut. Ohne Modell oder bei Ausfall passiert nichts.
func _ask_outcome(outcome: Dictionary) -> void:
	var options := Oven.talk_options(_world,World.content,outcome.talk)
	if options.is_empty() or AI.text is MockTextGen or AI.loading>0:
		return
	var result := await AI.text.generate(Oven.talk_request(_world,World.content,outcome.talk,options))
	if is_inside_tree() and is_same(_outcome,outcome) and result.ok:
		outcome.action = str(result.data.get("action",""))


func _leave_well() -> void:
	if _outcome.is_empty():
		return
	var run: Trip = _outcome.run
	if is_same(_runs.get("elda"),run) and not run.returning:
		return
	var done := _outcome
	_outcome = {}
	if is_same(_runs.get("elda"),run):
		World.well_outcome(done.talk,done.action)


## Schon auf dem Weg zum Brunnen nach Worten fragen. Ändert sich der Anlass, gilt die alte Antwort nicht mehr.
func _prepare_talk(elda: Trip,mira: Trip) -> void:
	if AI.text is MockTextGen or AI.loading>0:
		return
	var known := is_same(_talk.get("elda"),elda) and is_same(_talk.get("mira"),mira)
	if known and _talk.seen==_world.events.size() and _talk.tick==_world.tick:
		return
	var topic := Plans.well_topic(_world,World.content)
	if topic.is_empty():
		_talk = {}
		return
	if known and Plans.same_topic(_talk.topic,topic):
		_talk.seen = _world.events.size()
		_talk.tick = _world.tick
		return
	_talk = {"elda":elda,"mira":mira,"topic":topic,"seen":_world.events.size(),"tick":_world.tick,"open":true,"words":{}}
	_ask_words(_talk)


func _ask_words(talk: Dictionary) -> void:
	for attempt in 2:
		var result := await AI.text.generate(Plans.well_request(_world,World.content,talk.topic,attempt))
		# Verspätet, anderes Thema, andere Welt oder schon gesprochen: verwerfen.
		if not is_inside_tree() or not is_same(_talk,talk):
			return
		if not result.ok:
			break
		# Unbrauchbarer Wortlaut: der Weg ist lang genug für genau einen neuen Versuch.
		if not Plans.well_words(_world,World.content,talk.topic,result.data).is_empty():
			talk.words = result.data
			break
	talk.open = false


@rpc("authority","unreliable_ordered")
func _poses(data: Dictionary) -> void:
	_remote = data


## Die Karte zeigt die echte Reststrecke. Rückwege ändern nur die Darstellung.
func journeys() -> Array:
	var result := []
	for id in people:
		if Net.is_authority():
			if _world==World.state and _runs.has(id):
				var run: Trip = _runs[id]
				result.append({"npc":people[id],"title":run.label(),"path":PackedVector3Array(run.route),"task":run.task})
		elif _remote.get(id,[]).size()>3:
			var trip: Array = _remote[id][3]
			result.append({"npc":people[id],"title":trip[0],"path":trip[1],"task":trip[2] if trip.size()>2 else ""})
	return result


func journey() -> Dictionary:
	for run in journeys():
		if run.task!="":
			return run
	return {}


func _aid_key(id: String) -> String:
	return AID_RUN if id==Plans.ILL else AID_RUN+":"+id


func _busy(id: String) -> bool:
	return _runs.has(id)


func _available(id: String) -> bool:
	if _busy(id):
		return false
	for run: Trip in _runs.values():
		if not run.returning and run.linger>0 and _recipient(run)==id:
			return false
	return true


func _plan(delta: float) -> void:
	if not _pending.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			_decide(_world,_pending,"")
	# Alte Spielstände hatten nur einen Speicherplatz für beide Arten von Hilfe.
	if _world.facts.get(AID_RUN,{}).get("id")==Plans.BREAD:
		_world.facts[_aid_key(Plans.BREAD)] = _world.facts[AID_RUN]
		_world.facts.erase(AID_RUN)
	for id in Plans.CASES:
		var key := _aid_key(id)
		if not _world.facts.has(key):
			continue
		var saved: Dictionary = _world.facts[key]
		if _runs.values().any(func(active: Trip): return active.task==id):
			continue
		var visit: Dictionary = _world.situations.get(id,{})
		if visit.is_empty() or visit.started!=saved.started:
			_world.facts.erase(key)
		elif not _busy(Plans.participants(visit,id)[0]):
			_start_aid(id,visit,saved)
	var trip: Dictionary = _world.facts.get(MILL_RUN,{})
	if not trip.is_empty() and trip.phase != "waiting" and _available("elda"):
		if trip.phase!="out" or trip.step>0 or not _busy("bram"):
			_resume_trip(trip)
	for id: String in Plans.CASES:
		var s: Dictionary = _world.situations.get(id,{})
		if s.get("status") != "active" or s.get("assisted",false) or _world.facts.has(_aid_key(id)):
			continue
		var pair := Plans.participants(s,id)
		if not _available(pair[0]) or (id==Plans.BREAD and not trip.is_empty() and trip.phase!="waiting"):
			continue
		var age: int = _world.tick-int(s.started)
		if age < 1:
			continue
		var choices := Plans.options(_world,World.content,id)
		if choices.is_empty():
			continue
		if not s.has("plan"):
			if not _pending.is_empty():
				continue
			_pending = id
			_wait = 5.0
			if AI.text is MockTextGen or AI.loading > 0:
				_decide(_world,id,"")
			else:
				_consult(_world,id,s,choices)
			continue
		if s.plan == "wait" and age < 4:
			continue
		if not s.plan in choices:
			s.plan = Plans.choose(_world,World.content,id,"")
		_start_aid(id,s,{})
		s["departed"] = true
		s.erase("waiting_for")
		s["departure_seq"] = _world.events.size()
		World.save()
		World.changed.emit()
	_plan_road()
	var hour := int(World.hour())
	if hour == _hour:
		return
	_hour = hour
	if ROUTINES.has(hour):
		var visit: Array = ROUTINES[hour].duplicate()
		var day: int = _world.tick / int(World.content.rules.day_ticks)
		var variation := Dice.below(3,_world.seed,day,905,hour)
		if hour == 19 and variation == 1:
			visit = ["elda",Vector3(-1.48,0,4.7),"Fetching water"]
		elif hour == 19 and variation == 2:
			visit = ["mira",Vector3(1.63,0,1.2),"Visiting Elda"]
		_routine(visit)
		if hour==13:
			var grain := Economy.stock(_world,World.content,"elda","grain")
			# Auch mit Holz, aber ohne Korn hat Elda etwas zu erzählen.
			var stuck := not _world.facts.has(MILL_RUN) and Oven.can_buy(_world,World.content)
			if (grain>0 or stuck) and variation!=0 and _available("elda") and not Economy.is_ill(_world,"elda"):
				_routine(ROUTINES[16])
			else:
				_routine(ROUTINES[11])


## Tess' täglicher Weg ins Dorf. Nach dem Laden geht es dort weiter, wo sie war.
func _plan_road() -> void:
	var who: String = World.content.road["traveller"]
	if not people.has(who) or not _available(who):
		return
	var trip := Road.trip(_world)
	if trip.is_empty():
		if not Road.may_leave(_world,World.content,World.hour()) or _in_conversation(who):
			return
		World.road_step(true)
		trip = Road.trip(_world)
	var points := Hamlet.route(homes[who])
	var step := clampi(int(trip.step),0,points.size()-1)
	if trip.phase==Road.THERE:
		step = points.size()-1
	var run := _start(who,points.slice(step+1),"Off to the village",Road.TRIP)
	run.steps = points.slice(0,step+1)
	if step>0:
		people[who].global_position = points[step]
	if trip.phase==Road.BACK:
		run.steps.pop_back()
		_go_home(run)


func _routine(visit: Array) -> void:
	if not _available(visit[0]) or Economy.is_ill(_world,visit[0]):
		return
	var path: Array = PATHS[visit[0]].duplicate()
	if visit[2] == "Visiting Elda":
		path.append(Vector3(1.65,0,-0.75))
	if visit[0] == "bram":
		path.pop_back()
	path.append(visit[1])
	_start(visit[0],path,visit[2],"")


func _consult(state: WorldState,id: String,s: Dictionary,choices: Array[String]) -> void:
	var result := await AI.text.generate(Plans.request(state,World.content,id,choices))
	if not is_inside_tree() or not is_same(state.situations.get(id),s):
		return
	_decide(state,id,str(result.data.get("action","")) if result.ok else "",str(result.data.get("reason","")) if result.ok else "",str(result.data.get("reply","")) if result.ok else "")


func _decide(state: WorldState,id: String,answer: String,reason := "",reply := "") -> void:
	if not Net.is_authority() or state != World.state or _pending != id:
		return
	_pending = ""
	var decision := Plans.choose(state,World.content,id,answer)
	if not decision.is_empty():
		state.situations[id]["plan"] = decision
		if answer == decision and reason.length() <= 110 and not reason.strip_edges().is_empty():
			state.situations[id]["reason"] = reason.replace("\n"," ").strip_edges()
			if reply.length() <= 96 and not reply.strip_edges().is_empty():
				state.situations[id]["reply"] = reply.replace("\n"," ").strip_edges()
		World.save()


func _start(id: String,path: Array,title: String,crisis: String) -> Trip:
	var run := Trip.new()
	run.actor = id
	run.task = crisis
	run.title = title
	run.route = path
	run.steps = [homes[id]]
	_runs[id] = run
	return run


func _start_aid(id: String,visit: Dictionary,saved: Dictionary) -> void:
	var pair := Plans.participants(visit,id)
	var points := [homes[pair[0]]]
	points.append_array(PATHS[pair[0]])
	var end: Array = PATHS[pair[1]].duplicate()
	end.reverse()
	points.append_array(end.slice(1))
	var step := clampi(int(saved.get("step",0)),0,points.size()-1)
	var run := _start(pair[0],points.slice(step+1),"Delivering grain" if id==Plans.BREAD else "Bringing herbs",id)
	run.steps = points.slice(0,step+1)
	if saved.is_empty():
		_world.facts[_aid_key(run.task)] = {"id":id,"started":visit.started,"step":0}
		return
	people[run.actor].global_position = points[step]
	if saved.has("return_title") or visit.get("assisted",false):
		run.steps.pop_back()
		_go_home(run,saved.get("return_title","Heading home"))


func _resume_trip(trip: Dictionary) -> void:
	var points := [homes.elda]
	points.append_array(PATHS.elda)
	points.append_array([PATHS.bram[1],PATHS.bram[0]])
	var step := clampi(int(trip.step),0,points.size()-1)
	var run := _start("elda",points.slice(step+1),"Going to the mill",MILL_RUN)
	if step>0:
		people.elda.global_position = points[step]
	run.steps = points.slice(0,step+1)
	if trip.phase != "out":
		run.steps.pop_back()
		_go_home(run)


func _go_home(run: Trip,reason := "") -> void:
	if not run.task.is_empty() and _world.situations.has(run.task):
		_world.situations[run.task].erase("departed")
		_world.situations[run.task].erase("waiting_for")
	run.returning = true
	run.waiting = ""
	run.title = "Heading home" if reason.is_empty() else reason
	if run.task in Plans.CASES:
		_world.facts[_aid_key(run.task)]["return_title"] = run.title
		World.save()
	if run.task == Road.TRIP and Economy.stock(_world,World.content,run.actor,"grain")>0:
		run.title = "Carrying grain"
	if run.task == MILL_RUN and _world.facts[MILL_RUN].phase == "carrying":
		run.title = "Carrying grain"
	run.route = run.steps.duplicate()
	run.route.reverse()
	run.linger = 0.0


func _recipient(run: Trip) -> String:
	if run.task==MILL_RUN:
		return "bram"
	if run.task in Plans.CASES:
		return Plans.participants(_world.situations[run.task],run.task)[1]
	return "elda" if run.title=="Visiting Elda" else ""


func _in_conversation(id: String) -> bool:
	var npc = people[id]
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var sync := get_tree().get_first_node_in_group("player_sync") as PlayerSync
	return (box != null and box.is_open and box.focus_3d == npc) or (sync != null and sync.speaking_to(id,npc.global_position))


func _follow(run: Trip,delta: float) -> void:
	var npc = people[run.actor]
	if run.task == MILL_RUN and not run.returning and _world.facts[MILL_RUN].get("donated",false):
		_go_home(run)
	if _in_conversation(run.actor):
		npc.set_errand(run.label(),false,npc._figure.rotation.y)
		return
	if run.task == Road.TRIP:
		if Road.trip(_world).is_empty():
			_runs.erase(run.actor)
			return
		if not run.returning and Road.trip(_world).phase==Road.BACK:
			_go_home(run)
	elif not run.returning and run.linger <= 0.0:
		if run.task == MILL_RUN:
			if not Oven.can_buy(_world,World.content):
				World.bakery_arrived("cancel")
				_go_home(run)
		elif Economy.is_ill(_world,run.actor) or (not run.task.is_empty() and _world.situations.get(run.task,{}).get("plan","") not in Plans.options(_world,World.content,run.task)):
			var interrupted := ""
			if run.task == Plans.ILL:
				var before := _world.events.size()
				World.herb_return()
				if _world.events.size()>before and _world.events[before].type=="aid_return":
					interrupted = _world.events[before].data.get("reason","")
			_go_home(run,interrupted)
	if run.route.is_empty():
		npc.set_errand(run.label(),false,npc._figure.rotation.y)
		if run.returning:
			if run.task in Plans.CASES:
				_world.facts.erase(_aid_key(run.task))
				World.save()
			if run.task == Road.TRIP:
				World.road_step(false)
			if run.task == MILL_RUN:
				World.bakery_arrived("inn")
				npc._figure.play_once("Interact")
			npc.set_errand("",false,PI)
			_runs.erase(run.actor)
			return
		if run.linger <= 0.0:
			var recipient := _recipient(run)
			if not recipient.is_empty():
				var other: Node3D = people[recipient]
				if not _available(recipient) or npc.global_position.distance_to(other.global_position)>2.25:
					run.waiting = "Waiting for "+World.content.npc_name(recipient)
					if run.task in Plans.CASES:
						_world.situations[run.task]["waiting_for"] = recipient
					return
			run.waiting = ""
			run.linger = 4.0
			if run.task == Road.TRIP:
				if Road.trip(_world).phase==Road.OUT:
					World.road_step(false)
				run.title = "At the market"
				run.linger = INF  # bis Road.tick sie heimschickt
				npc.face(0.0)
			elif run.task == MILL_RUN:
				World.bakery_arrived("mill")
				run.title = "Collecting grain" if _world.facts[MILL_RUN].phase=="carrying" else "No purchase"
				run.linger = 2.0
				npc.face(0.0)
			elif not run.task.is_empty():
				run.linger = 8.5
				if not World.resident_arrived(run.task):
					_go_home(run)
					return
				run.title = "Grain delivered" if run.task == Plans.BREAD else "Herbs delivered"
				var pair := Plans.participants(_world.situations[run.task],run.task)
				var offset: Vector3 = homes[pair[1]]-npc.global_position
				npc.face(atan2(-offset.x,-offset.z))
			if run.title == "Fetching water":
				var well := get_tree().get_first_node_in_group("village_well")
				if well != null:
					well.draw_water()
			npc._figure.play_once("Interact")
		run.linger -= delta
		if run.linger <= 0.0:
			_go_home(run)
		return
	var goal: Vector3 = run.route.front()
	var direction: Vector3 = goal-npc.global_position
	var next: Vector3 = npc.global_position.move_toward(goal,delta*1.42)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and next.distance_to(player.global_position) < 0.75 and next.distance_to(player.global_position) < npc.global_position.distance_to(player.global_position):
		# Bei einem besetzten Wegpunkt seitlich ausweichen, statt den Spieler zu verschieben.
		var radial: Vector3 = (npc.global_position-player.global_position).slide(Vector3.UP).normalized()
		var tangent := Vector3(-radial.z,0,radial.x)
		if tangent.dot(direction) < 0:
			tangent = -tangent
		if not run.task.is_empty() and goal.distance_to(player.global_position)<0.75:
			if run.task == MILL_RUN and run.route.size()==1 and not run.returning:
				World.bakery_arrived("cancel")
				_go_home(run)
				return
			_reached(run,npc.global_position)
			return
		if goal.distance_to(player.global_position) < 0.75 and not run.returning:
			run.route.pop_front()
			run.steps.append(npc.global_position)
			return
		if run.returning and goal.distance_to(player.global_position) < 0.75:
			if run.route.size() > 1:
				run.route.pop_front()
			else:
				# Bei belegtem Standplatz den Weg für andere Botengänge freigeben.
				run.route.clear()
			npc.set_errand(run.title,false,npc._figure.rotation.y)
			return
		direction = tangent
		next = npc.global_position + tangent*delta*1.42
	# Bei Gegenverkehr rechts vorbeigehen. Die gewählte Seite bis zum Passieren
	# beibehalten, auch wenn sich der andere Bewohner bewegt.
	var blocker := ""
	var origin: Vector3 = npc.global_position
	for id in people:
		if id == run.actor:
			continue
		var at: Vector3 = people[id].global_position
		var away := origin-at
		if next.distance_to(at)>=0.86 or next.distance_to(at)>=away.length():
			continue
		if goal.distance_to(at)<0.73:
			if run.route.size()>1:
				_reached(run,origin)
				return
			if not run.returning and _recipient(run)==id:
				_reached(run,origin)
				return
			npc.set_errand(run.title,false,npc._figure.rotation.y)
			return
		blocker = id
		var tangent := Vector3(-away.z,0,away.x).normalized()
		if run.passing!=id:
			run.side = -1.0 if tangent.dot(direction)<-0.05 else 1.0
		direction = tangent*run.side
		next = origin+direction*delta*1.42
		break
	run.passing = blocker
	run.waiting = ""
	npc.set_errand(run.title,true,atan2(-direction.x,-direction.z))
	npc.global_position = next
	if next.is_equal_approx(goal):
		_reached(run,goal)


func _reached(run: Trip,goal: Vector3) -> void:
	run.route.pop_front()
	if not run.returning:
		run.steps.append(goal)
	if not run.task.is_empty():
		var key := run.task if run.task in [MILL_RUN,Road.TRIP] else _aid_key(run.task)
		_world.facts[key].step = maxi(0,run.route.size()-1) if run.returning else run.steps.size()-1
		World.save()
