extends Node3D
## Vorläufige 3D-Landschaft aus Grundformen (Low-Poly-Platzhalter). Nimmt die
## Orte aus der 2D-Landschaft (1 Meter = 50 Pixel), damit beide Welten gleich sind.

const SCENERY_2D := preload("res://scripts/art/scenery.gd")
const SCALE := 1.0 / 50.0
const WALL_HEIGHT := 1.6
const PATH_TINT := Color(0.8, 0.74, 0.65)
const TEXTURE_DIR := "res://assets/polyhaven/textures/"
const TEXTURE_METERS := {"forrest_ground_01": 4.0, "cobblestone_floor_01": 2.0, "rough_plaster_broken": 2.0, "weathered_planks": 1.5}  # Meter pro Wiederholung
const SKY_PATH := "res://assets/polyhaven/hdri/kloofendal_48d_partly_cloudy_puresky_2k.hdr"
const BORDER := 98.0  # Spielfeld-Rand: erst hinter dem Wolfsgebiet (Wölfe bis 90 m), steile Hänge davor, unsichtbare Wand
const FOREST_RADIUS := 95.0
const FOREST_TREES := 260
# Häuser aus dem Baukasten: Zellen (2 m), Blickrichtung der Tür (Drehung um y), Stil. Haus-Mitten kommen aus scenery.gd
const KIT_HOUSES := {
	"Inn": {"cells": Vector2i(3, 2), "yaw": 0.0, "style": "Plaster", "shift": Vector3(0, 0, -0.9)},
	"Mill": {"cells": Vector2i(3, 2), "yaw": 0.0, "style": "UnevenBrick", "shift": Vector3(0, 0, -0.6)},
	"Herbs": {"cells": Vector2i(2, 2), "yaw": -PI / 2.0, "style": "Plaster", "shift": Vector3(1.4, 0, 0)},
}


func _ready() -> void:
	CombatObstacles.clear()
	_build_light()
	add_child(Terrain3D.new())
	_build_paths()
	for house: Array in SCENERY_2D.HOUSES:
		_build_house(house)
	_build_forest()
	_build_props()
	_scatter_nature()
	_build_well(Vector3(-1.2, 0, 4.2))
	_add_night_light(Vector3(-1.2, 2.2, 4.2), Color(1.0, 0.75, 0.45))
	_fence(Vector3(-9, 0, 7), Vector3(-3, 0, 9))
	_fence(Vector3(5, 0, 8.5), Vector3(11, 0, 7))
	_fence(Vector3(4, 0, 2.5), Vector3(4, 0, 6.5))
	_build_borders()


func _ground(point: Vector2) -> Vector3:
	return Vector3(point.x * SCALE, 0.0, point.y * SCALE)


var _sun := DirectionalLight3D.new()
var _sky_material: ProceduralSkyMaterial
var _curve: Array = []
var _env := Environment.new()
var _night_lights: Array[OmniLight3D] = []


## Licht und Himmel. Die Effekte (Umgebungsverdunkelung, globale Beleuchtung, Volumennebel, Glow)
## wirken nur mit dem Forward+-Renderer (Standard des Projekts); im Compatibility-Renderer werden sie ignoriert.
func _build_light() -> void:
	_sun.rotation_degrees = Vector3(-42, -35, 0)
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.5
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sun.directional_shadow_max_distance = 70.0
	_sun.light_angular_distance = 0.0
	_sun.light_volumetric_fog_energy = 1.0
	add_child(_sun)
	var sky := Sky.new()
	_sky_material = ProceduralSkyMaterial.new()  # Farben kommen aus data/art/light_curve.json (apply_hour)
	_sky_material.sky_curve = 0.18
	_sky_material.ground_curve = 0.1
	_sky_material.sun_angle_max = 25.0
	_sky_material.sun_curve = 0.08
	sky.sky_material = _sky_material
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 0.8
	_env.ssao_enabled = true
	_env.ssao_radius = 1.6
	_env.ssao_intensity = 1.4
	_env.ssil_enabled = false
	_env.sdfgi_enabled = false  # Art-Bible: kostet Leistung, macht Lecks und Rauschen; Himmel-Ambient plus SSAO reicht
	_env.glow_enabled = true
	_env.glow_intensity = 0.6
	_env.glow_bloom = 0.08
	_env.glow_hdr_threshold = 1.1
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.72, 0.8, 0.9)
	_env.fog_density = 0.003
	_env.fog_aerial_perspective = 0.4
	_env.volumetric_fog_enabled = false
	_env.volumetric_fog_density = 0.006
	_env.volumetric_fog_albedo = Color(0.9, 0.93, 1.0)
	_env.volumetric_fog_length = 60.0
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.12
	_env.adjustment_contrast = 1.06
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)


