extends Node
## Bilder von Tausch und Gruppe. godot --path . res://tests/screenshot_social.tscn
## Die zweite Person ist nur nachgestellt, die Fenster sind echt.

const ANNA := "c_anna"


func _shot(file: String) -> void:
	await get_tree().create_timer(0.6).timeout
	get_viewport().get_texture().get_image().save_png("user://%s.png" % file)


func _ready() -> void:
	var scene: Node = load("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	await get_tree().create_timer(1.5).timeout
	Net.local_name = "Tom"
	Net.host(7816)
	World.state.inventory["p1"] = {"coins": 14, "items": {"bread": 3, "wool": 2, "herbs": 1}}
	var social := Net.social
	social.set_process(false)
	Net.players[77] = {"id": ANNA, "name": "Anna"}
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var sync := scene.get_node("PlayerSync") as PlayerSync
	sync._show(77, player.global_position + Vector3(1.6, 0, -1.2), 2.4, false)
	social._take("party", {"members": [{"id": "p1", "name": "Tom", "here": true}, {"id": ANNA, "name": "Anna", "here": true, "pos": player.global_position + Vector3(1.6, 0, -1.2), "hp": 38, "max_hp": 50}, {"id": "c_b", "name": "Ben", "here": false}]})
	social._take("ask", {"kind": "trade", "id": ANNA, "name": "Anna"})
	await _shot("social_ask")
	social._take("ask", {})
	social._take("barter", {"with": ANNA, "name": "Anna", "rev": 3, "mine": {"coins": 4, "items": {"bread": 2}}, "theirs": {"coins": 0, "items": {"iron_sword": 1}}, "i_agree": false, "they_agree": true})
	await get_tree().create_timer(1.2).timeout
	await _shot("social_trade")
	print("open ", (get_tree().get_first_node_in_group("barter_panel") as BarterPanel).is_open(), " still ", player._interface_open())
	get_tree().quit()
