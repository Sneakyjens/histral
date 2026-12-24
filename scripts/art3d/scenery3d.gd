extends Node3D
## Dorf und Umgebung. Die Grundpositionen sind mit dem 2D-Prototyp geteilt.
var _craft := preload("res://scripts/art3d/village_craft.gd").new()

const CraftMesh := preload("res://scripts/art3d/village_mesh.gd")
const SCENERY_2D := preload("res://scripts/art/scenery.gd")
const SCALE := 1.0 / 50.0
const WALL_HEIGHT := 1.6
const TEXTURE_DIR := "res://assets/polyhaven/textures/"
const TEXTURE_METERS := {"forrest_ground_01": 4.0, "cobblestone_floor_01": 2.0, "rough_plaster_broken": 2.0, "weathered_planks": 1.5}  # Meter pro Wiederholung
const SKY_PATH := "res://assets/polyhaven/hdri/kloofendal_48d_partly_cloudy_puresky_2k.hdr"
const BORDER := 98.0  # Spielfeld-Rand: erst hinter dem Wolfsgebiet (Wölfe bis 90 m), steile Hänge davor, unsichtbare Wand
const FOREST_RADIUS := 95.0
const FOREST_TREES := 260
# Häuser aus dem Baukasten: Zellen (2 m), Blickrichtung der Tür (Drehung um y), Stil. Haus-Mitten kommen aus scenery.gd
const KIT_HOUSES := {
	"Inn": {"cells": Vector2i(3, 2), "yaw": 0.0, "shift": Vector3(0, 0, -0.9)},
	"Mill": {"cells": Vector2i(3, 2), "yaw": 0.0, "shift": Vector3(0, 0, -0.6)},
	"Herbs": {"cells": Vector2i(2, 2), "yaw": -PI / 2.0, "shift": Vector3(1.4, 0, 0)},
}


func _ready() -> void:
	CombatObstacles.clear()
	_build_light()
	add_child(Terrain3D.new())
	for house: Array in SCENERY_2D.HOUSES:
		_build_house(house)
	_build_forest()
	_grove()
	_build_props()
	add_child(_craft)
	add_child(preload("res://scripts/art3d/wildflowers.gd").new())
	_build_well(Terrain3D.WELL)
	_add_night_light(Terrain3D.WELL + Vector3.UP * 2.2, Color(1.0, 0.75, 0.45))
	_fence(Vector3(-9, 0, 7), Vector3(-3, 0, 9))
	_fence(Vector3(5, 0, 8.5), Vector3(11, 0, 7))
	_fence(Vector3(4, 0, 2.5), Vector3(4, 0, 6.5))
	var hamlet := preload("res://scripts/art3d/hamlet_view.gd").new()
	add_child(hamlet)
	hamlet.build(self)
	add_child(preload("res://scripts/art3d/den_view.gd").new())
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
	_sun.shadow_blur = 1.8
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
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_sky_contribution = 0.55
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 0.8
	_env.ssao_enabled = true
	_env.ssao_radius = 0.85
	_env.ssao_intensity = 1.95
	_env.ssil_enabled = false
	_env.sdfgi_enabled = false  # Art-Bible: kostet Leistung, macht Lecks und Rauschen; Himmel-Ambient plus SSAO reicht
	_env.glow_enabled = true
	_env.glow_intensity = 0.42
	_env.glow_bloom = 0.025
	_env.glow_hdr_threshold = 1.1
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.72, 0.8, 0.9)
	_env.fog_density = 0.0065
	_env.fog_aerial_perspective = 0.4
	_env.volumetric_fog_enabled = false
	_env.volumetric_fog_density = 0.006
	_env.volumetric_fog_albedo = Color(0.9, 0.93, 1.0)
	_env.volumetric_fog_length = 60.0
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.12
	_env.adjustment_contrast = 1.035
	var world := WorldEnvironment.new()
	world.environment = _env
	add_child(world)


