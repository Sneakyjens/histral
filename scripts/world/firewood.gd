extends RefCounted
## Unter einem ausgewachsenen Baum liegt höchstens ein Bündel pro Spieltag.
const REACH := 2.4


static func ready_tree(s: WorldState, tree: Dictionary, day: int) -> bool:
	return not tree.has("dead") and Ecology.stage_of(tree.age,day)>=3 and s.tick>=tree.get("wood_due",0)


static func spot(tree: Dictionary) -> Vector2:
	return Vector2(tree.x,tree.z)*0.1+Vector2.from_angle(tree.id*2.4)*0.88


static func nearest(s: WorldState, day: int, pos: Vector3, limit := INF) -> Dictionary:
	var best := {}
	var distance := limit*limit
	for tree in s.flora:
		if not ready_tree(s,tree,day):
			continue
		var point := spot(tree)
		var d := point.distance_squared_to(Vector2(pos.x,pos.z))
		if d < distance:
			distance = d
			best = tree
	return best


static func gather(s: WorldState,c: WorldContent,who: String,pos: Vector3,id: int) -> bool:
	var day := int(c.rules.day_ticks)
	for tree in s.flora:
		if tree.id != id:
			continue
		if not ready_tree(s,tree,day):
			return false
		var p := spot(tree)
		if Vector3(p.x,Terrain3D.height(p.x,p.y,s),p.y).distance_to(pos)>REACH:
			return false
		tree.wood_due = s.tick+day
		var items: Dictionary = TradeRules.wallet(s,c,who).items
		var amount := 1+Skills.extra(s,c,who,"exploring","gather")
		items.wood = int(items.get("wood",0))+amount
		s.add_event("gather",who,"forest","",-1,{"tree":id,"item":"wood","quantity":amount,"text":"Collected firewood. Use it at the inn or sell it to Elda."})
		return true
	return false


static func batch(s: WorldState,c: WorldContent,who: String) -> Dictionary:
	var items: Dictionary = TradeRules.wallet(s,c,who).items
	if items.get("grain",0)<1 or items.get("wood",0)<1:
		return {"ok":false,"text":"Bring one sack of grain and one bundle of firewood."}
	if Economy.room_for(s,c,"elda","bread")<1:
		return {"ok":false,"text":"Elda’s shelf is full. You still have your supplies."}
	for key in ["grain","wood"]:
		items[key] -= 1
		if items[key]==0:
			items.erase(key)
	var extra := Skills.extra(s,c,who,"baking","work")
	items.bread = int(items.get("bread",0))+1+extra
	Economy.put(s,c,"elda","bread",1)
	var line := "You baked two loaves. One is in your bag, the other is on Elda’s shelf."
	if extra>0:
		line += " Your practice pays off with an extra loaf."
	var seq := s.add_event("work",who,"Inn","",-1,{"text":line,"task":"batch","item":"bread","quantity":2+extra})
	s.add_event("gift",who,"elda","",seq,{"item":"bread","quantity":1,"regard":0,"source":"oven"})
	s.facts[who+":shared_loaf"] = s.tick
	return {"ok":true,"text":line}
