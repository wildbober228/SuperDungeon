"""Сборка вьюмодели: латные руки PSX + свой двуручник, хват и анимации боя.

Запуск (Blender в фоне, сцена ViewModel):
  blender -b assets/originals/viewmodel_source.blend -S ViewModel --python tools/blender/viewmodel_build.py -- <режим> <папка_вывода>
Режимы:
  poses   — отрендерить позы из POSES (без запекания) в <папка>/pose_*.png
  anims   — запечь анимации и отрендерить ключевые кадры в <папка>/anim_*.png
  export  — запечь, сохранить assets/originals/viewmodel_v2.blend и assets/models/viewmodel/viewmodel_sword.glb

Как устроено:
  * меч висит на пустышке SwordCtrl; кисти тянутся к пустышкам GripR/GripL на рукояти
    (IK предплечий + копия поворота кисти);
  * позы задаём в осях камеры: r — вправо, u — вверх, f — вперёд (камера в 0,0,1.743, смотрит в −Y);
  * анимация = ключи SwordCtrl; позы рук запекаются покадрово в действия рига,
    затем меч перевешивается на кость hand.R, и пустышки удаляются.
"""
import bmesh
import bpy
import math
import os
import sys
from mathutils import Matrix, Quaternion, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["poses", "/tmp"]
MODE, OUT = ARGS[0], ARGS[1]
PROJECT = "/home/wildbober/ForDanikProd"
FPS = 30
CAM_Z = 1.743

# --- Меч (метры, ось Z — вдоль клинка, начало — середина гарды) ---
BLADE_LEN = 0.98
BLADE_W = 0.052
BLADE_T = 0.011
GUARD_W = 0.30
GRIP_LEN = 0.27
GRIP_R = 0.0165
POMMEL_Z = -0.30
# Центры кулаков на рукояти (от гарды вниз).
HAND_R_Z = -0.062
HAND_L_Z = -0.175
# В блоке левая кисть (у гарды) доворачивается вокруг рукояти на столько градусов: пальцами к камере.
LEFT_BLOCK_TWIST = -10.0
GRIP_CENTER_Z = (HAND_R_Z + HAND_L_Z) * 0.5

# --- Позы: P — середина хвата, D — куда смотрит клинок, E — куда смотрит ширина клинка ---
POSES = {
    "idle": ((0.16, -0.222, 0.298), (-0.20, 0.90, 0.39), (1.0, 0.2, 0.0)),
    # Остриё влево, обе руки на рукояти (пользователь, 2026-12-13). Поворот вокруг клинка (третий вектор)
    # подобран режимом blockroll — при нём запястья гнутся меньше всего.
    "block": ((0.18, 0.0, 0.32), (-0.92, 0.25, 0.30), (-0.149, 0.985, -0.082)),
    "swing_a_up": ((0.24, -0.02, 0.24), (0.35, 0.85, -0.35), (-0.6, 0.3, 0.6)),
    "swing_a_mid": ((0.04, -0.08, 0.38), (-0.85, 0.10, 0.50), (0.0, -0.6, 0.6)),
    "swing_a_end": ((-0.14, -0.24, 0.30), (-0.62, -0.50, 0.55), (-0.2, -1.0, 0.0)),
    "swing_b_up": ((-0.04, -0.10, 0.27), (-0.45, 0.80, -0.40), (0.6, 0.3, 0.6)),
    "swing_b_mid": ((0.06, -0.10, 0.38), (0.85, 0.08, 0.50), (0.0, 0.6, 0.6)),
    "swing_b_end": ((0.22, -0.16, 0.28), (0.75, 0.40, 0.35), (0.2, 1.0, 0.0)),
    "broken": ((0.26, -0.30, 0.24), (0.70, -0.10, 0.70), (0.0, 1.0, 0.3)),
}


def cam_point(p):
    r, u, f = p
    return Vector((-r, -f, CAM_Z + u))


def cam_dir(d):
    r, u, f = d
    return Vector((-r, -f, u)).normalized()


def ctrl_matrix(pose):
    """Мировая матрица SwordCtrl (начало — гарда) из позы в осях камеры."""
    p, d, e = POSES[pose] if isinstance(pose, str) else pose
    z = cam_dir(d)
    x = cam_dir(e)
    x = (x - z * x.dot(z)).normalized()
    y = z.cross(x)
    rot = Matrix((x, y, z)).transposed()
    origin = cam_point(p) - z * GRIP_CENTER_Z
    return Matrix.Translation(origin) @ rot.to_4x4()


# ---------------------------------------------------------------- меч

def make_material(name, color, metallic, roughness):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    mat.diffuse_color = (*color, 1.0)
    return mat