## Sonne, Himmel, Nebel und Lichter nach Tageszeit (Stunde 0..24): Mittag hoch und hell, Abend orange, Nacht blau und dunkel.
func apply_hour(hour: float) -> void:
	var elevation := sin((hour - 6.0) / 12.0 * PI) * 62.0  # negativ = Nacht
	var day := smoothstep(-4.0, 14.0, elevation)  # 0 Nacht .. 1 Tag
	var low := 1.0 - smoothstep(4.0, 28.0, absf(elevation))  # 1 bei Auf-/Untergang
	if elevation > -2.0:
		_sun.rotation_degrees = Vector3(-clampf(elevation, 3.0, 52.0), 55.0 + (hour - 12.0) * 4.0, 0)
		_sun.light_energy = lerpf(0.05, 1.5, day)
	else:
		_sun.rotation_degrees = Vector3(-35.0, 140.0, 0)  # Mond aus der Gegenrichtung
		_sun.light_energy = 0.18
		_sun.light_color = Color(0.55, 0.65, 1.0)
	_env.background_energy_multiplier = lerpf(0.04, 1.0, day)
	_env.ambient_light_energy = lerpf(0.3, 0.85, day)
	_env.volumetric_fog_albedo = Color(0.3, 0.35, 0.5).lerp(Color(0.9, 0.93, 1.0), day)
	_env.tonemap_exposure = lerpf(1.0, 0.72, day)
	var look := _look(hour)
	if elevation > -2.0:
		_sun.light_color = look["sun"]
	_env.fog_light_color = look["fog"]
	_sky_material.sky_top_color = look["sky_top"]
	_sky_material.sky_horizon_color = look["sky_horizon"]
	_sky_material.ground_horizon_color = (look["sky_horizon"] as Color).darkened(0.25)
	_sky_material.ground_bottom_color = (look["sky_top"] as Color).darkened(0.3)
	_env.adjustment_saturation = look["saturation"]
	var glow := 1.0 - day
	for lamp in _night_lights:
		lamp.light_energy = lerpf(0.0, 2.2, smoothstep(0.1, 0.8, glow))


var forced_hour := -1.0  # Tests und Bilder


func _process(_delta: float) -> void:
	apply_hour(forced_hour if forced_hour >= 0.0 else World.hour())


## Warmes Licht an einer Stelle (brennt nur nachts)
func _add_night_light(at: Vector3, color := Color(1.0, 0.7, 0.4)) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.omni_range = 7.0
	lamp.light_energy = 0.0
	lamp.shadow_enabled = false
	lamp.light_volumetric_fog_energy = 1.5
	add_child(lamp)
	_night_lights.append(lamp)


func _build_paths() -> void:
	for end: Vector2 in SCENERY_2D.PATH_ENDS:
		var to := _ground(end)
		var path := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.68, 0.02, to.length())
		path.mesh = mesh
		path.material_override = _material(PATH_TINT, "cobblestone_floor_01")
		path.position = to / 2.0 + Vector3(0, 0.01, 0)
		path.rotation.y = atan2(to.x, to.z)
		add_child(path)
		_disc(to, 0.44)
	_disc(Vector3.ZERO, 1.2)  # Dorfplatz


