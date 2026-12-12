class_name CombatObstacles
extends RefCounted
## Feste Hindernisse für die Gegner-Bewegung als Kreise (x, z, Radius). Die Szene trägt sie ein,
## die Kampf-Simulation liest sie. So bleibt die Simulation ohne Szene testbar.

static var list: Array[Vector3] = []


static func clear() -> void:
	list.clear()


static func add_circle(x: float, z: float, radius: float) -> void:
	list.append(Vector3(x, z, radius))


## Rechteck (Mitte, Größe, Drehung um y) als Reihe von Kreisen
static func add_box(center: Vector3, size: Vector2, yaw: float, step := 1.2) -> void:
	var cols := maxi(1, ceili(size.x / step))
	var rows := maxi(1, ceili(size.y / step))
	for i in cols + 1:
		for j in rows + 1:
			var local := Vector2(-size.x / 2.0 + size.x * i / cols, -size.y / 2.0 + size.y * j / rows)
			var rotated := local.rotated(-yaw)
			add_circle(center.x + rotated.x, center.z + rotated.y, step * 0.75)


## Kreis an dieser Stelle wieder entfernen (z. B. gefällter Baum)
static func remove_circle(x: float, z: float) -> void:
	for i in list.size():
		if absf(list[i].x - x) < 0.01 and absf(list[i].y - z) < 0.01:
			list.remove_at(i)
			return