def build_sword():
    steel = make_material("sword_steel", (0.62, 0.64, 0.67), 0.9, 0.32)
    iron = make_material("sword_iron", (0.22, 0.21, 0.2), 0.85, 0.45)
    leather = make_material("sword_leather", (0.10, 0.06, 0.035), 0.0, 0.8)
    mesh = bpy.data.meshes.new("longsword")
    obj = bpy.data.objects.new("longsword", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in (steel, iron, leather):
        mesh.materials.append(m)
    bm = bmesh.new()

    def ring(z, half_w, half_t):
        # Ромб в сечении: кромка, ребро спереди, кромка, ребро сзади.
        return [bm.verts.new(v) for v in ((-half_w, 0, z), (0, half_t, z), (half_w, 0, z), (0, -half_t, z))]

    def bridge(a, b, mat):
        for i in range(len(a)):
            j = (i + 1) % len(a)
            f = bm.faces.new((a[i], a[j], b[j], b[i]))
            f.material_index = mat

    def cap(ring_verts, mat, flip=False):
        f = bm.faces.new(list(reversed(ring_verts)) if flip else ring_verts)
        f.material_index = mat

    # Клинок: основание, начало сужения, остриё.
    r0 = ring(0.015, BLADE_W * 0.5, BLADE_T * 0.5)
    r1 = ring(BLADE_LEN * 0.82, BLADE_W * 0.40, BLADE_T * 0.45)
    tip = bm.verts.new((0, 0, BLADE_LEN))
    bridge(r0, r1, 0)
    for i in range(4):
        f = bm.faces.new((r1[i], r1[(i + 1) % 4], tip))
        f.material_index = 0
    cap(r0, 0, flip=True)

    # Гарда: брусок со скошенными концами.
    gw, gt, gh = GUARD_W * 0.5, 0.018, 0.016
    gv = [bm.verts.new(v) for v in (
        (-gw, -gt * 0.6, -gh * 0.6), (gw, -gt * 0.6, -gh * 0.6), (gw, gt * 0.6, -gh * 0.6), (-gw, gt * 0.6, -gh * 0.6),
        (-gw * 0.8, -gt, gh), (gw * 0.8, -gt, gh), (gw * 0.8, gt, gh), (-gw * 0.8, gt, gh))]
    for idx in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)):
        f = bm.faces.new([gv[i] for i in idx])
        f.material_index = 1
    bmesh.ops.reverse_faces(bm, faces=[f for f in bm.faces if f.material_index == 1 and f.normal.z < -0.9])

    # Рукоять: восьмигранник.
    def oct_ring(z, r):
        return [bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)) for a in (i * math.tau / 8 for i in range(8))]

    g0 = oct_ring(-0.016, GRIP_R * 0.95)
    g1 = oct_ring(-GRIP_LEN * 0.5, GRIP_R * 1.08)
    g2 = oct_ring(-GRIP_LEN, GRIP_R * 0.95)
    bridge(g0, g1, 2)
    bridge(g1, g2, 2)
    cap(g0, 2)
    # Навершие: приплюснутый восьмигранный «орех».
    p0 = oct_ring(-GRIP_LEN - 0.004, GRIP_R * 1.3)
    p1 = oct_ring(POMMEL_Z + 0.008, GRIP_R * 2.0)
    bottom = bm.verts.new((0, 0, POMMEL_Z - 0.022))
    bridge(p0, p1, 1)
    cap(p0, 1)
    for i in range(8):
        f = bm.faces.new((p1[(i + 1) % 8], p1[i], bottom))
        f.material_index = 1
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    return obj


# ---------------------------------------------------------------- руки в латах

def armor_arms(arms):
    """Кисти — тёмная кожа перчаток, остальное — сталь наручей. По весам вершин."""
    gauntlet = make_material("arm_gauntlet", (0.07, 0.055, 0.045), 0.15, 0.7)
    plate = make_material("arm_plate", (0.30, 0.31, 0.33), 0.85, 0.42)
    me = arms.data
    me.materials.clear()
    me.materials.append(plate)
    me.materials.append(gauntlet)
    names = {g.index: g.name for g in arms.vertex_groups}
    hand_words = ("hand", "palm", "f_", "thumb")
    for poly in me.polygons:
        score = 0.0
        total = 0.0
        for vi in poly.vertices:
            for g in me.vertices[vi].groups:
                total += g.weight
                if any(w in names.get(g.group, "") for w in hand_words):
                    score += g.weight
        poly.material_index = 1 if total > 0 and score / total > 0.5 else 0
        poly.use_smooth = False


# ---------------------------------------------------------------- риг