## Sonne, Himmel, Nebel und Lichter nach Tageszeit (Stunde 0..24): Mittag hoch und hell, Abend orange, Nacht blau und dunkel.
func apply_hour(hour: float) -> void:
	var elevation := sin((hour - 6.0) / 12.0 * PI) * 62.0  # negativ = Nacht
	var day := smoothstep(-4.0, 14.0, elevation)  # 0 Nacht .. 1 Tag
	var low := 1.0 - smoothstep(4.0, 28.0, absf(elevation))  # 1 bei Auf-/Untergang
	if elevation > -2.0:
		_sun.rotation_degrees = Vector3(-clampf(elevation, 3.0, 52.0), -25.0 + (hour - 12.0) * 6.0, 0)
		_sun.light_energy = lerpf(0.05, 1.32, day)
	else:
		_sun.rotation_degrees = Vector3(-35.0, 140.0, 0)  # Mond aus der Gegenrichtung
		_sun.light_energy = 0.18
		_sun.light_color = Color(0.55, 0.65, 1.0)
	_env.background_energy_multiplier = lerpf(0.28, 0.92, day)
	_env.ambient_light_color = Color("8495c5").lerp(Color("d4e4ff"), day)
	_env.ambient_light_energy = lerpf(0.35, 0.51, day)
	_env.volumetric_fog_albedo = Color(0.3, 0.35, 0.5).lerp(Color(0.9, 0.93, 1.0), day)
	_env.tonemap_exposure = lerpf(0.94, 0.665, day)
	var look := _look(hour)
	if elevation > -2.0:
		_sun.light_color = look["sun"]
	_env.fog_light_color = look["fog"]
	_sky_material.sky_top_color = look["sky_top"]
	_sky_material.sky_horizon_color = look["sky_horizon"]
	_sky_material.ground_horizon_color = (look["sky_horizon"] as Color).darkened(0.25)
	_sky_material.ground_bottom_color = (look["sky_top"] as Color).darkened(0.3)
	_env.adjustment_saturation = float(look["saturation"]) * 0.88
	_craft.set_daylight(day)
	CraftMesh.surface("glass").emission_energy_multiplier = lerpf(1.65, 0.045, day)
	var glow := 1.0 - day
	for lamp in _night_lights:
		lamp.light_energy = lerpf(0.11, 1.68, smoothstep(0.1, 0.8, glow))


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


func _build_house(house: Array) -> void:
	if KIT_HOUSES.has(house[4]):
		var spec: Dictionary = KIT_HOUSES[house[4]]
		KitHouse.build(self, _ground(house[0]) + spec["shift"], spec["cells"], spec["yaw"], house[4])
		var cells: Vector2i = spec["cells"]
		var at: Vector3 = _ground(house[0]) + spec["shift"]
		CombatObstacles.add_box(at, Vector2(cells.x * 2.0, cells.y * 2.0) + Vector2(0.6, 0.6), spec["yaw"])
		_add_night_light(at + Basis(Vector3.UP, spec["yaw"]) * Vector3(0.62, 2.08, cells.y + 1.52))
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
		box.size = Vector3(2, 120, BORDER * 2.0 + 2.0) if side.x != 0 else Vector3(BORDER * 2.0 + 2.0, 120, 2)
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


func _mesh_at(mesh: Mesh, at: Vector3, color: Color, texture := "") -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material(color, texture)
	instance.position = at
	add_child(instance)
	return instance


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


## Poly-Haven-Requisiten. Modell, X, Z, Winkel, Kollisionsradius und Maßstab.
const PROPS := [
	["wine_barrel_01",-7.35,-2.31,18,0.37,1.04], ["wine_barrel_01",-6.73,-2.32,0,0.28,0.78],
	["wooden_crate_01",-2.48,-2.40,-8,0.36,1.08], ["wooden_bucket_01",-2.99,-2.26,4,0.16,1.0],
	["wooden_crate_01",5.70,-5.51,7,0.4,1.22], ["wooden_bucket_01",4.92,-5.64,8,0.19,1.05],
	["wooden_barrels_01",12.5,-5.8,14,1.15,0.74], ["painted_wooden_bench",-5.85,4.4,105,0.56,1.32],
	["boulder_01",-9.5,-5.6,27,1.0,1.7], ["boulder_01",10.35,2.1,130,0.6,1.1],
	["boulder_01",-9.9,2.8,186,0.7,1.36], ["boulder_01",2.0,-9.0,75,0.59,1.25],
	["tree_stump_01",-6.7,7.36,61,0.38,0.95], ["wooden_bucket_01",-2.12,4.68,0,0.15,1.0]
]


func _build_props() -> void:
	for entry: Array in PROPS:
		var model := CraftMesh.prop(self, entry[0], Vector3(entry[1],0,entry[2]), deg_to_rad(entry[3]), entry[5])
		if entry[4] > 0.0:
			CombatObstacles.add_circle(model.position.x, model.position.z, entry[4])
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


const NATURE_SMALL := ["fern_02","boulder_01","fern_02","tree_stump_01","rock_07","fern_02","dead_tree_trunk_02"]


