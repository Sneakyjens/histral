extends Control
## Kleine gezeichnete Warenzeichen im Inventar.
var item := ""
const GOLD := Color("e4b770")
const LIGHT := Color("f6dfae")
const RUST := Color("b16c40")
const DARK := Color("553825")


func _draw() -> void:
	var c := Vector2(26,26)
	draw_circle(c,25,Color("3c3225"))
	draw_circle(c,24,Color("886742"),false,1,true)
	match item:
		"bread":
			draw_set_transform(c,-0.5,Vector2(1,0.64))
			draw_circle(Vector2.ZERO,18,RUST)
			draw_circle(Vector2(0,-2),16,GOLD)
			for i in [-8,0,8]:
				draw_line(Vector2(i-2,-11),Vector2(i+2,1),DARK,3,true)
		"grain","herbs":
			var leaf := GOLD if item=="grain" else Color("94bb87")
			draw_line(Vector2(17,42),Vector2(32,10),LIGHT,2,true)
			for i in 4:
				var p := Vector2(20+i*3,35-i*6)
				draw_line(p,p+Vector2(-4,-9),leaf,4,true)
				draw_line(p,p+Vector2(9,-3),leaf,4,true)
		"fish":
			draw_colored_polygon([Vector2(7,18),Vector2(20,25),Vector2(7,34)],Color("83a6a2"))
			draw_set_transform(Vector2(29,26),0,Vector2(1,0.6))
			draw_circle(Vector2.ZERO,15,Color("b3c9b8"))
			draw_circle(Vector2(9,-3),2,DARK)
			draw_arc(Vector2(12,0),10,2,4.2,12,DARK,2,true)
		"cheese":
			draw_circle(c,16,RUST)
			draw_circle(c,14,GOLD)
			draw_colored_polygon([c,c+Vector2(15,-7),c+Vector2(15,7)],Color("3c3225"))
			for p in [Vector2(19,20),Vector2(22,32),Vector2(29,18)]:
				draw_circle(p,2.2,RUST)
		"wool":
			draw_circle(c,15,LIGHT)
			for i in range(-9,10,5):
				draw_arc(c+Vector2(i,0),12,2,4.25,18,RUST,1.3,true)
			draw_line(Vector2(13,23),Vector2(35,38),DARK,2,true)
		"wool_wrap":
			draw_colored_polygon([Vector2(7,16),Vector2(45,16),Vector2(26,41)],Color("9fb5a0"))
			for i in 3:
				draw_polyline([Vector2(9+i*5,17),Vector2(26,38-i*6),Vector2(43-i*5,17)],DARK,1.5,true)
		"blanket":
			draw_rect(Rect2(11,15,30,23),Color("a8553f"))
			for i in 4:
				draw_line(Vector2(15+i*7.3,15),Vector2(15+i*7.3,38),LIGHT,1.5,true)
			draw_line(Vector2(11,26),Vector2(41,26),GOLD,2,true)
			for i in 7:
				draw_line(Vector2(12+i*4.7,38),Vector2(12+i*4.7,42),LIGHT,1.5,true)
		"wood":
			for i in 3:
				var p := Vector2(13+i*5,25+i*6)
				draw_line(p,p+Vector2(16,-11),RUST,10,true)
				draw_circle(p,5,GOLD)
				draw_circle(p,2,DARK)
		_:
			draw_rect(Rect2(12,18,28,21),GOLD,false,2)
			draw_rect(Rect2(19,12,14,6),LIGHT,false,2)
			draw_line(Vector2(12,26),Vector2(40,26),GOLD,2)
			draw_rect(Rect2(23,24,6,6),LIGHT)