def pose_matrix(arm, bone):
    return arm.pose.bones[bone].matrix.copy()


def fist_local(arm, side):
    hand = pose_matrix(arm, "hand." + side)
    mid = (arm.pose.bones["palm.02." + side].head + arm.pose.bones["f_middle.02." + side].head) * 0.5
    return hand.inverted() @ mid


FINGERS = [f"{name}.0{i}" for name in ("thumb", "f_index", "f_middle", "f_ring", "f_pinky") for i in (1, 2, 3)]


def mirror_fingers(arm):
    """Пальцы левой руки — зеркало правой (в sword_idle левая кисть сжата слабо и видна в блоке раскрытой).
    Действие снимаем, поза остаётся статичной: дальше её меняют только ограничения рук."""
    poses = {pb.name: pb.matrix_basis.copy() for pb in arm.pose.bones}
    arm.animation_data.action = None
    flip = Matrix.Diagonal((-1.0, 1.0, 1.0, 1.0))
    for name, basis in poses.items():
        arm.pose.bones[name].matrix_basis = basis
    for finger in FINGERS:
        right = arm.pose.bones.get(finger + ".R")
        left = arm.pose.bones.get(finger + ".L")
        if right and left:
            left.matrix_basis = flip @ poses[right.name] @ flip
    bpy.context.view_layer.update()


def add_weapon_bone(arm):
    """Кость меча: меч висит на ней, а не на кисти — так кисти могут скользить по рукояти."""
    bpy.context.view_layer.objects.active = arm
    arm.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bone = arm.data.edit_bones.new("weapon")
    bone.head = (0.0, 0.0, 0.0)
    bone.tail = (0.0, 0.0, 0.1)
    bone.parent = arm.data.edit_bones["root"]
    bone.use_deform = False
    bpy.ops.object.mode_set(mode="OBJECT")


def fist_ring(arm, side):
    """Кольцо кулака в осях кисти: центр (среднее середин фаланг и ладони) и ось рукояти
    (от мизинца к указательному — туда смотрит клинок)."""
    hand_inv = arm.pose.bones["hand." + side].matrix.inverted()
    points = []
    for name in ("f_index", "f_middle", "f_ring", "f_pinky"):
        for i in (1, 2, 3):
            pb = arm.pose.bones[f"{name}.0{i}.{side}"]
            points.append((pb.head + pb.tail) * 0.5)
    for i in (1, 2, 3, 4):
        pb = arm.pose.bones[f"palm.0{i}.{side}"]
        points.append((pb.head + pb.tail) * 0.5)
    center = sum(points, Vector()) / len(points)
    axis = arm.pose.bones[f"f_index.01.{side}"].head - arm.pose.bones[f"f_pinky.01.{side}"].head
    return hand_inv @ center, (hand_inv.to_3x3() @ axis).normalized()


def fit_grip(grip, arm, side, z, old_rel):
    """Сажаем кулак на рукоять: его ось — вдоль меча (+Z), центр кольца — на оси на высоте z.
    Поворот вокруг рукояти выбираем ближайшим к прежнему хвату (old_rel), чтобы поза не «прыгнула»."""
    center, axis = fist_ring(arm, side)
    align = axis.rotation_difference(Vector((0.0, 0.0, 1.0))).to_matrix()
    old_q = old_rel.to_quaternion()
    best = None
    for deg in range(0, 360, 2):
        rot = (Matrix.Rotation(math.radians(deg), 3, "Z") @ align).normalized()
        diff = rot.to_quaternion().rotation_difference(old_q).angle
        if best is None or diff < best[0]:
            best = (diff, rot)
    rot = best[1]
    t = Vector((0.0, 0.0, z)) - rot @ center
    grip.matrix_basis = Matrix.Translation(t) @ rot.to_4x4()
    grip["base_t"] = list(t)
    grip["rel_q"] = list(rot.to_quaternion())
    grip["fist"] = list(center)
    print(f"fit {side}: twist off old by {math.degrees(best[0]):.1f} deg")


