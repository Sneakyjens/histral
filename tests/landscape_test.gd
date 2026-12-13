extends Node
const Land := Terrain3D.Land
var failures := 0


func check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _ready() -> void:
	await get_tree().process_frame
	World.reset()
	var scene := (load("res://scenes/main3d.tscn") as PackedScene).instantiate()
	add_child(scene)
	await get_tree().physics_frame
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var plan := {"site":"north","core":-4,"radius":10,"rim":2}
	check("JSON numbers accepted",Land.valid(JSON.parse_string(JSON.stringify(plan))))
	var original := Terrain3D.height(0,-64)
	var s := World.state
	var tile := Ecology.tile_index(0,-640)
	check("initial forage",s.forage[tile] > 0)
	for bad in [{"core":-40},{"radius":8.4},{"site":"village"},{"code":"anything"},{"rim":true}]:
		check("reject "+str(bad),not World.reshape(plan.merged(bad,true)))
	player.global_position = Vector3(0,original+1,-64)
	check("protect occupied ground", not World.reshape(plan))
	player.global_position = Vector3.ZERO
	s.flora.append({"x":0,"z":-640,"sp":0,"age":70,"id":99999})
	check("change accepted",World.reshape(plan))
	check("no duplicate",not World.reshape(plan))
	check("forage disrupted",s.forage[tile] == 0)
	check("trees removed",not s.flora.any(func(tree): return tree.id == 99999))
	check("residents know direction","north" in SituationRules.prompt_text(s,World.content,"bram"))
	var path := "user://terrain-test.json"
	check("write terrain",SaveGame.save(s,path))
	var saved := SaveGame.load_state(path)
	SaveGame.delete(path)
	check("saved height",is_equal_approx(Terrain3D.height(0,-64,saved),original-4))
	check("rim and approach",Terrain3D.height(7, -64) > Terrain3D.base_height(7,-64)+1 and Terrain3D.height(0,-57) < Terrain3D.base_height(0,-57))
	check("village unchanged",is_zero_approx(Terrain3D.height(0,0)))
	player.global_position = Vector3(0,original-3,-64)
	for i in 55:
		await get_tree().physics_frame
	check("new collider supports player", player.is_on_floor() and absf(player.global_position.y-original+4)<0.3)
	World.new_game()
	check("new world restores ground",is_equal_approx(Terrain3D.height(0,-64),original))
	for i in 10:
		World.advance()
	check("one initial shift",World.state.landforms.size() == 1)
	scene.queue_free()
	await get_tree().create_timer(0.3).timeout
	print("RESULT: %d failure(s)" % failures)
	get_tree().quit(failures)
