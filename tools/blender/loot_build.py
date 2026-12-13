"""Лут: свои модели (кольцо, кубок, ожерелье, самоцвет, статуэтка) и иконки всех предметов.

blender -b --factory-startup --python tools/blender/loot_build.py -- [models|icons|all]
  models — assets/models/loot/<id>.glb (метры, низ на 0, центр по XZ)
  icons  — items/icons/<id>.png 128×128, прозрачный фон (рендер EEVEE, тёплый свет)
"""
import bmesh
import bpy
import math
import os
import sys
from mathutils import Matrix, Vector

PROJECT = "/home/wildbober/ForDanikProd"
MODELS = f"{PROJECT}/assets/models/loot"
ICONS = f"{PROJECT}/items/icons"
MODE = (sys.argv[sys.argv.index("--") + 1:] or ["all"])[0] if "--" in sys.argv else "all"

# Предметы из KayKit Dungeon: id → (файл, масштаб в игре относительно импорта Godot 0.75).
KAYKIT = {
    "coins": "coin_stack_small",
    "keyring": "keyring",
    "small_chest": "chest_gold",
    "oil_flask": "bottle_A_brown",
}


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def mat(name, color, metallic=0.0, roughness=0.5, emission=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    if emission > 0:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emission
    return m


GOLD = lambda: mat("loot_gold", (0.85, 0.62, 0.22), 1.0, 0.3)
SILVER = lambda: mat("loot_silver", (0.78, 0.78, 0.8), 1.0, 0.3)
BRONZE = lambda: mat("loot_bronze", (0.5, 0.32, 0.16), 1.0, 0.45)
STONE = lambda: mat("loot_stone", (0.25, 0.24, 0.23), 0.0, 0.8)
RUBY = lambda: mat("loot_ruby", (0.75, 0.04, 0.07), 0.0, 0.1, 0.6)
EMERALD = lambda: mat("loot_emerald", (0.05, 0.6, 0.25), 0.0, 0.1, 0.5)


def obj(name, materials):
    me = bpy.data.meshes.new(name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for m in materials:
        me.materials.append(m)
    return ob, bmesh.new()


def tag(bm, geom, index):
    for f in {f for v in geom["verts"] for f in v.link_faces}:
        f.material_index = index


def lathe(bm, profile, segments, index):
    """profile — [(radius, z)] снизу вверх; тело вращения с крышками."""
    rings = []
    for r, z in profile:
        rings.append([bm.verts.new((math.cos(a) * r, math.sin(a) * r, z))
                      for a in (i * math.tau / segments for i in range(segments))])
    faces = []
    for a, b in zip(rings, rings[1:]):
        for i in range(segments):
            j = (i + 1) % segments
            faces.append(bm.faces.new((a[i], a[j], b[j], b[i])))
    faces.append(bm.faces.new(list(reversed(rings[0]))))
    faces.append(bm.faces.new(rings[-1]))
    for f in faces:
        f.material_index = index


def finish(ob, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    for p in ob.data.polygons:
        p.use_smooth = False


def torus(bm, major, minor, seg_major, seg_minor, index, matrix=Matrix.Identity(4), squash=1.0):
    rings = []
    for i in range(seg_major):
        a = i * math.tau / seg_major
        center = Vector((math.cos(a) * major, math.sin(a) * major, 0))
        out = Vector((math.cos(a), math.sin(a), 0))
        rings.append([bm.verts.new(matrix @ (center + out * math.cos(b) * minor + Vector((0, 0, math.sin(b) * minor * squash))))
                      for b in (j * math.tau / seg_minor for j in range(seg_minor))])
    for i in range(seg_major):
        r0, r1 = rings[i], rings[(i + 1) % seg_major]
        for j in range(seg_minor):
            k = (j + 1) % seg_minor
            bm.faces.new((r0[j], r1[j], r1[k], r0[k])).material_index = index


def build_ring():
    ob, bm = obj("ring", [GOLD(), RUBY()])
    torus(bm, 0.025, 0.006, 12, 6, 0, Matrix.Translation((0, 0, 0.006)), squash=1.4)
    gem = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.011, matrix=Matrix.Translation((0.03, 0, 0.012)))
    tag(bm, gem, 1)
    finish(ob, bm)
    return ob


def build_goblet():
    ob, bm = obj("goblet", [GOLD()])
    lathe(bm, [(0.045, 0.0), (0.045, 0.008), (0.012, 0.02), (0.01, 0.09), (0.02, 0.1), (0.05, 0.14), (0.055, 0.2), (0.05, 0.2)], 10, 0)
    finish(ob, bm)
    return ob


def build_necklace():
    ob, bm = obj("necklace", [GOLD(), EMERALD()])
    beads = 14
    for i in range(beads):
        a = i * math.tau / beads
        g = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.011,
                                       matrix=Matrix.Translation((math.cos(a) * 0.07, math.sin(a) * 0.055, 0.011)))
        tag(bm, g, 0)
    gem = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.022,
                                     matrix=Matrix.Translation((0, -0.085, 0.015)) @ Matrix.Diagonal((1, 1.3, 0.7, 1)))
    tag(bm, gem, 1)
    finish(ob, bm)
    return ob


def build_gem():
    ob, bm = obj("gem", [RUBY()])
    lathe(bm, [(0.001, 0.0), (0.035, 0.03), (0.026, 0.05), (0.001, 0.052)], 8, 0)
    finish(ob, bm)
    return ob