def setup_rig(arm, old_sword, sword):
    scene = bpy.context.scene
    scene.frame_set(1)
    s_old = old_sword.matrix_world.copy()
    grips = {}
    ctrl = bpy.data.objects.new("SwordCtrl", None)
    scene.collection.objects.link(ctrl)
    ctrl.rotation_mode = "QUATERNION"
    for side, z in (("R", HAND_R_Z), ("L", HAND_L_Z)):
        hand = arm.matrix_world @ pose_matrix(arm, "hand." + side)
        rel_rot = (s_old.to_3x3().inverted() @ hand.to_3x3()).normalized()
        fist = fist_local(arm, side)
        t = Vector((0, 0, z)) - rel_rot @ fist
        grip = bpy.data.objects.new("Grip" + side, None)
        scene.collection.objects.link(grip)
        grip.parent = ctrl
        grip.matrix_parent_inverse = Matrix.Identity(4)
        grip.matrix_basis = Matrix.Translation(t) @ rel_rot.to_4x4()
        grip["base_t"] = list(t)
        grip["rel_q"] = list(rel_rot.to_quaternion())
        grip["fist"] = list(fist)
        grip.rotation_mode = "QUATERNION"
        grips[side] = grip
    old_rel = {side: Quaternion(grips[side]["rel_q"]).to_matrix() for side in ("R", "L")}
    mirror_fingers(arm)
    # Кулаки садятся на рукоять по кольцу пальцев (левый — уже со сжатыми пальцами).
    fit_grip(grips["R"], arm, "R", HAND_R_Z, old_rel["R"])
    fit_grip(grips["L"], arm, "L", HAND_L_Z, old_rel["L"])
    sword.parent = ctrl
    sword.matrix_parent_inverse = Matrix.Identity(4)
    sword.matrix_basis = Matrix.Identity(4)
    old_sword.hide_render = True
    old_sword.hide_viewport = True
    add_weapon_bone(arm)
    c = arm.pose.bones["weapon"].constraints.new("COPY_TRANSFORMS")
    c.target = ctrl

    for side in ("R", "L"):
        ik_bone = arm.pose.bones["handIK." + side]
        c = ik_bone.constraints.new("COPY_LOCATION")
        c.target = grips[side]
        fore = arm.pose.bones["forearm." + side]
        ik = fore.constraints.new("IK")
        ik.target = arm
        ik.subtarget = "handIK." + side
        ik.pole_target = arm
        ik.pole_subtarget = "elbowIK." + side
        ik.chain_count = 2
        hand = arm.pose.bones["hand." + side]
        c = hand.constraints.new("COPY_ROTATION")
        c.target = grips[side]
    return ctrl, grips


def choose_pole_angles(arm, ctrl):
    """Подбираем pole_angle, при котором локоть ближе всего к своей кости-полюсу."""
    scene = bpy.context.scene
    ctrl.matrix_world = ctrl_matrix("idle")
    for side in ("R", "L"):
        ik = next(c for c in arm.pose.bones["forearm." + side].constraints if c.type == "IK")
        pole = arm.pose.bones["elbowIK." + side].head
        best = None
        for deg in range(-180, 180, 10):
            ik.pole_angle = math.radians(deg)
            bpy.context.view_layer.update()
            elbow = arm.pose.bones["forearm." + side].head
            dist = (elbow - pole).length
            if best is None or dist < best[0]:
                best = (dist, deg)
        ik.pole_angle = math.radians(best[1])
        print(f"pole {side}: {best[1]} deg, dist {best[0]:.3f}")
    bpy.context.view_layer.update()


def reach_error(arm, grips):
    err = 0.0
    for side in ("R", "L"):
        err = max(err, (arm.pose.bones["hand." + side].head - grips[side].matrix_world.translation).length)
    return err


# ---------------------------------------------------------------- анимации

def key(frame, pose):
    return frame, pose


# Кадры при 30 fps. Удар 0.8 с = 24 кадра: подход к замаху 0–6, задержка 6–8, проход клинка
# через центр экрана 8–12 (0.27–0.40 с, окно попадания WeaponData 0.26–0.42), протяжка до 15, возврат до 24.
# Взмах — (середина хвата, направление клинка); кромку считает edge_from_motion по скорости острия.
SWING_B = [  # замах над левым плечом, проход слева направо с наклоном клинка
    (6, (-0.08, -0.02, 0.24), (-0.55, 0.65, -0.50)),
    (8, (-0.09, 0.00, 0.23), (-0.60, 0.62, -0.48)),
    (9, (-0.08, -0.05, 0.36), (-0.90, 0.35, 0.25)),
    (10, (-0.02, -0.08, 0.41), (-0.62, 0.30, 0.72)),
    (11, (0.07, -0.10, 0.41), (0.55, 0.22, 0.80)),
    (12, (0.15, -0.12, 0.36), (0.93, 0.10, 0.35)),
    (13, (0.20, -0.15, 0.30), (0.95, -0.12, 0.05)),
    (16, (0.23, -0.19, 0.26), (0.80, -0.35, -0.20)),
]
# Первый удар — зеркало второго (пользователю понравился проход слева направо, 2026-12-13):
# замах над правым плечом, проход справа налево.
SWING_A = [(frame, (-p[0], p[1], p[2]), (-d[0], d[1], d[2])) for frame, p, d in SWING_B]
SWING_LENGTH = 24


