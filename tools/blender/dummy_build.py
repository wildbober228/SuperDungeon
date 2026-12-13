"""Тренировочный манекен-квинтана: стойка, соломенный торс с головой-мешком, брус-рука.

blender -b --factory-startup --python tools/blender/dummy_build.py
Экспорт: assets/models/dummy/dummy.glb — три объекта, начало каждого в точке поворота:
  Stand — крестовина и столб (неподвижно); Body — торс и голова (качается от ударов, точка у основания торса);
  Arm — брус (крутится вокруг столба, точка на оси столба).
"""
import bmesh
import bpy
import math
from mathutils import Matrix, Vector

PROJECT = "/home/wildbober/ForDanikProd"
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)


def mat(name, color, metallic=0.0, roughness=0.85):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Roughness"].default_value = roughness
    return m


WOOD = mat("dummy_wood", (0.20, 0.12, 0.07))
STRAW = mat("dummy_straw", (0.42, 0.33, 0.18))
SACK = mat("dummy_sack", (0.30, 0.25, 0.17))
ROPE = mat("dummy_rope", (0.12, 0.09, 0.06))
IRON = mat("dummy_iron", (0.18, 0.18, 0.19), 0.8, 0.5)


def new_obj(name, materials):
    me = bpy.data.meshes.new(name)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for m in materials:
        me.materials.append(m)
    return ob, bmesh.new()


def add_cylinder(bm, segs, r1, r2, z0, z1, mat_index, matrix=Matrix.Identity(4), cap=True):
    res = bmesh.ops.create_cone(bm, cap_ends=cap, segments=segs, radius1=r1, radius2=r2, depth=z1 - z0,
                                matrix=matrix @ Matrix.Translation((0, 0, (z0 + z1) / 2)))
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mat_index


def add_box(bm, size, center, mat_index, rot=Matrix.Identity(4)):
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(center) @ rot @ Matrix.Diagonal((*size, 1)))
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mat_index


def finish(ob, bm):
    bm.normal_update()
    bm.to_mesh(ob.data)
    bm.free()
    for p in ob.data.polygons:
        p.use_smooth = False


# Стойка: крестовина из двух брусьев и столб 1.75 м.
stand, bm = new_obj("Stand", [WOOD, IRON])
add_box(bm, (1.0, 0.14, 0.12), (0, 0, 0.06), 0)
add_box(bm, (0.14, 1.0, 0.12), (0, 0, 0.06), 0)
add_cylinder(bm, 8, 0.065, 0.055, 0.12, 1.75, 0)
add_cylinder(bm, 8, 0.075, 0.075, 1.30, 1.38, 1)
finish(stand, bm)

# Торс (солома, обмотан верёвкой) и голова-мешок. Начало — у основания торса (0.95 м).
body, bm = new_obj("Body", [STRAW, ROPE, SACK])
add_cylinder(bm, 8, 0.20, 0.24, 0.0, 0.62, 0)
for z in (0.12, 0.33, 0.52):
    add_cylinder(bm, 8, 0.235, 0.235, z, z + 0.035, 1)
head = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.15, matrix=Matrix.Translation((0, 0, 0.82)) @ Matrix.Diagonal((1, 0.9, 1.05, 1)))
for f in {f for v in head["verts"] for f in v.link_faces}:
    f.material_index = 2
add_cylinder(bm, 8, 0.06, 0.07, 0.62, 0.70, 1)
finish(body, bm)
body.location = (0, 0, 0.95)

# Брус-рука: вращается вокруг столба. Короткий конец назад, длинный — вперёд (в −Y, как «лицо» манекена).
arm, bm = new_obj("Arm", [WOOD, IRON, SACK])
add_box(bm, (0.09, 1.25, 0.08), (0, -0.30, 0), 0)
add_cylinder(bm, 8, 0.09, 0.09, -0.06, 0.06, 1)
# Набитый мешок-«кулак» на длинном конце.
fist = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.12, matrix=Matrix.Translation((0, -0.95, 0)))
for f in {f for v in fist["verts"] for f in v.link_faces}:
    f.material_index = 2
finish(arm, bm)
arm.location = (0, 0, 1.45)

bpy.ops.object.select_all(action="SELECT")
bpy.ops.export_scene.gltf(filepath=f"{PROJECT}/assets/models/dummy/dummy.glb", export_format="GLB", use_selection=True)
print("exported dummy")