func _disc(at: Vector3, radius: float) -> void:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.02
	mesh.radial_segments = 16
	disc.mesh = mesh
	disc.material_override = _material(PATH_TINT, "cobblestone_floor_01")
	disc.position = at + Vector3(0, 0.01, 0)
	add_child(disc)


func _build_house(house: Array) -> void:
	if KitHouse.available() and KIT_HOUSES.has(house[4]):
		var spec: Dictionary = KIT_HOUSES[house[4]]
		KitHouse.build(self, _ground(house[0]) + spec["shift"], spec["cells"], spec["yaw"], spec["style"])
		var cells: Vector2i = spec["cells"]
		var at: Vector3 = _ground(house[0]) + spec["shift"]
		CombatObstacles.add_box(at, Vector2(cells.x * 2.0, cells.y * 2.0) + Vector2(0.6, 0.6), spec["yaw"])
		_add_night_light(at + Vector3(0, 2.4, 0).rotated(Vector3.UP, 0.0) + Basis(Vector3.UP, spec["yaw"]) * Vector3(0, 0, cells.y + 0.6))
		return
	var center := _ground(house[0])
	var size: Vector2 = house[1] * SCALE
	var wall: Color = house[2]
	_box(center + Vector3(0, WALL_HEIGHT / 2.0, 0), Vector3(size.x, WALL_HEIGHT, size.y), wall.lightened(0.15), true, "rough_plaster_broken")
	# Dach: Prisma, Firstrichtung entlang x
	var roof := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(size.y + 0.5, 1.0, size.x + 0.5)
	roof.mesh = prism
	roof.material_override = _material((house[3] as Color).lightened(0.25), "weathered_planks")
	roof.position = center + Vector3(0, WALL_HEIGHT + 0.5, 0)
	roof.rotation.y = PI / 2.0
	add_child(roof)
	_box(center + Vector3(0, 0.3, size.y / 2.0 + 0.05), Vector3(0.44, 0.6, 0.03), wall.darkened(0.55), false)
	_house_details(center, size, wall)
	_add_night_light(center + Vector3(0, 2.0, size.y / 2.0 + 0.9))
	var sign_label := Label3D.new()
	sign_label.text = house[4]
	sign_label.position = center + Vector3(0, WALL_HEIGHT * 0.78, size.y / 2.0 + 0.04)
	sign_label.pixel_size = 0.006
	sign_label.font_size = 40
	sign_label.outline_size = 8
	add_child(sign_label)


func _build_tree(at: Vector3) -> void:
	if _nature_tree(at):
		return
	_mesh_at(_cylinder(0.12, 0.12, 0.9), at + Vector3(0, 0.45, 0), Color(0.6, 0.45, 0.35), "weathered_planks")
	_mesh_at(_cylinder(0.0, 0.65, 1.5), at + Vector3(0, 1.5, 0), Color(0.16, 0.36, 0.2))
	_mesh_at(_cylinder(0.0, 0.48, 1.2), at + Vector3(0, 2.1, 0), Color(0.22, 0.45, 0.24))
	var body := StaticBody3D.new()
	body.position = at + Vector3(0, 1.0, 0)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.25
	cylinder.height = 2.0
	shape.shape = cylinder
	body.add_child(shape)
	add_child(body)


## Unsichtbare Wände am Kartenrand
func _build_borders() -> void:
	# Unsichtbare Wand am Fuß der Hügel; dahinter geht es steil bergauf (Wald, Fels)
	for side in [Vector3(BORDER, 1, 0), Vector3(-BORDER, 1, 0), Vector3(0, 1, BORDER), Vector3(0, 1, -BORDER)]:
		var body := StaticBody3D.new()
		body.position = side
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2, 40, BORDER * 2.0 + 2.0) if side.x != 0 else Vector3(BORDER * 2.0 + 2.0, 40, 2)
		shape.shape = box
		body.add_child(shape)
		add_child(body)


