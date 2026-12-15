"""Этап 9.3: правки подключённых сцен под пристройки (wings_gen.py) — только --each.
Часть 1: убрать стены на местах дверей (двор, зал, башня), поменять окклюдеры у дверей, норы в зале и оружейной,
инстанс part_1_wings.tscn. Часть 2: двери в казармы и во двор у колокольни, норы в казармах, трапезной, часовне,
инстанс part_2_wings.tscn."""
import json
import math
import subprocess

P1 = "res://levels/castle/part_1/part_1.tscn"
P2 = "res://levels/castle/part_2/part_2.tscn"
HOLE = "res://levels/pieces/horror_hole/horror_hole.tscn"
WALL = "res://levels/pieces/wall/wall.tscn"
OCC = "res://levels/castle/part_1/occluders/"
calls = []


def call(tool, **kw):
    calls.append([tool, kw])


def remove(scene, path):
    call("scene_action", action="remove", scene_path=scene, node_path=path)


def inst(scene, parent, src, name, pos, ry=0.0):
    call("scene_action", action="instance", scene_path=scene, node_path=parent, instance_path=src, node_name=name)
    path = f"{parent}/{name}" if parent != "." else name
    call("scene_action", action="set_prop", scene_path=scene, node_path=path, property="position",
         value={"x": pos[0], "y": pos[1], "z": pos[2]})
    if ry:
        call("scene_action", action="set_prop", scene_path=scene, node_path=path, property="rotation",
             value={"x": 0.0, "y": math.radians(ry), "z": 0.0})


def hole(scene, parent, old, name, x, z, ry, tall=True):
    """Нора вместо куска стены; у стены 6 м сверху простая стена."""
    remove(scene, f"{parent}/{old}")
    inst(scene, parent, HOLE, name, (x, 0.0, z), ry)
    if tall:
        inst(scene, parent, WALL, name + "Top", (x, 3.0, z), ry)


def occluder(scene, name, size, pos):
    res = OCC + "box_%s.tres" % "x".join(("%g" % v).replace(".", "_") for v in size)
    call("resource_action", action="create", path=res, type="BoxOccluder3D")
    call("resource_action", action="modify", path=res, property="size",
         value={"x": size[0], "y": size[1], "z": size[2]})
    call("scene_action", action="add", scene_path=scene, node_path="Occluders", node_type="OccluderInstance3D",
         node_name=name)
    call("scene_action", action="set_prop", scene_path=scene, node_path=f"Occluders/{name}", property="position",
         value={"x": pos[0], "y": pos[1], "z": pos[2]})
    call("scene_action", action="set_prop", scene_path=scene, node_path=f"Occluders/{name}", property="occluder",
         value=res)


# --- Часть 1 ---
for path in ("Courtyard/WallTall46", "Courtyard/WallTall49",        # двери из двора в кухню и людскую
             "Hall/WallTall70", "Hall/WallTall67",                  # двери из зала в кухню и людскую
             "Tower/Wall21",                                        # дверь из галереи в башню
             "Occluders/Occluder3", "Occluders/Occluder14", "Occluders/Occluder8",
             "Occluders/Occluder19", "Occluders/Occluder27"):
    remove(P1, path)
for sx in (-1, 1):  # стена двора у кухни (x −18) и у людской (x 18): дверь 3×3 посередине
    occluder(P1, f"OccluderW{'W' if sx < 0 else 'E'}1", (3.0, 6.0, 0.3), (sx * 21.0, 3.0, -51.0))
    occluder(P1, f"OccluderW{'W' if sx < 0 else 'E'}2", (3.0, 6.0, 0.3), (sx * 15.0, 3.0, -51.0))
    occluder(P1, f"OccluderW{'W' if sx < 0 else 'E'}3", (3.0, 3.0, 0.3), (sx * 18.0, 4.5, -51.0))
occluder(P1, "OccluderHallW1", (0.3, 3.0, 9.0), (-13.5, 1.5, -64.5))
occluder(P1, "OccluderHallW2", (0.3, 3.0, 6.0), (-13.5, 1.5, -54.0))
occluder(P1, "OccluderHallE1", (0.3, 3.0, 15.0), (13.5, 1.5, -61.5))
occluder(P1, "OccluderTowerE", (0.3, 3.0, 9.0), (7.5, 1.5, -88.5))
hole(P1, "Hall", "WallTall53", "HorrorHoleW", -9.0, -69.0, 0)
hole(P1, "Hall", "WallTall63", "HorrorHoleE", 9.0, -69.0, 0)
hole(P1, "Front", "Inner10", "HorrorHoleArmory", 10.5, -28.5, -90, tall=False)
call("scene_action", action="instance", scene_path=P1, node_path=".",
     instance_path="res://levels/castle/part_1/part_1_wings.tscn", node_name="Wings")

# --- Часть 2 ---
remove(P2, "Walls/Wall90")      # казармы → лазарет
remove(P2, "Walls/Wall86")      # двор у колокольни → восточная галерея
hole(P2, "Walls", "Wall63", "HorrorHoleBarracks", 51.0, -42.0, 180)
hole(P2, "Walls", "Wall12", "HorrorHoleMess", 31.5, -58.5, 90)
hole(P2, "Walls", "Wall44", "HorrorHoleChapelW", 42.0, -84.0, 0)
hole(P2, "Walls", "Wall64", "HorrorHoleChapelE", 54.0, -84.0, 0)
call("scene_action", action="instance", scene_path=P2, node_path=".",
     instance_path="res://levels/castle/part_2/part_2_wings.tscn", node_name="Wings")

if __name__ == "__main__":
    with open("wings_each.json", "w", encoding="utf-8") as f:
        json.dump(calls, f, ensure_ascii=False, indent=0)
    print(len(calls), "вызовов")
    r = subprocess.run(["python3", "tools/mcp_call.py", "--each", "tools/levelgen/wings_each.json"],
                       cwd="/home/wildbober/ForDanikProd", capture_output=True, text=True)
    out = r.stdout + r.stderr
    bad = [l for l in out.splitlines() if "rror" in l or "ailed" in l]
    print("\n".join(bad) if bad else out[-600:])