def edge_from_motion(points):
    """Кромка смотрит по ходу клинка: проекция скорости острия на плоскость, перпендикулярную клинку."""
    keys = [key(0, "idle")]
    tips = [Vector(p) + Vector(d).normalized() * 1.0 for _, p, d in points]
    for i, (frame, p, d) in enumerate(points):
        prev_tip = tips[max(i - 1, 0)]
        next_tip = tips[min(i + 1, len(tips) - 1)]
        dn = Vector(d).normalized()
        vel = next_tip - prev_tip
        edge = vel - dn * vel.dot(dn)
        if edge.length < 1e-4:
            edge = Vector((1.0, 0.0, 0.0))
        keys.append(key(frame, (p, d, tuple(edge.normalized()))))
    keys.append(key(SWING_LENGTH, "idle"))
    return keys


ANIMS = {
    "idle": dict(loop=True, keys=[key(0, "idle"), key(30, ("idle", 0.012)), key(60, "idle")]),
    "swing_a": dict(loop=False, keys=edge_from_motion(SWING_A)),
    "swing_b": dict(loop=False, keys=edge_from_motion(SWING_B)),
    "block": dict(loop=False, keys=[key(0, "idle"), key(4, "block")], swap=[(0, 0.0), (4, 1.0)]),
    "block_hit": dict(loop=False, keys=[key(0, "block"), key(2, ("block", -0.05)), key(9, "block")], swap=[(0, 1.0)]),
    "clinch": dict(loop=True, keys=[key(0, ("block", 0.03)), key(3, ("block", 0.015)), key(6, ("block", 0.04)), key(9, ("block", 0.012)), key(12, ("block", 0.03))], swap=[(0, 1.0)]),
    "guard_broken": dict(loop=False, keys=[key(0, "block"), key(4, "broken"), key(24, "broken"), key(36, "idle")], swap=[(0, 1.0), (5, 0.0)]),
}


# --- Взмахи из Mixamo (tools/blender/mixamo_extract.py → assets/originals/mixamo/tracks/*.json) ---
# Отрезок мокапа ставится между позой покоя на кадре 0 и возвратом в покой.
# Траектория чуть ужата по высоте и вынесена вперёд, чтобы удар шёл через экран, а не под ним.
MOCAP = {
    "swing_a": dict(track="two_hand_combo", first=33, last=47, lead_in=5, lead_out=8),
    "swing_b": dict(track="two_hand_combo", first=14, last=24, lead_in=4, lead_out=9),
}
MOCAP_SCALE = (0.8, 0.55, 0.6)   # r, u, f
MOCAP_OFFSET = (0.04, 0.12, 0.30)  # r, u, f, м
# Клинок, смотрящий назад (на камеру), разворачиваем вверх: в мокапе руки над головой, у нас — перед лицом.
MOCAP_MAX_BACK = -0.25


def load_track(name):
    import json
    with open(f"{PROJECT}/assets/originals/mixamo/tracks/{name}.json") as fh:
        return {fr["f"]: fr for fr in json.load(fh)["frames"]}


def mocap_keys(cfg):
    track = load_track(cfg["track"])
    keys = [key(0, "idle")]
    frame = cfg["lead_in"]
    for f in range(cfg["first"], cfg["last"] + 1):
        fr = track[f]
        p = tuple(fr["p"][i] * MOCAP_SCALE[i] + MOCAP_OFFSET[i] for i in range(3))
        dr, du, df = fr["d"]
        if df < MOCAP_MAX_BACK:
            du += MOCAP_MAX_BACK - df
            df = MOCAP_MAX_BACK
        keys.append(key(frame, (p, (dr, du, df), tuple(fr["e"]))))
        frame += 1
    keys.append(key(frame - 1 + cfg["lead_out"], "idle"))
    return keys


# Выключено (2026-12-13): полнотелый мокап от первого лица уводит руки в лицо, а удар — под кадр.
# Включать для экспериментов: USE_MOCAP = True и режим swings.
USE_MOCAP = False
if USE_MOCAP:
    for _name, _cfg in MOCAP.items():
        ANIMS[_name] = dict(loop=False, keys=mocap_keys(_cfg))


def resolve(pose):
    """Поза или (поза, сдвиг): сдвиг вперёд к врагу (+) или к камере (−); у idle — вверх (дыхание)."""
    if isinstance(pose, str):
        return ctrl_matrix(pose)
    if len(pose) == 3:
        return ctrl_matrix(pose)
    name, shift = pose
    p, d, e = POSES[name]
    if name.startswith("idle"):
        p = (p[0], p[1] + shift, p[2])
    else:
        p = (p[0], p[1] + abs(shift) * 0.3, p[2] + shift)
    return ctrl_matrix((p, d, e))


