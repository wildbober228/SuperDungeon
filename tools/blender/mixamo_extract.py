"""Траектории хвата из анимаций Mixamo (двуручник) для вьюмодели.

blender -b --factory-startup --python tools/blender/mixamo_extract.py -- <файл.fbx> <выход.json>

Камера — голова без её поворотов (как камера игрока): точка между глазами, оси мира
(вперёд −Y, вправо −X, вверх +Z — те же, что во вьюмодели). Для каждого кадра пишем в осях камеры
(r — вправо, u — вверх, f — вперёд):
  p — середина хвата (между центрами кулаков), d — куда смотрит клинок: ось рукояти через кулаки
      от мизинца к указательному (обе руки; кулаки в комбо сходятся почти вплотную, поэтому не «от кисти к кисти»),
  e — куда смотрит ширина клинка (от запястья к костяшкам правой руки), tip_speed — скорость острия, м/с.
"""
import bpy
import json
import sys
from mathutils import Vector

src, out = sys.argv[sys.argv.index("--") + 1:][:2]
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.import_scene.fbx(filepath=src)
scene = bpy.context.scene
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
action = arm.animation_data.action
f0, f1 = int(action.frame_range[0]), int(action.frame_range[1])
BLADE = 1.0


def pos(bone):
    return arm.matrix_world @ arm.pose.bones["mixamorig:" + bone].head


def to_cam(v):
    # Мир → оси камеры (r, u, f).
    return [-v.x, v.z, -v.y]


frames = []
prev_tip = None
for f in range(f0, f1 + 1):
    scene.frame_set(f)
    head = pos("Head")
    eye = head + Vector((0, -0.09, 0.09))
    r_fist = (pos("RightHand") + pos("RightHandMiddle1")) / 2
    l_fist = (pos("LeftHand") + pos("LeftHandMiddle1")) / 2
    p = (r_fist + l_fist) / 2 - eye
    d = ((pos("RightHandIndex1") - pos("RightHandPinky1")) + (pos("LeftHandIndex1") - pos("LeftHandPinky1"))).normalized()
    e = pos("RightHandMiddle1") - pos("RightHand")
    e = (e - d * e.dot(d)).normalized()
    tip = (r_fist + l_fist) / 2 + d * BLADE
    agree = (pos("RightHandIndex1") - pos("RightHandPinky1")).normalized().dot((pos("LeftHandIndex1") - pos("LeftHandPinky1")).normalized())
    speed = 0.0 if prev_tip is None else (tip - prev_tip).length * scene.render.fps
    prev_tip = tip
    frames.append({"f": f, "p": to_cam(p), "d": to_cam(d), "e": to_cam(e), "tip_speed": round(speed, 2),
                   "hands": round((r_fist - l_fist).length, 3), "agree": round(agree, 2)})

with open(out, "w") as fh:
    json.dump({"source": src, "fps": scene.render.fps, "frames": frames}, fh)
print("frames", len(frames))
for fr in frames:
    p, d = fr["p"], fr["d"]
    print(f"f{fr['f']:3d} p=({p[0]:+.2f},{p[1]:+.2f},{p[2]:+.2f}) d=({d[0]:+.2f},{d[1]:+.2f},{d[2]:+.2f}) tip={fr['tip_speed']:5.1f} hands={fr['hands']} agree={fr['agree']}")