def build_statuette():
    ob, bm = obj("statuette", [STONE(), BRONZE()])
    base = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.04)) @ Matrix.Diagonal((0.18, 0.18, 0.08, 1)))
    tag(bm, base, 0)
    # Фигура рыцаря с поднятым мечом: туловище, голова, руки, меч.
    lathe(bm, [(0.05, 0.08), (0.055, 0.15), (0.04, 0.27), (0.045, 0.3), (0.02, 0.31)], 8, 1)
    head = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.03, matrix=Matrix.Translation((0, 0, 0.34)))
    tag(bm, head, 1)
    arm = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0.05, 0, 0.32)) @ Matrix.Rotation(0.5, 4, "Y") @ Matrix.Diagonal((0.025, 0.025, 0.1, 1)))
    tag(bm, arm, 1)
    sword = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0.08, 0, 0.44)) @ Matrix.Diagonal((0.012, 0.006, 0.16, 1)))
    tag(bm, sword, 1)
    finish(ob, bm)
    return ob


def build_candelabra():
    ob, bm = obj("candelabra", [GOLD(), mat("loot_wax", (0.85, 0.8, 0.65), 0.0, 0.7)])
    lathe(bm, [(0.09, 0.0), (0.09, 0.015), (0.03, 0.04), (0.015, 0.06), (0.015, 0.36), (0.025, 0.38), (0.01, 0.39)], 8, 0)
    bar = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, 0, 0.37)) @ Matrix.Diagonal((0.3, 0.02, 0.02, 1)))
    tag(bm, bar, 0)
    for x in (-0.15, 0.0, 0.15):
        z = 0.38 if x else 0.42
        cup = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.015, radius2=0.03, depth=0.03,
                                    matrix=Matrix.Translation((x, 0, z + 0.015)))
        tag(bm, cup, 0)
        candle = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.014, radius2=0.012, depth=0.12,
                                       matrix=Matrix.Translation((x, 0, z + 0.09)))
        tag(bm, candle, 1)
    if True:
        stem = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.012, radius2=0.012, depth=0.05,
                                     matrix=Matrix.Translation((0, 0, 0.4)))
        tag(bm, stem, 0)
    finish(ob, bm)
    return ob


BUILDERS = {"candelabra": build_candelabra, "ring": build_ring, "goblet": build_goblet, "necklace": build_necklace,
            "gem": build_gem, "statuette": build_statuette}


def export_selected(ob, path):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)


def make_models():
    os.makedirs(MODELS, exist_ok=True)
    for item_id, build in BUILDERS.items():
        clear()
        ob = build()
        export_selected(ob, f"{MODELS}/{item_id}.glb")
        print("model", item_id, tuple(round(d, 3) for d in ob.dimensions))


def setup_icon_scene():
    scene = bpy.context.scene
    engines = [i.identifier for i in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else engines[0]
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = 256
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("icon_world")
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.03, 0.03, 0.04, 1)
    bg.inputs["Strength"].default_value = 1.0
    scene.world = world
    cam = bpy.data.objects.new("IconCam", bpy.data.cameras.new("IconCam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    key = bpy.data.objects.new("Key", bpy.data.lights.new("Key", "AREA"))
    key.data.energy = 300
    key.data.color = (1.0, 0.82, 0.6)
    key.data.size = 2
    rim = bpy.data.objects.new("Rim", bpy.data.lights.new("Rim", "AREA"))
    rim.data.energy = 120
    rim.data.color = (0.6, 0.7, 1.0)
    rim.data.size = 2
    for light in (key, rim):
        scene.collection.objects.link(light)
    return cam, key, rim


def frame(objects, cam, key, rim):
    pts = [o.matrix_world @ Vector(c) for o in objects if o.type == "MESH" for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    center = (lo + hi) / 2
    size = max((hi - lo).length, 0.01)
    direction = Vector((1.0, -1.3, 0.9)).normalized()
    cam.location = center + direction * size * 3
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    cam.data.ortho_scale = size * 1.05
    cam.data.clip_end = size * 10
    key.location = center + Vector((size * 1.5, -size * 2, size * 2.5))
    key.rotation_euler = (center - key.location).to_track_quat("-Z", "Y").to_euler()
    key.data.energy = 300 * size * size * 4
    rim.location = center + Vector((-size * 2, size * 2, size * 1.2))
    rim.rotation_euler = (center - rim.location).to_track_quat("-Z", "Y").to_euler()
    rim.data.energy = 150 * size * size * 4


def make_icons():
    os.makedirs(ICONS, exist_ok=True)
    entries = [(i, f"{MODELS}/{i}.glb") for i in BUILDERS] + \
              [(i, f"{PROJECT}/assets/models/kaykit_dungeon/{f}.gltf") for i, f in KAYKIT.items()]
    for item_id, path in entries:
        clear()
        cam, key, rim = setup_icon_scene()
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=path)
        imported = [o for o in bpy.data.objects if o not in before]
        bpy.context.view_layer.update()
        frame(imported, cam, key, rim)
        bpy.context.scene.render.filepath = f"{ICONS}/{item_id}_256.png"
        bpy.ops.render.render(write_still=True)
        print("icon", item_id)


if MODE in ("models", "all"):
    make_models()
if MODE in ("icons", "all"):
    make_icons()