def grip_matrix(grip, z, twist_deg):
    """Хват кисти на высоте z рукояти, довёрнутый вокруг оси меча: центр кулака остаётся на оси."""
    rot = (Matrix.Rotation(math.radians(twist_deg), 3, "Z") @ Quaternion(grip["rel_q"]).to_matrix()).normalized()
    t = Vector((0.0, 0.0, z)) - rot @ Vector(grip["fist"])
    return Matrix.Translation(t) @ rot.to_4x4()


def keyframe_grips(grips, anim, twist=None):
    """Кисти скользят по рукояти: swap 0 — правая у гарды (HAND_R_Z), левая ниже; 1 — наоборот
    (и левая доворачивается на LEFT_BLOCK_TWIST)."""
    own = {"R": HAND_R_Z, "L": HAND_L_Z}
    other = {"R": HAND_L_Z, "L": HAND_R_Z}
    left_twist = LEFT_BLOCK_TWIST if twist is None else twist
    for side, grip in grips.items():
        grip.animation_data_clear()
        prev_q = None
        for frame, w in anim.get("swap", [(0, 0.0)]):
            z = own[side] + (other[side] - own[side]) * w
            m = grip_matrix(grip, z, left_twist * w if side == "L" else 0.0)
            loc, q, _ = m.decompose()
            if prev_q is not None:
                q.make_compatible(prev_q)
            prev_q = q
            grip.location = loc
            grip.rotation_quaternion = q
            grip.keyframe_insert("location", frame=frame)
            grip.keyframe_insert("rotation_quaternion", frame=frame)


def keyframe_ctrl(ctrl, anim, grips=None):
    if grips:
        keyframe_grips(grips, anim)
    ctrl.animation_data_clear()
    prev_q = None
    for frame, pose in anim["keys"]:
        m = resolve(pose)
        loc, q, _ = m.decompose()
        if prev_q is not None:
            q.make_compatible(prev_q)
        prev_q = q
        ctrl.location = loc
        ctrl.rotation_quaternion = q
        ctrl.keyframe_insert("location", frame=frame)
        ctrl.keyframe_insert("rotation_quaternion", frame=frame)
    return anim["keys"][-1][0]


def record(arm, ctrl, grips):
    """Покадрово запоминаем позы костей (с ограничениями) для каждой анимации."""
    scene = bpy.context.scene
    recorded = {}
    for name, anim in ANIMS.items():
        last = keyframe_ctrl(ctrl, anim, grips)
        frames = []
        worst = 0.0
        for f in range(0, last + 1):
            scene.frame_set(f)
            frames.append({pb.name: pb.matrix.copy() for pb in arm.pose.bones})
            worst = max(worst, reach_error(arm, grips))
        recorded[name] = frames
        print(f"anim {name}: {last + 1} frames, worst reach error {worst * 100:.1f} cm")
    return recorded


def basis_from_pose(pb, mats):
    m = mats[pb.name]
    if pb.parent:
        parent = mats[pb.parent.name]
        rest = pb.parent.bone.matrix_local.inverted() @ pb.bone.matrix_local
        return (parent @ rest).inverted() @ m
    return pb.bone.matrix_local.inverted() @ m


def bake(arm, recorded):
    for pb in arm.pose.bones:
        for c in list(pb.constraints):
            pb.constraints.remove(c)
        pb.rotation_mode = "QUATERNION"
    arm.animation_data_create()
    actions = {}
    for name, frames in recorded.items():
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        arm.animation_data.action = action
        prev = {}
        for f, mats in enumerate(frames):
            for pb in arm.pose.bones:
                if pb.name.startswith(("handIK", "elbowIK")):
                    continue
                loc, q, _ = basis_from_pose(pb, mats).decompose()
                if pb.name in prev:
                    q.make_compatible(prev[pb.name])
                prev[pb.name] = q
                pb.location = loc
                pb.rotation_quaternion = q
                pb.keyframe_insert("location", frame=f)
                pb.keyframe_insert("rotation_quaternion", frame=f)
        actions[name] = action
    return actions


def attach_sword_to_hand(arm, sword, grips, actions):
    """Меч на кость weapon (она повторяет SwordCtrl, меч в его осях — единичный)."""
    scene = bpy.context.scene
    arm.animation_data.action = actions["idle"]
    scene.frame_set(0)
    world = arm.matrix_world @ arm.pose.bones["weapon"].matrix
    sword.parent = arm
    sword.parent_type = "BONE"
    sword.parent_bone = "weapon"
    sword.matrix_parent_inverse = Matrix.Identity(4)
    bpy.context.view_layer.update()
    sword.matrix_world = world
    bpy.context.view_layer.update()
    print("sword reattach drift", (sword.matrix_world.translation - world.translation).length)


