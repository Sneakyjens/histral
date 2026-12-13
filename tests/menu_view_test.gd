extends Node
## Ganze Kamerafahrt im Hauptmenü: kein Baum verdeckt das Dorf. Gemessen an den echten Dreiecken, nicht an den
## vereinfachten Kronen der Planung. godot --headless --path . --quit-after 4000 res://tests/menu_view_test.tscn
const COLUMNS := 16
const ROWS := 9
const NEAR := 11.0
var failures := 0
var trees := []


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures += int(not ok)


## Anteil des Bildes, den nahe Bäume verdecken
func covered(eye: Vector3, target: Vector3) -> float:
	var view := Transform3D(Basis(),eye).looking_at(target)
	var high := tan(deg_to_rad(26.0))
	var hits := 0
	for row in ROWS:
		for column in COLUMNS:
			var x := ((column+0.5)/COLUMNS*2.0-1.0)*high*16.0/9.0
			var y := ((row+0.5)/ROWS*2.0-1.0)*high
			var end := eye+(view.basis*Vector3(x,y,-1.0)).normalized()*NEAR
			for tree in trees:
				if Geometry3D.get_closest_point_to_segment(tree[2],eye,end).distance_to(tree[2]) > tree[3]:
					continue
				if not tree[0].intersect_segment(tree[1]*eye,tree[1]*end).is_empty():
					hits += 1
					break
	return float(hits)/(COLUMNS*ROWS)


func _ready() -> void:
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await get_tree().process_frame
	menu.set_process(false)
	for tree: MeshInstance3D in menu.find_children("*","MeshInstance3D",true,false):
		if tree.has_meta("tree") and tree.global_position.length() < 40:
			var box := tree.global_transform*tree.get_aabb()
			trees.append([tree.mesh.generate_triangle_mesh(),tree.global_transform.affine_inverse(),box.get_center(),box.size.length()*0.5])
	check("trees are known to the camera (%d)"%trees.size(),trees.size()>20)
	var start := Time.get_ticks_usec()
	menu._orbit.plan(menu._crowns(menu))
	print("  planning %.0f ms"%((Time.get_ticks_usec()-start)/1000.0))
	var worst := 0.0
	var before := 0.0
	var fastest := 0.0
	var last := Vector3.INF
	for i in 121:
		var angle := i*TAU/120.0
		menu._place_camera(angle)
		var eye: Vector3 = menu._camera.position
		var share := covered(eye,menu._orbit.TARGET)
		worst = maxf(worst,share)
		before = maxf(before,covered(Vector3(sin(angle+5.63)*24.0,9.5,cos(angle+5.63)*24.0),menu._orbit.TARGET))
		if last != Vector3.INF:
			fastest = maxf(fastest,eye.distance_to(last)/(TAU/120.0/0.035))
		last = eye
	check("near trees cover at most %.0f %% of the picture"%(worst*100),worst<0.125)
	check("the old fixed circle would fail (%.0f %%)"%(before*100),before>0.3)
	check("the ride stays calm (%.2f m/s)"%fastest,fastest<1.6)
	menu._place_camera(0.0)
	var first: Vector3 = menu._camera.position
	menu._place_camera(TAU)
	check("the circle closes",first.distance_to(menu._camera.position)<0.01)
	menu.queue_free()
	await get_tree().create_timer(0.4).timeout
	print("RESULT: %d failures"%failures)
	get_tree().quit(1 if failures else 0)
