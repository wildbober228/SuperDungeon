"""Костёр опушки: брёвна шалашом, кольцо камней, зола. Low poly, низ на нуле, центр в начале.

blender -b --factory-startup --python tools/blender/campfire_build.py
  → assets/models/campfire/campfire.glb (метры)
"""
import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

OUT = "/home/wildbober/ForDanikProd/assets/models/campfire/campfire.glb"
random.seed(7)


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def mat(name, color, roughness=0.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = roughness
    return m


BARK = mat("campfire_bark", (0.11, 0.065, 0.04))
CHAR = mat("campfire_char", (0.025, 0.02, 0.018))
STONE = mat("campfire_stone", (0.16, 0.16, 0.17))
ASH = mat("campfire_ash", (0.05, 0.048, 0.045))


def add_object(name, bm, materials):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(ob)
    for m in materials:
        ob.data.materials.append(m)
    return ob


def build():
    bm = bmesh.new()
    # Зола: плоский восьмиугольник.
    ash = bmesh.ops.create_circle(bm, cap_ends=True, segments=8, radius=0.42)
    for f in bm.faces:
        f.material_index = 3
    bmesh.ops.translate(bm, verts=ash["verts"], vec=(0, 0, 0.01))
    # Брёвна шалашом: низ на кольце, верх сходится над центром.
    count = 5
    for i in range(count):
        angle = math.tau * i / count + random.uniform(-0.15, 0.15)
        base = Vector((math.cos(angle) * 0.34, math.sin(angle) * 0.34, 0.03))
        top = Vector((math.cos(angle + 2.6) * 0.05, math.sin(angle + 2.6) * 0.05, 0.42 + random.uniform(-0.04, 0.04)))
        axis = top - base
        length = axis.length + 0.08
        geom = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.045, radius2=0.04, depth=length)
        # Верхняя половина бревна обуглена.
        for f in {f for v in geom["verts"] for f in v.link_faces}:
            f.material_index = 1 if f.calc_center_median().z > 0 else 0
        rot = Vector((0, 0, 1)).rotation_difference(axis.normalized()).to_matrix().to_4x4()
        bmesh.ops.transform(bm, verts=geom["verts"], matrix=Matrix.Translation((base + top) / 2) @ rot)
    # Кольцо камней.
    stones = 9
    for i in range(stones):
        angle = math.tau * i / stones + random.uniform(-0.1, 0.1)
        r = 0.5 + random.uniform(-0.03, 0.03)
        geom = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.09 + random.uniform(-0.015, 0.02))
        for f in {f for v in geom["verts"] for f in v.link_faces}:
            f.material_index = 2
        squash = Matrix.Diagonal((1.15, 0.9, 0.7, 1.0))
        place = Matrix.Translation((math.cos(angle) * r, math.sin(angle) * r, 0.05)) @ Matrix.Rotation(angle, 4, "Z")
        bmesh.ops.transform(bm, verts=geom["verts"], matrix=place @ squash)
    ob = add_object("Campfire", bm, [BARK, CHAR, STONE, ASH])
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


clear()
campfire = build()
bpy.ops.object.select_all(action="DESELECT")
campfire.select_set(True)
bpy.context.view_layer.objects.active = campfire
bpy.ops.export_scene.gltf(filepath=OUT, use_selection=True, export_yup=True)
print("saved", OUT)
