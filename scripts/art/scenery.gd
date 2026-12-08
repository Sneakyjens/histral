extends Node2D
## Vorläufige Landschaft: Wege, Häuser, Bäume. Gezeichnet statt Grafikdateien,
## bis der Grafikstil entschieden ist. Häuser und Stämme blockieren.

# Mitte, Größe, Wandfarbe, Dachfarbe, Schild
const HOUSES := [
	[Vector2(-220, -200), Vector2(150, 80), Color(0.82, 0.7, 0.52), Color(0.62, 0.27, 0.25), "Inn"],
	[Vector2(360, -372), Vector2(120, 90), Color(0.72, 0.68, 0.6), Color(0.36, 0.27, 0.2), "Mill"],
	[Vector2(250, 60), Vector2(80, 60), Color(0.6, 0.48, 0.34), Color(0.3, 0.42, 0.28), "Herbs"],
]
const TREES := [
	Vector2(-480, -260), Vector2(-430, -120), Vector2(-520, 60), Vector2(-390, 330), Vector2(-80, 360),
	Vector2(120, 300), Vector2(560, 100), Vector2(620, -120), Vector2(540, -420), Vector2(60, -380),
	Vector2(-60, -330), Vector2(-620, -420), Vector2(700, 420), Vector2(-700, 250), Vector2(330, 180),
]
const PATH_ENDS := [Vector2(-220, -90), Vector2(360, -255), Vector2(160, 80), Vector2(-120, 520)]
const PATH_COLOR := Color(0.62, 0.52, 0.36)


func _ready() -> void:
	for house: Array in HOUSES:
		_block(house[0], house[1])
		var sign_label := Label.new()
		sign_label.text = house[4]
		sign_label.position = house[0] + Vector2(-40, -6)
		sign_label.size = Vector2(80, 20)
		sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(sign_label)
	for tree: Vector2 in TREES:
		_block(tree + Vector2(0, 14), Vector2(16, 16))


func _draw() -> void:
	for end: Vector2 in PATH_ENDS:
		draw_line(Vector2.ZERO, end, PATH_COLOR, 34.0)
		draw_circle(end, 22, PATH_COLOR)
	draw_circle(Vector2.ZERO, 60, PATH_COLOR)  # Dorfplatz
	for house: Array in HOUSES:
		_draw_house(house[0], house[1], house[2], house[3])
	for tree: Vector2 in TREES:
		draw_rect(Rect2(tree + Vector2(-6, 0), Vector2(12, 24)), Color(0.36, 0.25, 0.15))
		draw_circle(tree + Vector2(0, -10), 28, Color(0.16, 0.36, 0.2))
		draw_circle(tree + Vector2(-8, -18), 18, Color(0.22, 0.45, 0.24))


func _draw_house(center: Vector2, size: Vector2, wall: Color, roof: Color) -> void:
	var half := size / 2.0
	draw_rect(Rect2(center - half, size), wall)
	var eaves := center.y - half.y + size.y * 0.25
	draw_colored_polygon(PackedVector2Array([
		Vector2(center.x - half.x - 12, eaves), Vector2(center.x, center.y - half.y - 36),
		Vector2(center.x + half.x + 12, eaves),
	]), roof)
	draw_rect(Rect2(center.x - 11, center.y + half.y - 30, 22, 30), wall.darkened(0.55))


func _block(at: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = at
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	body.add_child(shape)
	add_child(body)
