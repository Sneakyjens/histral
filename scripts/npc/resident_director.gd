extends Node
## Der Host entscheidet und führt die Wege aus. Ein Botengang zur Zeit hält
## Empfänger erreichbar. Alle Wege beginnen und enden am eigenen Arbeitsplatz.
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
var _route: Array = []
var _actor := ""
var _case := ""
var _title := ""
var _returning := false
var _linger := 0.0
var _hour := -1
var _pending := ""
var _wait := 0.0
var _broadcast := 0.0
var _remote := {}
var _world: WorldState
var _steps: Array = []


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
		_actor = ""
		_pending = ""
		_hour = -1
		for id in people:
			people[id].global_position = homes[id]
			people[id].set_errand("",false,0.0)
	_plan(delta)
	if not _actor.is_empty():
		_follow(delta)
	_broadcast -= delta
	if Net.role == Net.Role.HOST and _broadcast <= 0.0 and Net.players.size() > 1:
		_broadcast = 0.1
		var poses := {}
		for id in people:
			var npc = people[id]
			poses[id] = [npc.global_position,npc.errand,npc._figure.rotation.y]
			if id == _actor and not _case.is_empty():
				poses[id].append([_title,PackedVector3Array(_route)])
		_poses.rpc(poses)


@rpc("authority","unreliable_ordered")
func _poses(data: Dictionary) -> void:
	_remote = data


## Die Karte zeigt die echte Reststrecke. Rückwege ändern nur die Darstellung.
func journey() -> Dictionary:
	if Net.is_authority():
		if _actor.is_empty() or _case.is_empty() or _world != World.state:
			return {}
		return {"npc":people[_actor],"title":_title,"path":PackedVector3Array(_route)}
	for id in _remote:
		if _remote[id].size()>3:
			var trip: Array = _remote[id][3]
			return {"npc":people[id],"title":trip[0],"path":trip[1]}
	return {}


func _plan(delta: float) -> void:
	if not _pending.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			_decide(_world,_pending,"")
		return
	if not _actor.is_empty():
		return
	if _world.facts.has(AID_RUN):
		var saved: Dictionary = _world.facts[AID_RUN]
		var visit: Dictionary = _world.situations.get(saved.id,{})
		if not visit.is_empty() and visit.started==saved.started:
			_start_aid(saved.id,visit,saved)
			return
		_world.facts.erase(AID_RUN)
	var trip: Dictionary = _world.facts.get(MILL_RUN,{})
	if not trip.is_empty() and trip.phase != "waiting":
		_resume_trip(trip)
		return
	for id: String in Plans.CASES:
		var s: Dictionary = _world.situations.get(id,{})
		if s.get("status") != "active" or s.get("assisted",false):
			continue
		var age: int = _world.tick-int(s.started)
		if age < 1:
			continue
		var choices := Plans.options(_world,World.content,id)
		if choices.is_empty():
			continue
		if not s.has("plan"):
			_pending = id
			_wait = 5.0
			if AI.text is MockTextGen or AI.loading > 0:
				_decide(_world,id,"")
			else:
				_consult(_world,id,s,choices)
			return
		if s.plan == "wait" and age < 4:
			continue
		if not s.plan in choices:
			s.plan = Plans.choose(_world,World.content,id,"")
		_start_aid(id,s,{})
		s["departed"] = true
		s["departure_seq"] = _world.events.size()
		World.save()
		World.changed.emit()
		return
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
		if not Economy.is_ill(_world,visit[0]):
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


func _start(id: String,path: Array,title: String,crisis: String) -> void:
	_actor = id
	_case = crisis
	_title = title
	_route = path
	_returning = false
	_linger = 0.0
	_steps.clear()
	_steps.append(homes[id])


func _start_aid(id: String,visit: Dictionary,saved: Dictionary) -> void:
	var pair := Plans.participants(visit,id)
	var points := [homes[pair[0]]]
	points.append_array(PATHS[pair[0]])
	var end: Array = PATHS[pair[1]].duplicate()
	end.reverse()
	points.append_array(end.slice(1))
	var step := clampi(int(saved.get("step",0)),0,points.size()-1)
	_start(pair[0],points.slice(step+1),"Delivering grain" if id==Plans.BREAD else "Bringing herbs",id)
	_steps = points.slice(0,step+1)
	if saved.is_empty():
		_world.facts[AID_RUN] = {"id":id,"started":visit.started,"step":0}
		return
	people[_actor].global_position = points[step]
	if saved.has("return_title") or visit.get("assisted",false):
		_steps.pop_back()
		_go_home(saved.get("return_title","Heading home"))


func _resume_trip(trip: Dictionary) -> void:
	var points := [homes.elda]
	points.append_array(PATHS.elda)
	points.append_array([PATHS.bram[1],PATHS.bram[0]])
	var step := clampi(int(trip.step),0,points.size()-1)
	_start("elda",points.slice(step+1),"Going to the mill",MILL_RUN)
	if step>0:
		people.elda.global_position = points[step]
	_steps = points.slice(0,step+1)
	if trip.phase != "out":
		_steps.pop_back()
		_go_home()


