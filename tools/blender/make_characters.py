"""Erzeugt die NPC-Koerper mit MPFB2 (MakeHuman) und exportiert sie als GLB fuer Godot.
Aufruf: blender --background --python tools/blender/make_characters.py -- <Ausgabeordner>
Nur CC0-Standardteile (MakeHuman system assets, in MPFB-Nutzerdaten entpackt). Skelett: "game_engine".
"""
import os
import sys

import bpy
from bl_ext.blender_org.mpfb.services.humanservice import HumanService
from bl_ext.blender_org.mpfb.services.targetservice import TargetService
from bl_ext.blender_org.mpfb.services.rigservice import RigService
import json

out_dir = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.getcwd()
os.makedirs(out_dir, exist_ok=True)

# gender 0=weiblich..1=maennlich, age 0..1, muscle, weight, height
CHARACTERS = {
    "elda": dict(body=dict(gender=0.0, age=0.8, muscle=0.4, weight=0.45, height=0.5),
                 skin="middleage_caucasian_female", outfit=["toigo_bodice_dress_with_lace_ruffle_skirt"], hair="long01", shoes="shoes02", lashes=True),
    "mira": dict(body=dict(gender=0.0, age=0.55, muscle=0.3, weight=0.4, height=0.4),
                 skin="young_caucasian_female", outfit=["toigo_camisole_dress_with_full_skirt"], hair="ponytail01", shoes="shoes03", lashes=True),
    "bram": dict(body=dict(gender=1.0, age=0.7, muscle=0.7, weight=0.6, height=0.65),
                 skin="middleage_caucasian_male", outfit=["toigo_fisherman_sweater", "toigo_wool_pants"], hair="short02", shoes="shoes04", lashes=False),
    "player": dict(body=dict(gender=1.0, age=0.5, muscle=0.5, weight=0.5, height=0.55),
                   skin="young_caucasian_male", outfit=["elvs_crude_t-shirt_male", "toigo_wool_pants"], hair="short01", shoes="shoes02", lashes=False),
}


def data_path(*parts):
    base = os.path.join(os.environ["APPDATA"], "Blender Foundation", "Blender", "5.3", "extensions", ".user",
                        "blender_org", "mpfb", "data")
    return os.path.join(base, *parts)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


def find_image(mat):
    """Sucht das erste Bild im Material (auch in Node-Gruppen)."""
    def walk(tree):
        for node in tree.nodes:
            if node.type == "TEX_IMAGE" and node.image:
                yield node.image
            if node.type == "GROUP" and node.node_tree:
                yield from walk(node.node_tree)
    if mat and mat.use_nodes:
        for image in walk(mat.node_tree):
            return image
    return None


def simplify_materials(obj, label):
    """Ersetzt MPFB-Materialien durch einfache Principled-Materialien (exportierbar)."""
    for slot in obj.material_slots:
        old = slot.material
        image = find_image(old)
        mat = bpy.data.materials.new(label + "_mat")
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = 0.7
        if image is not None:
            tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
            tex.image = image
            if image.size[0] > 1024:
                image.scale(1024, 1024)  # kleiner = weniger Grafikspeicher
            mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
            if "alpha" in (old.name if old else "").lower() or label in ("hair", "brows", "lashes"):
                mat.node_tree.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
                mat.blend_method = "HASHED" if hasattr(mat, "blend_method") else None
        slot.material = mat


def add_asset(path, base, kind, label):
    if not os.path.exists(path):
        print("MISSING", path)
        return None
    before = set(bpy.data.objects)
    HumanService.add_mhclo_asset(path, base, asset_type=kind, material_type="MAKESKIN")
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    for o in new:
        simplify_materials(o, label)
    return new


def make(name, spec):
    clear_scene()
    macro = TargetService.get_default_macro_info_dict()
    for key, value in spec["body"].items():
        macro[key] = value
    base = HumanService.create_human(macro_detail_dict=macro, detailed_helpers=False, extra_vertex_groups=False, feet_on_ground=False)
    base.name = name
    rig = HumanService.add_builtin_rig(base, "game_engine", import_weights=True)
    rig.name = name + "_rig"
    skin = data_path("skins", spec["skin"], spec["skin"] + ".mhmat")
    HumanService.set_character_skin(skin, base, skin_type="MAKESKIN")
    simplify_materials(base, "skin")
    add_asset(data_path("eyes", "low-poly", "low-poly.mhclo"), base, "Eyes", "eyes")
    add_asset(data_path("eyebrows", "eyebrow001", "eyebrow001.mhclo"), base, "Eyebrows", "brows")
    if spec["lashes"]:
        add_asset(data_path("eyelashes", "eyelashes01", "eyelashes01.mhclo"), base, "Eyelashes", "lashes")
    add_asset(data_path("hair", spec["hair"], spec["hair"] + ".mhclo"), base, "Hair", "hair")
    for piece in spec["outfit"]:
        add_asset(data_path("clothes", piece, piece + ".mhclo"), base, "Clothes", "suit")
    add_asset(data_path("clothes", spec["shoes"], spec["shoes"] + ".mhclo"), base, "Clothes", "shoes")
    # T-Pose als Ruhepose: Godot kann die Quaternius-Animationen (T-Pose) nur so uebertragen
    with open(os.path.join(os.path.dirname(sys.modules[HumanService.__module__].__file__), "..", "data", "poses", "game_engine_fk", "t-pose.json")) as handle:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = rig
        rig.select_set(True)
        bpy.ops.object.mode_set(mode="POSE")
        RigService.set_pose_from_dict(rig, json.load(handle))
        bpy.ops.object.mode_set(mode="OBJECT")
    RigService.apply_pose_as_rest_pose(rig)
    # Skelett und Koerper gemeinsam auf den Boden stellen (feet_on_ground des Add-ons hebt nur das Netz)
    lowest = min((base.matrix_world @ v.co).z for v in base.data.vertices)
    rig.location.z -= lowest
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.data.objects:
        if o.type in ("MESH", "ARMATURE"):
            o.select_set(True)
    bpy.context.view_layer.objects.active = rig
    path = os.path.join(out_dir, name + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_apply=True,
        export_skins=True, export_animations=False, export_yup=True, export_image_format="AUTO",
    )
    print("EXPORTED", path, os.path.getsize(path))


for character_name, character_spec in CHARACTERS.items():
    make(character_name, character_spec)
