class_name Hamlet
extends RefCounted
## Stonefold: der Weiler im Südwesten desselben Tals und der Weg dorthin.
## Nur Geografie, ohne Zustand. Gelände, Wald, Tiere, Kampf und Karte fragen hier nach.

const NAME := "Stonefold"
const CENTER := Vector2(-46, 46)
const LEVEL := 9.0  # Höhe des ebenen Platzes
const FLAT := 13.0
const EDGE := 22.0
const SAFE := 11.0  # hier greifen Wölfe niemanden an
const HALF_WIDTH := 0.95
const AREA := Rect2(-72, 5, 82, 67)  # außerhalb gibt es weder Weg noch Weiler
const BENDS := [Vector2(-1.5, 13), Vector2(-2.6, 19), Vector2(-8, 25), Vector2(-17, 28.5), Vector2(-26, 33), Vector2(-33, 40), Vector2(-40, 44.4)]
const DAIRY := Vector2(-50.5, 40.5)
const SHED := Vector2(-42.2, 40.4)
const FOLD := Rect2(-52, 50, 10, 7)
const MARKET := Vector2(1.1, 6.0)  # Tess' Platz im Dorf
const HOUSES := [Rect2(-53.6, 38.4, 6.2, 4.2), Rect2(-44.9, 38.5, 5.4, 3.8)]
const YARD := [Vector3(-46, 45, 3.4), Vector3(-50.5, 43.4, 1.2), Vector3(-42.4, 43.4, 1.7), Vector3(-47, 48.4, 1.6)]  # x, z, Radius

static var _points := PackedVector2Array()
static var _along := PackedFloat32Array()  # Anteil der Strecke, 0 im Dorf, 1 im Weiler


## Geglätteter Verlauf in Stücken von etwa 2,5 m
static func road() -> PackedVector2Array:
	if not _points.is_empty():
		return _points
	var line := PackedVector2Array()
	for i in BENDS.size() - 1:
		var a: Vector2 = BENDS[maxi(i - 1, 0)]
		var d: Vector2 = BENDS[mini(i + 2, BENDS.size() - 1)]
		var steps := maxi(2, roundi((BENDS[i] as Vector2).distance_to(BENDS[i + 1]) / 2.5))
		for k in steps:
			line.append((BENDS[i] as Vector2).cubic_interpolate(BENDS[i + 1], a, d, float(k) / steps))
	line.append(BENDS[-1])
	var length := 0.0
	var marks := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		length += line[i - 1].distance_to(line[i])
		marks.append(length)
	for i in marks.size():
		marks[i] /= length
	_along = marks
	_points = line
	return line


## Abstand zur Wegmitte und Anteil der Strecke
static func nearest(p: Vector2) -> Vector2:
	var line := road()
	var best := INF
	var along := 0.0
	for i in line.size() - 1:
		var span := line[i + 1] - line[i]
		var t := clampf((p - line[i]).dot(span) / span.length_squared(), 0.0, 1.0)
		var d := p.distance_squared_to(line[i] + span * t)
		if d < best:
			best = d
			along = lerpf(_along[i], _along[i + 1], t)
	return Vector2(sqrt(best), along)


## Weg als Rampe, Weiler als Ebene, ringsum weich ins Gelände
static func shape(x: float, z: float, h: float) -> float:
	var p := Vector2(x, z)
	if not AREA.has_point(p):
		return h
	var near := nearest(p)
	if near.x < 9.0:
		h = lerpf(h, LEVEL * smoothstep(0.04, 0.96, near.y), 1.0 - smoothstep(1.7, 9.0, near.x))
	return lerpf(h, LEVEL, 1.0 - smoothstep(FLAT, EDGE, p.distance_to(CENTER)))


## Negativ auf Weg, Hof und unter Häusern
static func edge(p: Vector2) -> float:
	if not AREA.has_point(p):
		return INF
	for house: Rect2 in HOUSES:
		if house.has_point(p):
			return -1.0
	var best := nearest(p).x - HALF_WIDTH
	for spot: Vector3 in YARD:
		best = minf(best, p.distance_to(Vector2(spot.x, spot.y)) - spot.z)
	return best


## Kein Platz für Bäume, Felsen und streunende Wölfe
static func settled(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	return AREA.has_point(p) and (p.distance_to(CENTER) < 17.0 or nearest(p).x < 3.2)


static func is_safe(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(CENTER) < SAFE


static func at(p: Vector2) -> Vector3:
	return Vector3(p.x, Terrain3D.base_height(p.x, p.y), p.y)


## Strecke einer Person vom Platz "home" bis zum Dorfplatz
static func route(home: Vector3) -> Array:
	var points := [home]
	var line := road()
	for i in range(line.size() - 1, -1, -1):
		points.append(at(line[i]))
	points.append(at(Vector2(0.3, 9.0)))
	points.append(at(MARKET))
	return points


static var _mask: ImageTexture
const MASK := Rect2(-66, 8, 72, 72)
const MASK_CELLS := 288


## 1 = Wiese, 0 = Weg. Boden und Gras lesen dieselbe Karte.
static func mask() -> ImageTexture:
	if _mask != null:
		return _mask
	var cell := MASK.size.x / MASK_CELLS
	var image := Image.create(MASK_CELLS, MASK_CELLS, false, Image.FORMAT_R8)
	image.fill(Color.WHITE)
	var spots := []
	for point in road():
		spots.append(Rect2(point, Vector2.ZERO).grow(3.4))
	for spot: Vector3 in YARD:
		spots.append(Rect2(Vector2(spot.x, spot.y), Vector2.ZERO).grow(spot.z + 1.2))
	for house: Rect2 in HOUSES:
		spots.append(house.grow(0.3))
	var done := {}
	for spot: Rect2 in spots:
		var from := Vector2i(((spot.position - MASK.position) / cell).floor()).clampi(1, MASK_CELLS - 2)
		var to := Vector2i(((spot.end - MASK.position) / cell).ceil()).clampi(1, MASK_CELLS - 2)
		for row in range(from.y, to.y + 1):
			for col in range(from.x, to.x + 1):
				var key := row * MASK_CELLS + col
				if done.has(key):
					continue
				done[key] = true
				var open := smoothstep(-0.25, 0.75, edge(MASK.position + Vector2(col + 0.5, row + 0.5) * cell))
				image.set_pixel(col, row, Color(open, 0, 0))
	_mask = ImageTexture.create_from_image(image)
	return _mask


static func paint(material: ShaderMaterial) -> void:
	if DisplayServer.get_name() == "headless":
		return
	material.set_shader_parameter("roads", mask())
	material.set_shader_parameter("roads_at", MASK.position)
	material.set_shader_parameter("roads_span", MASK.size.x)
