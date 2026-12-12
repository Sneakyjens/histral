class_name Terrain3D
extends Node3D
## Gelände: ein Talkessel. Im Kern (Dorf, Wolfsplätze) ist es flach (Höhe 0), dahinter steigen Hügel auf und weit außen ein
## Gebirge, das den Horizont schließt. Höhe ist eine reine Funktion (x, z), damit Bäume, Felsen und Tests sie nutzen können.
## Mesh mit Triplanar-Bodentextur, Farbvariation (Gras, trockenes Gras, Erde, Fels nach Steilheit) und Kollision.

const CORE := 22.0  # bis hier flach (Chebyshev-artig, passt zum Dorf)
const HILLS_END := 50.0  # hier haben die Hügel ihre erste Höhe erreicht
const SIZE := 360.0  # Kantenlänge des Geländes
const CELL := 2.0

static var _noise_a: FastNoiseLite
static var _noise_b: FastNoiseLite


static func _noises() -> void:
	if _noise_a != null:
		return
	_noise_a = FastNoiseLite.new()
	_noise_a.seed = 11
	_noise_a.frequency = 0.018
	_noise_b = FastNoiseLite.new()
	_noise_b.seed = 23
	_noise_b.frequency = 0.07


## Abstand vom Kern in "Quadrat-Rundung": kein Kreis, damit die Dorfecken flach bleiben
static func ring_distance(x: float, z: float) -> float:
	return pow(pow(absf(x), 4.0) + pow(absf(z), 4.0), 0.25)


static func height(x: float, z: float) -> float:
	_noises()
	var d := ring_distance(x, z)
	var rise := smoothstep(CORE, HILLS_END, d)
	var h := rise * 9.0
	h += _noise_a.get_noise_2d(x, z) * 5.0 * smoothstep(CORE, 36.0, d)
	h += _noise_b.get_noise_2d(x, z) * 1.2 * smoothstep(CORE + 4.0, 44.0, d)
	h += smoothstep(70.0, 150.0, d) * (26.0 + 14.0 * (_noise_a.get_noise_2d(x * 0.6 + 40.0, z * 0.6) + 1.0))
	return h


static func slope(x: float, z: float) -> float:
	var e := 1.0
	return Vector2(height(x + e, z) - height(x - e, z), height(x, z + e) - height(x, z - e)).length() / (2.0 * e)


func _ready() -> void:
	var count := int(SIZE / CELL)
	var half := SIZE / 2.0
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for iz in count + 1:
		for ix in count + 1:
			var x := -half + ix * CELL
			var z := -half + iz * CELL
			var y := height(x, z)
			vertices.append(Vector3(x, y, z))
			normals.append(Vector3(height(x - 1.0, z) - height(x + 1.0, z), 2.0, height(x, z - 1.0) - height(x, z + 1.0)).normalized())
			colors.append(_tint(x, z, y))
	for iz in count:
		for ix in count:
			var a := iz * (count + 1) + ix
			var b := a + 1
			var c := a + count + 1
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material())
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # Gelände wirft keine Schatten auf sich (spart Kosten)
	add_child(instance)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)


## Farbe nach Ort: sattes Gras, trockene Flecken, Erde an Wegen, Fels an Steilhängen, dunkler in der Ferne
static func _tint(x: float, z: float, y: float) -> Color:
	_noises()
	var grass := Color(0.62, 0.78, 0.45)
	var dry := Color(0.82, 0.78, 0.46)
	var rock := Color(0.62, 0.6, 0.56)
	var patch := smoothstep(0.1, 0.6, _noise_b.get_noise_2d(x * 1.7 + 90.0, z * 1.7))
	var color := grass.lerp(dry, patch * 0.7)
	color = color.lerp(rock, smoothstep(0.35, 0.8, slope(x, z)))
	color = color.lerp(Color(0.5, 0.58, 0.55), smoothstep(30.0, 90.0, y) * 0.5)  # hohe Lagen kühler
	return color


static func _material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true  # Farben sind als sRGB gedacht, sonst wirkt der Boden ausgewaschen
	material.roughness = 1.0
	# gemalter Look: weiche Rausch-Textur statt Foto-Boden (Art-Bible), große Kachel gegen sichtbare Wiederholung
	material.albedo_texture = _ground_noise()
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.07, 0.07, 0.07)
	return material


static func _ground_noise() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.03
	noise.fractal_octaves = 4
	var texture := NoiseTexture2D.new()
	texture.noise = noise
	texture.seamless = true
	texture.width = 512
	texture.height = 512
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.74, 0.76, 0.7))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	texture.color_ramp = ramp
	return texture