func _box(at: Vector3, size: Vector3, color: Color, blocks: bool, texture := "") -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh_at(mesh, at, color, texture)
	if not blocks:
		return
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	add_child(body)


func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 7
	return mesh


func _mesh_at(mesh: Mesh, at: Vector3, color: Color, texture := "") -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material(color, texture)
	instance.position = at
	add_child(instance)


## Gemalter Look (Art-Bible): Grundfarbe plus eine weiche Rausch-Textur gegen flache Flächen, keine Foto-Texturen.
## Triplanar: braucht keine UV-Koordinaten. Der Textur-Name steuert nur die Kachelgröße (Meter pro Wiederholung).
static var _paint_texture: NoiseTexture2D


func _material(albedo: Color, texture := "") -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = 1.0
	if texture.is_empty():
		return material
	material.albedo_texture = _paint()
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	var repeat := 1.0 / float(TEXTURE_METERS.get(texture, 2.0))
	material.uv1_scale = Vector3(repeat, repeat, repeat)
	return material


static func _paint() -> NoiseTexture2D:
	if _paint_texture == null:
		var noise := FastNoiseLite.new()
		noise.seed = 5
		noise.frequency = 0.04
		noise.fractal_octaves = 3
		_paint_texture = NoiseTexture2D.new()
		_paint_texture.noise = noise
		_paint_texture.seamless = true
		_paint_texture.width = 256
		_paint_texture.height = 256
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.72, 0.72, 0.72))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		_paint_texture.color_ramp = ramp
	return _paint_texture


## Requisiten aus dem Quaternius-Baukasten (CC0), gleicher Stil wie Dorf und Natur: [Pfad, x, z, Drehung in Grad, Kollisionsradius (0 = keine), Größe]
const PROPS := [
	["res://assets/village/Prop_Crate.gltf", -5.9, -2.8, 8, 0.4, 1.0], ["res://assets/village/Prop_Crate.gltf", 6.0, 2.1, -15, 0.4, 1.0],
	["res://assets/village/Prop_Crate.gltf", 6.6, 2.0, 40, 0.4, 0.8], ["res://assets/village/Prop_Crate.gltf", -2.9, -2.9, 20, 0.4, 0.9],
	["res://assets/village/Prop_Wagon.gltf", 5.5, -7.8, 30, 1.2, 1.0],
	["res://assets/nature/DeadTree_1.gltf", -6.5, 5.0, 30, 0.0, 0.7],
	["res://assets/nature/Rock_Medium_1.gltf", -8.0, -6.5, 0, 1.0, 1.8], ["res://assets/nature/Rock_Medium_2.gltf", 9.0, 2.0, 120, 0.6, 1.2],
	["res://assets/nature/Rock_Medium_3.gltf", -9.5, 2.5, 200, 0.6, 1.2], ["res://assets/nature/Rock_Medium_1.gltf", 2.0, -9.0, 75, 0.0, 1.0],
	["res://assets/nature/Pebble_Round_1.gltf", -2.0, 7.0, 0, 0.0, 1.5],
	["res://assets/nature/Fern_1.gltf", -9.0, -4.8, 0, 0.0, 1.0], ["res://assets/nature/Fern_1.gltf", -8.6, -2.4, 90, 0.0, 1.0],
	["res://assets/nature/Fern_1.gltf", -7.6, 1.2, 180, 0.0, 1.0], ["res://assets/nature/Fern_1.gltf", 11.0, 2.2, 30, 0.0, 1.0],
	["res://assets/nature/Fern_1.gltf", 10.8, 8.2, 250, 0.0, 1.0], ["res://assets/nature/Fern_1.gltf", 6.6, 3.6, 0, 0.0, 1.0],
]


