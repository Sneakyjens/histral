extends Node
## Gleiche Blickpunkte ohne Bildexport, Modellaufrufe und Spielstandzugriff.


func _ready() -> void:
	if not AI.preview or DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	var scene := preload("res://scenes/main3d.tscn").instantiate()
	add_child(scene)
	scene.get_node("Scenery").forced_hour = 9.0
	var player = scene.get_node("Player")
	print(RenderingServer.get_video_adapter_name(), " ", get_viewport().size)
	for view in [["Square",Vector3(0,0,6.7)],["Inn",Vector3(-4.4,0,-4.1)],["Forest",Vector3(12.5,0,-13.1)]]:
		player.global_position = view[1]
		await get_tree().create_timer(1.0).timeout
		var samples: Array[float] = []
		var start := Time.get_ticks_usec()
		var last := start
		for i in 180:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			samples.append((now-last)/1000.0)
			last = now
		samples.sort()
		print("%s   %.1f fps   p50 %.1f ms   p95 %.1f ms   max %.1f ms" % [view[0],180000000.0/(last-start),samples[89],samples[170],samples.back()])
	scene.queue_free()
	await get_tree().create_timer(0.35).timeout
	get_tree().quit()
