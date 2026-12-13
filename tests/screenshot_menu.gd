extends Node
## Kontaktbogen der Kamerafahrt im Startmenü (mit Fenster, alle 30 Grad):
## godot_console --path . --resolution 1280x720 --audio-driver Dummy --quit-after 3000 res://tests/screenshot_menu.tscn
const OUT := "res://build/Histral-Preview/screens/ui_menu_ride.png"


func _ready() -> void:
	var menu: Node = load("res://scenes/menu.tscn").instantiate()
	add_child(menu)
	await get_tree().create_timer(0.8).timeout
	menu.set_process(false)
	var sheet := Image.create(1280,960,false,Image.FORMAT_RGB8)
	for i in 12:
		menu._place_camera(i*TAU/12.0+(deg_to_rad(18) if i == 9 else 0.0))
		for k in 4:
			await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		shot.resize(426,240,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(shot,Rect2i(0,0,426,240),Vector2i((i%3)*427,(i/3)*240))
	sheet.save_png(OUT)
	get_tree().quit()