func _build_props() -> void:
	for entry: Array in PROPS:
		var path: String = entry[0]
		if not ResourceLoader.exists(path):
			continue
		var model := (load(path) as PackedScene).instantiate() as Node3D
		model.position = Vector3(entry[1], 0.0, entry[2])
		model.rotation_degrees.y = entry[3]
		model.scale = Vector3.ONE * float(entry[5])
		add_child(model)
		if entry[4] > 0.0:
			var body := StaticBody3D.new()
			body.position = model.position + Vector3(0, 0.5, 0)
			var shape := CollisionShape3D.new()
			var cylinder := CylinderShape3D.new()
			cylinder.radius = entry[4]
			cylinder.height = 1.0
			shape.shape = cylinder
			body.add_child(shape)
			add_child(body)


## Details am Haus: Türrahmen, Fenster mit Rahmen, Eckbalken, Schornstein (alles aus Boxen, Holztextur)
func _house_details(center: Vector3, size: Vector2, wall: Color) -> void:
	var wood := Color(0.55, 0.42, 0.3)
	var front := center.z + size.y / 2.0
	# Türrahmen
	_box(Vector3(center.x, 0.34, front + 0.03), Vector3(0.56, 0.68, 0.03), wood.darkened(0.2), false, "weathered_planks")
	# Fenster rechts und links der Tür (dunkles Glas, Rahmen davor)
	for side in [-1.0, 1.0]:
		var x: float = center.x + side * size.x * 0.3
		_box(Vector3(x, WALL_HEIGHT * 0.58, front + 0.02), Vector3(0.5, 0.5, 0.03), wood, false, "weathered_planks")
		_box(Vector3(x, WALL_HEIGHT * 0.58, front + 0.04), Vector3(0.4, 0.4, 0.02), Color(0.12, 0.16, 0.2), false)
		_box(Vector3(x, WALL_HEIGHT * 0.58, front + 0.05), Vector3(0.04, 0.4, 0.02), wood, false, "weathered_planks")
	# Eckbalken
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_box(center + Vector3(corner.x * size.x / 2.0, WALL_HEIGHT / 2.0, corner.y * size.y / 2.0), Vector3(0.14, WALL_HEIGHT, 0.14), wood.darkened(0.15), false, "weathered_planks")
	# Sockel aus Stein
	_box(center + Vector3(0, 0.12, 0), Vector3(size.x + 0.06, 0.24, size.y + 0.06), Color(0.55, 0.53, 0.5), false, "cobblestone_floor_01")
	# Schornstein
	_box(center + Vector3(size.x * 0.3, WALL_HEIGHT + 0.7, -size.y * 0.15), Vector3(0.3, 1.1, 0.3), Color(0.5, 0.45, 0.4), false, "cobblestone_floor_01")


const NATURE_TREES := ["CommonTree_1", "CommonTree_2", "CommonTree_3", "Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_1", "Pine_2", "Pine_3", "Pine_4", "CommonTree_4", "CommonTree_5"]
const NATURE_SMALL := ["Bush_Common", "Bush_Common_Flowers", "Fern_1", "Grass_Common_Tall", "Flower_3_Group", "Flower_4_Group", "Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3", "Mushroom_Common"]


## Baum aus dem Natur-Paket (Quaternius, CC0) mit Stamm-Kollision; false = Paket fehlt
func _nature_tree(at: Vector3, size := 1.0) -> bool:
	var pick: String = NATURE_TREES[int(abs(sin(at.x * 12.9898 + at.z * 78.233) * 43758.5453)) % NATURE_TREES.size()]
	var path := "res://assets/nature/%s.gltf" % pick
	if not ResourceLoader.exists(path):
		return false
	CombatObstacles.add_circle(at.x, at.z, 0.4)
	var tree := (load(path) as PackedScene).instantiate() as Node3D
	tree.position = at
	tree.rotation.y = fmod(at.x * 3.1 + at.z * 1.7, TAU)
	tree.scale = Vector3.ONE * size * (1.0 + 0.2 * sin(at.x * 2.3 + at.z)) * 0.8
	_soften_foliage(tree)
	add_child(tree)
	var body := StaticBody3D.new()
	body.position = at + Vector3(0, 1.0, 0)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.3
	cylinder.height = 2.0
	shape.shape = cylinder
	body.add_child(shape)
	add_child(body)
	var crown := StaticBody3D.new()
	crown.collision_layer = 128
	crown.collision_mask = 0
	crown.position = at + Vector3(0, 3.6 * tree.scale.x, 0)
	var crown_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.6 * tree.scale.x
	crown_shape.shape = sphere
	crown.add_child(crown_shape)
	add_child(crown)
	return true


