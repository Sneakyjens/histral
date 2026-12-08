class_name Figure
extends Node2D
## Vorläufige Figur, per Code gezeichnet. Später durch Sprites ersetzbar:
## Die Spiellogik setzt nur "color".

@export var color := Color(0.93, 0.75, 0.3):
	set(value):
		color = value
		queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2(0, 14), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 13, Color(0, 0, 0, 0.25))  # Schatten
	draw_set_transform(Vector2.ZERO)
	var body := PackedVector2Array([Vector2(-11, 14), Vector2(-7, -4), Vector2(7, -4), Vector2(11, 14)])
	draw_colored_polygon(body, color)
	draw_polyline(body, color.darkened(0.45), 2.0)
	draw_circle(Vector2(0, -11), 8, Color(0.93, 0.78, 0.62))
	draw_arc(Vector2(0, -12), 7, PI, TAU, 12, color.darkened(0.55), 4.0)  # Haare
	draw_circle(Vector2(-3, -10), 1.2, Color(0.15, 0.1, 0.1))
	draw_circle(Vector2(3, -10), 1.2, Color(0.15, 0.1, 0.1))
