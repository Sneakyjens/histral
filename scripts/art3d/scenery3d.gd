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
const BORDER := 36.0  # Spielfeld-Rand: ab hier Hänge, unsichtbare Wand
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
	if ResourceLoader.exists(SKY_PATH):
		var panorama := PanoramaSkyMaterial.new()
		panorama.panorama = load(SKY_PATH)
		sky.sky_material = panorama
	else:
		var sky_material := ProceduralSkyMaterial.new()
		sky_material.sky_top_color = Color(0.25, 0.45, 0.8)
		sky_material.sky_horizon_color = Color(0.7, 0.8, 0.9)
		sky_material.ground_horizon_color = Color(0.6, 0.65, 0.6)
		sky.sky_material = sky_material
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 0.8
	_env.ssao_enabled = true
	_env.ssao_radius = 1.6
	_env.ssao_intensity = 1.4
	_env.ssil_enabled = false
	_env.sdfgi_enabled = true
	_env.sdfgi_use_occlusion = false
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
		_sun.light_color = Color(1.0, 0.95, 0.85).lerp(Color(1.0, 0.55, 0.3), low)
	else:
		_sun.rotation_degrees = Vector3(-35.0, 140.0, 0)  # Mond aus der Gegenrichtung
		_sun.light_energy = 0.18
		_sun.light_color = Color(0.55, 0.65, 1.0)
	_env.background_energy_multiplier = lerpf(0.04, 1.0, day)
	_env.ambient_light_energy = lerpf(0.35, 1.7, day)
	_env.fog_light_color = Color(0.1, 0.13, 0.22).lerp(Color(0.72, 0.8, 0.9), day).lerp(Color(0.95, 0.65, 0.45), low * 0.5)
	_env.volumetric_fog_albedo = Color(0.3, 0.35, 0.5).lerp(Color(0.9, 0.93, 1.0), day)
	_env.tonemap_exposure = lerpf(1.1, 0.8, day)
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


## Einfarbig, oder mit Poly-Haven-Textur (Farbe, Normalen, Rauheit), falls vorhanden.
## Triplanar: Die Textur braucht keine UV-Koordinaten und passt auf jede Form.
func _material(albedo: Color, texture := "") -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = 1.0
	var diffuse := "%s%s/%s_diff_1k.jpg" % [TEXTURE_DIR, texture, texture]
	if texture.is_empty() or not ResourceLoader.exists(diffuse):
		return material
	material.albedo_texture = load(diffuse)
	material.normal_enabled = true
	material.normal_texture = load("%s%s/%s_nor_1k.jpg" % [TEXTURE_DIR, texture, texture])
	material.roughness_texture = load("%s%s/%s_rough_1k.jpg" % [TEXTURE_DIR, texture, texture])
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	var repeat := 1.0 / float(TEXTURE_METERS.get(texture, 2.0))
	material.uv1_scale = Vector3(repeat, repeat, repeat)
	return material


## Poly-Haven-Modelle (CC0) aus assets/polyhaven/models: [Name, x, z, Drehung in Grad, Radius für Kollision (0 = keine)]
const MODEL_DIR := "res://assets/polyhaven/models/%s/%s.gltf"
const PROPS := [
	["wooden_barrels_01", -2.9, -2.9, 20, 0.5], ["wooden_crate_01", -5.9, -2.8, 8, 0.35], ["wooden_bucket_01", -5.3, -2.5, 0, 0.0],
	["wooden_crate_02", 6.0, 2.1, -15, 0.35], ["wooden_crate_01", 6.5, 1.9, 40, 0.35], ["wooden_bucket_01", 4.1, 2.2, 0, 0.0],
	["wine_barrel_01", 8.6, -6.6, 0, 0.45], ["wooden_crate_02", 5.8, -6.7, 25, 0.35],
	["painted_wooden_bench", 1.2, -1.9, 0, 0.0], ["wooden_lantern_01", -1.0, 1.3, 0, 0.0],
	["tree_stump_01", -2.4, 4.0, 0, 0.4], ["tree_stump_02", 3.5, 5.5, 70, 0.4], ["dead_tree_trunk_02", -6.5, 5.0, 30, 0.0],
	["boulder_01", -8.0, -6.5, 0, 1.0], ["rock_07", 9.0, 2.0, 120, 0.6], ["rock_09", -9.5, 2.5, 200, 0.6],
	["rock_moss_set_01", 2.0, -9.0, 0, 0.0], ["stone_01", -2.0, 7.0, 0, 0.4],
	["fern_02", -9.0, -4.8, 0, 0.0], ["fern_02", -8.6, -2.4, 90, 0.0], ["fern_02", -7.6, 1.2, 180, 0.0],
	["fern_02", 11.0, 2.2, 30, 0.0], ["fern_02", 10.8, 8.2, 250, 0.0], ["fern_02", 6.6, 3.6, 0, 0.0],
]


func _build_props() -> void:
	for entry: Array in PROPS:
		var path := MODEL_DIR % [entry[0], entry[0]]
		if not ResourceLoader.exists(path):
			continue
		var model := (load(path) as PackedScene).instantiate() as Node3D
		model.position = Vector3(entry[1], 0.0, entry[2])
		model.rotation_degrees.y = entry[3]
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


const NATURE_TREES := ["CommonTree_1", "CommonTree_2", "CommonTree_3", "Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_1", "Pine_2", "Pine_3", "Pine_4", "CommonTree_4", "TwistedTree_1"]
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
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < FOREST_TREES and tries < 6000:
		tries += 1
		var x := rng.randf_range(-FOREST_RADIUS, FOREST_RADIUS)
		var z := rng.randf_range(-FOREST_RADIUS, FOREST_RADIUS)
		var d := Terrain3D.ring_distance(x, z)
		if d < 25.0 or d > FOREST_RADIUS or Terrain3D.slope(x, z) > 0.9:
			continue  # Dorf bleibt frei, nicht an Steilwänden
		var density := 0.35 + 0.65 * smoothstep(25.0, 45.0, d)
		if rng.randf() > density:
			continue
		var at := Vector2(x, z)
		var crowded := false
		for other in placed:
			if other.distance_squared_to(at) < 12.0:
				crowded = true
				break
		if crowded:
			continue
		placed.append(at)
		_nature_tree(Vector3(x, Terrain3D.height(x, z), z), rng.randf_range(0.85, 1.35))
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
			copy.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			(node as MeshInstance3D).set_surface_override_material(surface, copy)