# ---------------------------------------------------------------- рендер

def setup_render():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_specular_highlight = True
    scene.render.resolution_x, scene.render.resolution_y = 480, 270
    scene.render.fps = FPS
    scene.camera = bpy.data.objects["VMCam"]
    for o in scene.objects:
        if o.name == "Icosphere":
            o.hide_render = True


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def contact_sheet(paths, out_path, cols=4):
    import numpy as np
    imgs = []
    for p in paths:
        im = bpy.data.images.load(p)
        w, h = im.size
        arr = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
        imgs.append(arr)
        bpy.data.images.remove(im)
    h, w, _ = imgs[0].shape
    rows = (len(imgs) + cols - 1) // cols
    sheet = np.zeros((rows * h, cols * w, 4), dtype=np.float32)
    sheet[..., 3] = 1.0
    for i, arr in enumerate(imgs):
        r, c = divmod(i, cols)
        # Пиксели Blender идут снизу вверх: первая строка листа — сверху.
        sheet[(rows - 1 - r) * h:(rows - r) * h, c * w:(c + 1) * w] = arr
    out = bpy.data.images.new("sheet", cols * w, rows * h, alpha=True)
    out.pixels = sheet.ravel()
    out.filepath_raw = out_path
    out.file_format = "PNG"
    out.save()


# ---------------------------------------------------------------- main