func _go_home(reason := "") -> void:
	if not _case.is_empty() and _world.situations.has(_case):
		_world.situations[_case].erase("departed")
	_returning = true
	_title = "Heading home" if reason.is_empty() else reason
	if _case in Plans.CASES:
		_world.facts[AID_RUN]["return_title"] = _title
		World.save()
	if _case == MILL_RUN and _world.facts[MILL_RUN].phase == "carrying":
		_title = "Carrying grain"
	_route = _steps.duplicate()
	_route.reverse()
	_linger = 0.0


func _follow(delta: float) -> void:
	var npc = people[_actor]
	if _case == MILL_RUN and not _returning and _world.facts[MILL_RUN].get("donated",false):
		_go_home()
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var sync := get_tree().get_first_node_in_group("player_sync") as PlayerSync
	if (box != null and box.is_open and box.focus_3d == npc) or (sync and sync.speaking_to(_actor,npc.global_position)):
		npc.set_errand(_title,false,npc._figure.rotation.y)
		return
	if not _returning and _linger <= 0.0:
		if _case == MILL_RUN:
			if not Oven.can_buy(_world,World.content):
				World.bakery_arrived("cancel")
				_go_home()
		elif Economy.is_ill(_world,_actor) or (not _case.is_empty() and _world.situations.get(_case,{}).get("plan","") not in Plans.options(_world,World.content,_case)):
			var interrupted := ""
			if _case == Plans.ILL:
				var before := _world.events.size()
				World.herb_return()
				if _world.events.size()>before and _world.events[before].type=="aid_return":
					interrupted = _world.events[before].data.get("reason","")
			_go_home(interrupted)
	if _route.is_empty():
		npc.set_errand(_title,false,npc._figure.rotation.y)
		if _returning:
			if _case in Plans.CASES:
				_world.facts.erase(AID_RUN)
				World.save()
			if _case == MILL_RUN:
				World.bakery_arrived("inn")
				npc._figure.play_once("Interact")
			npc.set_errand("",false,PI)
			_actor = ""
			return
		if _linger <= 0.0:
			_linger = 4.0
			if _case == MILL_RUN:
				World.bakery_arrived("mill")
				_title = "Collecting grain" if _world.facts[MILL_RUN].phase=="carrying" else "No purchase"
				_linger = 2.0
				npc._figure.rotation.y = 0.0
			elif not _case.is_empty():
				_linger = 8.5
				if not World.resident_arrived(_case):
					_go_home()
					return
				_title = "Grain delivered" if _case == Plans.BREAD else "Herbs delivered"
				var pair := Plans.participants(_world.situations[_case],_case)
				var offset: Vector3 = homes[pair[1]]-npc.global_position
				npc._figure.rotation.y = atan2(-offset.x,-offset.z)
			if _title == "Fetching water":
				var well := get_tree().get_first_node_in_group("village_well")
				if well != null:
					well.draw_water()
			npc._figure.play_once("Interact")
		_linger -= delta
		if _linger <= 0.0:
			_go_home()
		return
	var goal: Vector3 = _route.front()
	var direction: Vector3 = goal-npc.global_position
	var next: Vector3 = npc.global_position.move_toward(goal,delta*1.42)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null and next.distance_to(player.global_position) < 0.75 and next.distance_to(player.global_position) < npc.global_position.distance_to(player.global_position):
		# Bei einem besetzten Wegpunkt seitlich ausweichen, statt den Spieler zu verschieben.
		var radial: Vector3 = (npc.global_position-player.global_position).slide(Vector3.UP).normalized()
		var tangent := Vector3(-radial.z,0,radial.x)
		if tangent.dot(direction) < 0:
			tangent = -tangent
		if not _case.is_empty() and goal.distance_to(player.global_position)<0.75:
			if _case == MILL_RUN and _route.size()==1 and not _returning:
				World.bakery_arrived("cancel")
				_go_home()
				return
			_reached(npc.global_position)
			return
		if goal.distance_to(player.global_position) < 0.75 and not _returning:
			_route.pop_front()
			_steps.append(npc.global_position)
			return
		if _returning and goal.distance_to(player.global_position) < 0.75:
			if _route.size() > 1:
				_route.pop_front()
			else:
				# Bei belegtem Standplatz den Weg für andere Botengänge freigeben.
				_route.clear()
			npc.set_errand(_title,false,npc._figure.rotation.y)
			return
		direction = tangent
		next = npc.global_position + tangent*delta*1.42
	npc.set_errand(_title,true,atan2(-direction.x,-direction.z))
	npc.global_position = next
	if next.is_equal_approx(goal):
		_reached(goal)


func _reached(goal: Vector3) -> void:
	_route.pop_front()
	if not _returning:
		_steps.append(goal)
	if not _case.is_empty():
		var key := MILL_RUN if _case==MILL_RUN else AID_RUN
		_world.facts[key].step = maxi(0,_route.size()-1) if _returning else _steps.size()-1
		World.save()