## Baum aus dem Natur-Paket (Quaternius, CC0) mit Stamm-Kollision; false = Paket fehlt
func _nature_tree(at: Vector3, size := 1.0) -> bool:
	var pick := absi(hash(at))
	CombatObstacles.add_circle(at.x, at.z, 0.4)
	var tree := preload("res://scripts/art3d/woodland.gd").make(pick%3,pick%7)
	tree.position = at
	tree.add_to_group("mapped_tree")
	tree.rotation.y = fmod(at.x * 3.1 + at.z * 1.7, TAU)
	tree.scale = Vector3.ONE * size * (1.0 + 0.2 * sin(at.x * 2.3 + at.z)) * 0.8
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
	body.add_to_group("mapped_fence")
	body.set_meta("span",length)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(length, 0.8, 0.2)
	shape.shape = box
	body.add_child(shape)
	add_child(body)


## Brunnen aus Grundformen (Steinring, Wasser, Dach auf zwei Pfosten) auf dem Dorfplatz
func _build_well(at: Vector3) -> void:
	var stone := Color("958778")
	CombatObstacles.add_circle(at.x, at.z, 0.9)
	_mesh_at(_cylinder(0.74, 0.79, 0.76), at + Vector3(0, 0.38, 0), stone, "cobblestone_floor_01")
	_mesh_at(_cylinder(0.64, 0.64, 0.02), at + Vector3(0, 0.77, 0), Color("254554"))
	for layer in 4:
		for i in 12:
			var angle := (i + 0.5 * (layer % 2)) * TAU / 12.0
			var brick := BoxMesh.new()
			brick.size = Vector3(0.39, 0.215, 0.22) if layer < 3 else Vector3(0.395, 0.18, 0.31)
			var block := MeshInstance3D.new()
			block.mesh = brick
			block.position = at + Vector3(sin(angle) * 0.755, 0.12 + layer * 0.225, cos(angle) * 0.755)
			block.rotation.y = angle
			block.material_override = _material(stone.lightened(0.06 * ((i * 3 + layer) % 4)), "cobblestone_floor_01")
			add_child(block)
	var axle := CylinderMesh.new()
	axle.top_radius = 0.07
	axle.bottom_radius = 0.07
	axle.height = 1.72
	_mesh_at(axle, at + Vector3(0, 1.7, 0), Color("6c432c")).rotation.z = PI / 2.0
	for side in [-0.7, 0.7]:
		_mesh_at(_cylinder(0.07, 0.07, 2.0), at + Vector3(side, 1.4, 0), Color(0.5, 0.35, 0.22), "weathered_planks")
	for row in 4:
		var radius := 1.14 - row * 0.27
		_mesh_at(_cylinder(maxf(0.01, radius - 0.34), radius, 0.23), at + Vector3(0, 2.44 + row * 0.165, 0), Color("a34c34").lightened(0.03 * row), "weathered_planks")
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
		var scale := rng.randf_range(0.9, 1.6) * (1.8 if kind == "boulder_01" else 1.0)
		var yaw := rng.randf() * TAU
		if not Hamlet.settled(x, z) and not Terrain3D.Land.SITES.values().any(func(p: Vector2) -> bool: return p.distance_to(Vector2(x,z)) < 11):
			# Am Hang tief genug, dass keine Kante in der Luft steht
			var low := Terrain3D.height(x, z)
			for side in 4:
				var foot := Vector2(x, z) + Vector2.from_angle(side * PI / 2.0) * 0.6 * scale
				low = minf(low, Terrain3D.height(foot.x, foot.y))
			_place_small(kind, Vector3(x, low, z), scale, yaw)


## Kleine Baumgruppen bilden einen Rahmen um die Sicht aus dem Dorf.
func _grove() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6110
	for group: Vector2 in [Vector2(-1, -12), Vector2(6, -17), Vector2(-14, -4), Vector2(-17, 7), Vector2(16, 5), Vector2(10, 17), Vector2(-9, 18)]:
		for i in 4:
			var spot := group + Vector2.from_angle(1.73 * i) * (1.45 + i * 0.58)
			_nature_tree(Vector3(spot.x, 0, spot.y), rng.randf_range(0.65, 1.18))
	for p: Vector2 in [Vector2(-2.2,-2.25),Vector2(-6.9,-2.15),Vector2(2.0,-6.25),Vector2(1.3,-7.0),Vector2(-4.3,5.2),Vector2(3.57,3.64),Vector2(-8.1,1.9)]:
		CraftMesh.prop(self,"fern_02",Vector3(p.x,0,p.y),p.x,0.63)


func _place_small(kind: String, at: Vector3, size: float, yaw: float) -> void:
	CraftMesh.prop(self,kind,at,yaw,size)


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
