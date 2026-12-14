"""Иконки снаряжения (одна на слот): меч, броня, амулет, фонарь, рюкзак.

blender -b --factory-startup --python tools/blender/gear_build.py -- gear
  → resources/gear/icons/<слот>_256.png (прозрачный фон); 128×128 делает PIL снаружи.
Меч и фонарь — готовые модели, броня, амулет и рюкзак собираются здесь bmesh-ом.
Сцена и свет — как у иконок лута (loot_build.py).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import loot_build as lb  # noqa: E402  (режим не models/icons — модуль ничего не строит сам)

OUT = f"{lb.PROJECT}/resources/gear/icons"
STEEL = lambda: lb.mat("gear_steel", (0.72, 0.74, 0.78), 1.0, 0.3)
LEATHER = lambda: lb.mat("gear_leather", (0.14, 0.07, 0.03), 0.0, 0.75)


def build_armor():
    """Кираса: плоское тело вращения с широкой грудью и плоским верхом, наплечники
    пластинами по бокам, кожаный пояс."""
    ob, bm = lb.obj("Armor", [STEEL(), LEATHER(), lb.GOLD()])
    profile = [(0.13, 0.0), (0.12, 0.06), (0.15, 0.2), (0.18, 0.31), (0.17, 0.37), (0.12, 0.4)]
    lb.lathe(bm, profile, 12, 0)
    bmesh.ops.scale(bm, vec=(1.0, 0.5, 1.0), verts=bm.verts)
    for side in (-1, 1):
        geom = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.08)
        lb.tag(bm, geom, 0)
        bmesh.ops.transform(bm, verts=geom["verts"],
                            matrix=Matrix.Translation((side * 0.2, 0, 0.33)) @ Matrix.Rotation(side * 0.5, 4, "Y")
                            @ Matrix.Diagonal((1.0, 0.75, 0.45, 1.0)))
    lb.torus(bm, 0.13, 0.016, 14, 6, 1, Matrix.Translation((0, 0, 0.07)) @ Matrix.Diagonal((1.0, 0.52, 1.0, 1.0)))
    lb.finish(ob, bm)
    return [ob]


def build_amulet():
    """Оберег: медальон с камнем на петле и обрывок цепочки."""
    ob, bm = lb.obj("Amulet", [lb.GOLD(), lb.RUBY()])
    rot = Matrix.Rotation(math.pi / 2, 4, "X")
    disc = bmesh.ops.create_cone(bm, cap_ends=True, segments=12, radius1=0.06, radius2=0.06, depth=0.014, matrix=rot)
    lb.tag(bm, disc, 0)
    gem = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.026)
    lb.tag(bm, gem, 1)
    bmesh.ops.transform(bm, verts=gem["verts"], matrix=Matrix.Translation((0, -0.012, 0)) @ Matrix.Diagonal((1, 0.6, 1, 1)))
    lb.torus(bm, 0.016, 0.005, 10, 5, 0, Matrix.Translation((0, 0, 0.074)) @ rot)
    lb.torus(bm, 0.07, 0.004, 24, 4, 0, Matrix.Translation((0, 0.0, 0.15)) @ rot, 1.0)
    lb.finish(ob, bm)
    return [ob]


def build_backpack():
    """Рюкзак: скруглённый мешок, клапан, ремни и пряжка."""
    ob, bm = lb.obj("Backpack", [LEATHER(), lb.GOLD()])
    body = bmesh.ops.create_cube(bm, size=1.0)
    lb.tag(bm, body, 0)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.12, segments=3, affect="EDGES")
    bmesh.ops.transform(bm, verts=bm.verts, matrix=Matrix.Translation((0, 0, 0.17)) @ Matrix.Diagonal((0.28, 0.16, 0.34, 1)))
    flap = bmesh.ops.create_cube(bm, size=1.0)
    lb.tag(bm, flap, 0)
    bmesh.ops.transform(bm, verts=flap["verts"], matrix=Matrix.Translation((0, -0.07, 0.29)) @ Matrix.Diagonal((0.27, 0.04, 0.14, 1)))
    buckle = bmesh.ops.create_cube(bm, size=1.0)
    lb.tag(bm, buckle, 1)
    bmesh.ops.transform(bm, verts=buckle["verts"], matrix=Matrix.Translation((0, -0.095, 0.24)) @ Matrix.Diagonal((0.05, 0.015, 0.04, 1)))
    for side in (-1, 1):
        lb.torus(bm, 0.1, 0.012, 12, 4, 0, Matrix.Translation((side * 0.08, 0.1, 0.2)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
                 @ Matrix.Diagonal((1.6, 0.5, 1.0, 1.0)))
    lb.finish(ob, bm)
    return [ob]


def import_model(path, rotation=None):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    imported = [o for o in bpy.data.objects if o not in before]
    if rotation:
        for o in imported:
            if o.parent is None:
                o.matrix_world = rotation @ o.matrix_world
    return imported


ICONS = {
    # Меч кладём наискосок, иначе в квадрате он тонкая палка.
    "weapon": lambda: import_model(f"{lb.PROJECT}/assets/models/kaykit_adventurers/items/sword_2handed_color.gltf",
                                   Matrix.Rotation(math.radians(-50), 4, "Y")),
    "armor": build_armor,
    "amulet": build_amulet,
    "lantern": lambda: import_model(f"{lb.PROJECT}/assets/models/lantern/lantern.glb"),
    "backpack": build_backpack,
}

os.makedirs(OUT, exist_ok=True)
for name, build in ICONS.items():
    lb.clear()
    cam, key, rim = lb.setup_icon_scene()
    objects = build()
    bpy.context.view_layer.update()
    lb.frame([o for o in bpy.data.objects if o.type == "MESH"], cam, key, rim)
    bpy.context.scene.render.filepath = f"{OUT}/{name}_256.png"
    bpy.ops.render.render(write_still=True)
    print("icon", name)
