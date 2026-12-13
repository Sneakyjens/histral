extends RefCounted
## Plant einmal die Kreisfahrt der Menükamera um das Dorf: Wo Baumkronen im Weg stehen,
## rückt sie näher heran oder steigt an. Sonst bleibt es bei der weiten, tiefen Ansicht.
const STEPS := 72
const RADII := [24.0,21.0,18.0,15.5,13.5]
const HEIGHTS := [9.5,11.5,13.5,15.5]
const TARGET := Vector3(-3.3,2.0,-1.0)
const VIEWS := [TARGET,Vector3(-4.4,3.0,-4.9),Vector3(7.2,2.5,-8.0),Vector3(6.4,2.5,1.2)]  # Blickpunkt und Häuser

var _path := PackedVector2Array()  # je Schritt (Abstand, Höhe)


## trees: [Mitte der Krone als Vector2, Radius, Oberkante]
func plan(trees: Array) -> void:
	var count := RADII.size()*HEIGHTS.size()
	var cost := []
	for step in STEPS:
		var row := PackedFloat32Array()
		for i in count:
			row.append(_cost(_spot(step*TAU/STEPS,_choice(i)),trees)+0.5*(i%RADII.size())+0.7*(i/RADII.size()))
		cost.append(row)
	# Günstigste geschlossene Bahn: zwei Runden rechnen, dann stimmt auch der Übergang am Ende.
	var sum: PackedFloat32Array = cost[0].duplicate()
	var from := []
	for step in range(1,STEPS*2):
		var next := PackedFloat32Array()
		var origin := PackedInt32Array()
		for i in count:
			var best := INF
			var pick := 0
			for j in count:
				var moved := absi(i%RADII.size()-j%RADII.size())+absi(i/RADII.size()-j/RADII.size())
				if moved < 3 and sum[j]+moved*1.2 < best:
					best = sum[j]+moved*1.2
					pick = j
			next.append(best+cost[step%STEPS][i])
			origin.append(pick)
		sum = next
		from.append(origin)
	var at := 0
	for i in count:
		if sum[i] < sum[at]:
			at = i
	_path.resize(STEPS)
	for step in range(STEPS*2-1,-1,-1):
		if step >= STEPS/2 and step < STEPS/2+STEPS:
			_path[step%STEPS] = _choice(at)
		if step > 0:
			at = from[step-1][at]
	for turn in 3:
		var soft := _path.duplicate()
		for i in STEPS:
			soft[i] = (_path[(i+STEPS-1)%STEPS]+_path[i]*2.0+_path[(i+1)%STEPS])*0.25
		_path = soft


func position(angle: float) -> Vector3:
	if _path.is_empty():
		return _spot(angle,_choice(0))
	var place := fposmod(angle,TAU)/TAU*STEPS
	var i := int(place)%STEPS
	var way := _path[i].cubic_interpolate(_path[(i+1)%STEPS],_path[(i+STEPS-1)%STEPS],_path[(i+2)%STEPS],fposmod(place,1.0))
	return _spot(angle,way)


func _choice(i: int) -> Vector2:
	return Vector2(RADII[i%RADII.size()],HEIGHTS[i/RADII.size()])


func _spot(angle: float, way: Vector2) -> Vector3:
	return Vector3(sin(angle)*way.x,way.y,cos(angle)*way.x)


## Verdeckung: nahe Kronen zählen mehr, in einer Krone zu stehen ist ausgeschlossen.
func _cost(eye: Vector3, trees: Array) -> float:
	var flat := Vector2(eye.x,eye.z)
	var total := 0.0
	for tree in trees:
		var middle: Vector2 = tree[0]
		var radius: float = tree[1]
		var away := flat.distance_to(middle)
		if away < radius+1.8 and eye.y < tree[2]+1.0:
			total += 60.0
			continue
		# Dicht über einer Krone füllt sie den unteren Bildrand.
		if away < radius+1.8:
			total += 1.5*maxf(0.0,tree[2]+3.5-eye.y)
		# Auch am Bildrand soll keine nahe Krone groß im Vordergrund stehen.
		if away < 11.0 and absf((middle-flat).angle_to(-flat)) < 0.95:
			var drop: float = (eye.y-tree[2])/away  # so weit liegt die Oberkante unter Augenhöhe
			if drop < 0.75:
				total += 9.0*radius/away*(0.75-maxf(drop,-0.2))
		for view: Vector3 in VIEWS:
			var goal := Vector2(view.x,view.z)
			var near := Geometry2D.get_closest_point_to_segment(middle,flat,goal)
			if near.distance_to(middle) < radius:
				var along := flat.distance_to(near)
				if lerpf(eye.y,view.y,along/flat.distance_to(goal)) < tree[2]:
					total += 22.0/maxf(along,2.0)
	return total