## Büsche, Gras, Blumen und Steine locker verstreut (deterministisch, ohne Kollision)
func _scatter_nature() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for i in 90:
		var at := Vector3(rng.randf_range(-19, 19), 0, rng.randf_range(-19, 19))
		if at.length() < 3.0 or _near_house(at):
			continue
		var kind: String = NATURE_SMALL[rng.randi() % NATURE_SMALL.size()]
		if kind.begins_with("Rock") and at.length() < 9.0:
			continue
		if at.distance_to(Vector3(-1.2, 0, 4.2)) < 3.0:
			continue
		var path := "res://assets/nature/%s.gltf" % kind
		if not ResourceLoader.exists(path):
			return
		var node := (load(path) as PackedScene).instantiate() as Node3D
		node.position = at
		node.rotation.y = rng.randf() * TAU
		node.scale = Vector3.ONE * rng.randf_range(0.8, 1.3) * (0.5 if kind.begins_with("Rock") else 1.0)
		add_child(node)


func _near_house(at: Vector3) -> bool:
	for house: Array in SCENERY_2D.HOUSES:
		if (_ground(house[0]) - at).length() < 5.0:
			return true
	return false


## Zaunstücke (Baukasten, 2 m je Teil) entlang einer Linie; Kollision als dünne Box
func _fence(from: Vector3, to: Vector3) -> void:
	var path := "res://assets/village/Prop_WoodenFence_Single.gltf"
	if not ResourceLoader.exists(path):
		return
	var scene := load(path) as PackedScene
	var length := from.distance_to(to)
	var yaw := atan2(to.x - from.x, to.z - from.z) - PI / 2.0
	var count := int(length / 2.0)
	var step := (to - from) / maxf(count, 1)
	for i in count:
		var piece := scene.instantiate() as Node3D
		piece.position = from + step * (i + 0.5)
		piece.rotation.y = yaw
		piece.scale = Vector3(step.length() / 2.06, 1.0, 1.0)
		add_child(piece)
	for k in range(count + 1):
		var p := from + step * k
		CombatObstacles.add_circle(p.x, p.z, 0.45)
	var body := StaticBody3D.new()
	body.position = (from + to) / 2.0 + Vector3(0, 0.4, 0)
	body.rotation.y = yaw
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length, 0.8, 0.2)
	shape.shape = box
	body.add_child(shape)
	add_child(body)


## Brunnen aus Grundformen (Steinring, Wasser, Dach auf zwei Pfosten) auf dem Dorfplatz
func _build_well(at: Vector3) -> void:
	var stone := Color(0.55, 0.55, 0.56)
	CombatObstacles.add_circle(at.x, at.z, 0.9)
	_mesh_at(_cylinder(0.75, 0.8, 0.9), at + Vector3(0, 0.45, 0), stone, "cobblestone_floor_01")
	_mesh_at(_cylinder(0.6, 0.6, 0.02), at + Vector3(0, 0.88, 0), Color(0.18, 0.35, 0.5))
	for side in [-0.7, 0.7]:
		_mesh_at(_cylinder(0.07, 0.07, 2.0), at + Vector3(side, 1.4, 0), Color(0.5, 0.35, 0.22), "weathered_planks")
	_mesh_at(_cylinder(0.0, 1.15, 0.6), at + Vector3(0, 2.7, 0), Color(0.62, 0.27, 0.22))
	var body := StaticBody3D.new()
	body.position = at + Vector3(0, 0.5, 0)
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.85
	cyl.height = 1.0
	shape.shape = cyl
	body.add_child(shape)
	add_child(body)