def main():
    scene = bpy.context.scene
    assert scene.name == "ViewModel", scene.name
    scene.render.fps = FPS
    arm = bpy.data.objects["ArmsRig"]
    old_sword = bpy.data.objects["sword_2handed"]
    arms_mesh = bpy.data.objects["ArmsMesh"]
    sword = build_sword()
    armor_arms(arms_mesh)
    ctrl, grips = setup_rig(arm, old_sword, sword)
    choose_pole_angles(arm, ctrl)
    setup_render()
    os.makedirs(OUT, exist_ok=True)

    if MODE == "closeup":
        # Крупно левая кисть в блоке: из игровой камеры (узкий угол) и сбоку.
        keyframe_grips(grips, {"swap": [(0, 1.0)]})
        scene.frame_set(0)
        ctrl.animation_data_clear()
        ctrl.matrix_world = ctrl_matrix("block")
        bpy.context.view_layer.update()
        fist = arm.matrix_world @ ((arm.pose.bones["palm.02.L"].head + arm.pose.bones["f_middle.02.L"].head) * 0.5)
        cam_data = bpy.data.cameras.new("Close")
        cam = bpy.data.objects.new("Close", cam_data)
        scene.collection.objects.link(cam)
        scene.camera = cam
        scene.render.resolution_x, scene.render.resolution_y = 640, 480
        vm_eye = Vector((0.0, 0.0, CAM_Z))
        for name, eye in (("game", vm_eye), ("below", fist + Vector((0.0, -0.05, -0.3))), ("side", fist + Vector((0.3, -0.05, 0.05)))):
            cam.location = eye
            cam.rotation_euler = (fist - eye).to_track_quat("-Z", "Z").to_euler()
            cam_data.lens = 120 if name == "game" else 35
            render(f"{OUT}/close_{name}.png")
        return

    if MODE == "twist":
        paths = []
        for deg in (-120, -90, -60, -30, 0, 30, 60, 90, 120, 180):
            keyframe_grips(grips, {"swap": [(0, 1.0)]}, twist=deg)
            scene.frame_set(0)
            ctrl.animation_data_clear()
            ctrl.matrix_world = ctrl_matrix("block")
            bpy.context.view_layer.update()
            fore, hand = arm.pose.bones["forearm.L"], arm.pose.bones["hand.L"]
            bend = math.degrees((fore.tail - fore.head).angle(hand.tail - hand.head))
            print(f"twist {deg:4d}: wrist L {bend:5.1f} reach {reach_error(arm, grips) * 100:.1f} cm")
            path = f"{OUT}/twist_{deg + 180:03d}.png"
            render(path)
            paths.append(path)
        contact_sheet(paths, f"{OUT}/twist_sheet.png", cols=5)
        return

    if MODE == "blockroll":
        keyframe_grips(grips, {"swap": [(0, 1.0)]})
        scene.frame_set(0)
        p, d, e = POSES["block"]
        dn = cam_dir(d)
        base_e = cam_dir(e)
        results = []
        # Для сравнения — запястья в покое.
        ctrl.matrix_world = ctrl_matrix("idle")
        bpy.context.view_layer.update()
        for side in ("R", "L"):
            fore, hand = arm.pose.bones["forearm." + side], arm.pose.bones["hand." + side]
            print(f"idle wrist {side}: {math.degrees((fore.tail - fore.head).angle(hand.tail - hand.head)):.1f}")
        for deg in range(-180, 180, 15):
            e_world = Matrix.Rotation(math.radians(deg), 3, dn) @ base_e
            e_cam = (-e_world.x, e_world.z, -e_world.y)
            ctrl.matrix_world = ctrl_matrix((p, d, e_cam))
            bpy.context.view_layer.update()
            bends = []
            for side in ("R", "L"):
                fore = arm.pose.bones["forearm." + side]
                hand = arm.pose.bones["hand." + side]
                fdir = (fore.tail - fore.head).normalized()
                hdir = (hand.tail - hand.head).normalized()
                bends.append(math.degrees(fdir.angle(hdir)))
            results.append((max(bends), deg, bends, e_cam, reach_error(arm, grips)))
            print(f"roll {deg:4d}: wrist R {bends[0]:5.1f} L {bends[1]:5.1f} reach {reach_error(arm, grips) * 100:.1f} cm")
        best = min(results, key=lambda r: r[0] + r[4] * 500)
        print("BEST roll", best[1], "bends", [round(b, 1) for b in best[2]], "e_cam", tuple(round(v, 3) for v in best[3]))
        ctrl.matrix_world = ctrl_matrix((p, d, best[3]))
        bpy.context.view_layer.update()
        render(f"{OUT}/block_best.png")
        return

    if MODE == "poses":
        paths = []
        for name in POSES:
            ctrl.animation_data_clear()
            keyframe_grips(grips, {"swap": [(0, 1.0 if name == "block" else 0.0)]})
            scene.frame_set(0)
            ctrl.matrix_world = ctrl_matrix(name)
            bpy.context.view_layer.update()
            print(f"pose {name}: reach error {reach_error(arm, grips) * 100:.1f} cm")
            path = f"{OUT}/pose_{name}.png"
            render(path)
            paths.append(path)
        contact_sheet(paths, f"{OUT}/poses_sheet.png")
        # Крупно хват в покое: сбоку и из камеры в большом разрешении.
        ctrl.matrix_world = ctrl_matrix("idle")
        bpy.context.view_layer.update()
        scene.render.resolution_x, scene.render.resolution_y = 960, 540
        render(f"{OUT}/idle_cam_big.png")
        scene.camera = bpy.data.objects["SideCam"]
        render(f"{OUT}/idle_side.png")
        return

    recorded = record(arm, ctrl, grips)
    actions = bake(arm, recorded)
    attach_sword_to_hand(arm, sword, grips, actions)
    for obj in (ctrl, *grips.values(), old_sword):
        bpy.data.objects.remove(obj, do_unlink=True)
    for action in list(bpy.data.actions):
        if action.name not in ANIMS:
            bpy.data.actions.remove(action)

    if MODE == "swings":
        paths = []
        for name in ("swing_a", "swing_b"):
            arm.animation_data.action = actions[name]
            last = int(actions[name].frame_range[1])
            for frame in range(0, last + 1, 2):
                scene.frame_set(frame)
                path = f"{OUT}/swing_{name}_{frame:02d}.png"
                render(path)
                paths.append(path)
            print(name, "frames", last + 1)
        contact_sheet(paths, f"{OUT}/swings_sheet.png", cols=6)
        return

    if MODE == "anims":
        paths = []
        for name, anim in ANIMS.items():
            arm.animation_data.action = actions[name]
            for frame, _ in anim["keys"]:
                scene.frame_set(frame)
                path = f"{OUT}/anim_{name}_{frame:02d}.png"
                render(path)
                paths.append(path)
        contact_sheet(paths, f"{OUT}/anims_sheet.png", cols=5)
        return

    if MODE == "export":
        arm.animation_data.action = actions["idle"]
        bpy.ops.wm.save_as_mainfile(filepath=f"{PROJECT}/assets/originals/viewmodel_v2.blend", copy=True)
        bpy.ops.object.select_all(action="DESELECT")
        for obj in (arm, arms_mesh, sword):
            obj.select_set(True)
        bpy.context.view_layer.objects.active = arm
        bpy.ops.export_scene.gltf(
            filepath=f"{PROJECT}/assets/models/viewmodel/viewmodel_sword.glb",
            export_format="GLB", use_selection=True, use_active_scene=True,
            export_animation_mode="ACTIONS", export_force_sampling=True)
        print("exported")


main()