## Wald: Ring aus Bäumen, Büschen und Felsen auf den Hängen (deterministisch, damit alle Spieler dieselbe Welt sehen).
## Auf dem Dorfplatz stehen nur wenige gesetzte Bäume. Höhe aus Terrain3D.
func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	add_child(FloraView.new())  # Wald kommt aus dem Weltzustand (Ecology)
	# einige gesetzte Bäume am Dorfrand (außerhalb des Platzes)
	for spot: Vector2 in [Vector2(-13, -9), Vector2(14, 12), Vector2(-15, 10), Vector2(16, -6), Vector2(0, -15), Vector2(-8, 16)]:
		_nature_tree(Vector3(spot.x, 0.0, spot.y), rng.randf_range(0.8, 1.0))
	for i in 140:
		var x := rng.randf_range(-FOREST_RADIUS, FOREST_RADIUS)
		var z := rng.randf_range(-FOREST_RADIUS, FOREST_RADIUS)
		var d := Terrain3D.ring_distance(x, z)
		if d < 24.0 or d > FOREST_RADIUS:
			continue
		var kind: String = NATURE_SMALL[rng.randi() % NATURE_SMALL.size()]
		var scale := rng.randf_range(0.9, 1.6) * (1.8 if kind.begins_with("Rock") else 1.0)
		_place_small(kind, Vector3(x, Terrain3D.height(x, z), z), scale, rng.randf() * TAU)


func _place_small(kind: String, at: Vector3, size: float, yaw: float) -> void:
	var path := "res://assets/nature/%s.gltf" % kind
	if not ResourceLoader.exists(path):
		return
	var node := (load(path) as PackedScene).instantiate() as Node3D
	node.position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE * size
	add_child(node)


## Laub von beiden Seiten und weich beleuchtet (Lambert-Wrap), damit Kronen von innen nicht schwarz werden
func _soften_foliage(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for surface in mesh.get_surface_count():
			var material := mesh.surface_get_material(surface) as StandardMaterial3D
			if material == null:
				continue
			var copy := material.duplicate() as StandardMaterial3D
			copy.cull_mode = BaseMaterial3D.CULL_DISABLED
			if "Leaves" in str(material.resource_name):
				copy.vertex_color_use_as_albedo = false  # Art-Bible: einheitlich gruenes Laub, kein Herbstrot aus den Vertexfarben
			copy.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			(node as MeshInstance3D).set_surface_override_material(surface, copy)


## Farben der Tageszeit aus der Licht-Palette (data/art/light_curve.json), weich zwischen den Stützstellen
func _look(hour: float) -> Dictionary:
	if _curve.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/art/light_curve.json"))
		_curve = (parsed as Dictionary)["keys"]
	var h := fposmod(hour, 24.0)
	var before: Dictionary = _curve[_curve.size() - 1]
	var after: Dictionary = _curve[0]
	var before_hour := float(before["hour"]) - 24.0
	var after_hour := float(after["hour"]) + 24.0
	for i in _curve.size():
		if float(_curve[i]["hour"]) <= h:
			before = _curve[i]
			before_hour = float(before["hour"])
			after = _curve[(i + 1) % _curve.size()]
			after_hour = float(after["hour"]) + (24.0 if (i + 1) % _curve.size() == 0 else 0.0)
	var t := clampf((h - before_hour) / maxf(after_hour - before_hour, 0.001), 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	var result := {}
	for key: String in ["sky_top", "sky_horizon", "fog", "sun"]:
		var a: Array = before[key]
		var b: Array = after[key]
		result[key] = Color(a[0], a[1], a[2]).lerp(Color(b[0], b[1], b[2]), t)
	result["saturation"] = lerpf(float(before["saturation"]), float(after["saturation"]), t)
	return result
