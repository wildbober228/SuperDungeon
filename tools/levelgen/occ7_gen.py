"""Этап 7.8: окклюдеры. Плита между погребами и поверхностью (в обход дыр) и сплошные куски стен Части 2."""
import math
import re
import sys
sys.path.insert(0, ".")
from mcpgen import Batch

ROOT = "/home/wildbober/ForDanikProd/"
HOLES = [(-7.5, -1.5, -42, -39), (10.5, 13.5, -66, -60), (-13.5, -10.5, -63, -60),
         (34.5, 37.5, -51, -45), (43.5, 46.5, -63, -60), (34.5, 37.5, -63, -60)]


def rects(U, holes):
    xs = sorted({U[0], U[1], *[h[0] for h in holes if U[0] < h[0] < U[1]], *[h[1] for h in holes if U[0] < h[1] < U[1]]})
    slabs = []
    for x0, x1 in zip(xs, xs[1:]):
        cut = sorted((h[2], h[3]) for h in holes if h[0] <= x0 and h[1] >= x1)
        ivs, z = [], U[2]
        for z0, z1 in cut:
            if z0 > z:
                ivs.append((z, z0))
            z = max(z, z1)
        if z < U[3]:
            ivs.append((z, U[3]))
        if slabs and slabs[-1][2] == ivs:
            slabs[-1][1] = x1
        else:
            slabs.append([x0, x1, ivs])
    return [(x0, x1, z0, z1) for x0, x1, ivs in slabs for z0, z1 in ivs]


# Сплошные полосы по высоте у каждого вида стены (от низа куска).
SOLID = {"wall.tscn": [(0, 3)], "wall_tall.tscn": [(0, 3), (3, 6)], "wall_tall_arched.tscn": [(0, 3)],
         "wall_tall_window.tscn": [(0, 3)], "wall_shelves.tscn": [(0, 3)], "wall_beams.tscn": [(0, 3)]}


def wall_runs(scene_file, parents):
    txt = open(ROOT + scene_file, encoding="utf-8").read()
    ext = {m.group(2): m.group(1).split("/")[-1]
           for m in re.finditer(r'\[ext_resource type="PackedScene"[^\]]*path="([^"]+)" id="([^"]+)"\]', txt)}
    bands = {}   # (ось, линия, низ, верх) → [(от, до)]
    for m in re.finditer(r'\[node name="([^"]+)" type="[^"]+" parent="([^"]+)" instance=ExtResource\("([^"]+)"\)\]\n'
                         r'(?:transform = Transform3D\(([^)]*)\))?', txt):
        name, parent, rid, t = m.groups()
        kind = ext.get(rid)
        if parent not in parents or kind not in SOLID or not name.startswith("Wall"):
            continue
        v = [float(a) for a in t.split(",")] if t else [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]
        x, y, z = v[9:12]
        along_z = abs(v[0]) < 0.5      # повёрнут на ±90°: стена вдоль Z
        line, mid = (round(x, 3), z) if along_z else (round(z, 3), x)
        for lo, hi in SOLID[kind]:
            key = ("z" if along_z else "x", line, round(y + lo, 3), round(y + hi, 3))
            bands.setdefault(key, []).append((mid - 1.5, mid + 1.5))
    # Слить соседние куски одной полосы.
    runs = {}
    for key, ivs in bands.items():
        ivs.sort()
        merged = [list(ivs[0])]
        for a, c in ivs[1:]:
            if a <= merged[-1][1] + 0.01:
                merged[-1][1] = max(merged[-1][1], c)
            else:
                merged.append([a, c])
        axis, line, lo, hi = key
        for a, c in merged:
            runs.setdefault((axis, line, round(a, 3), round(c, 3)), []).append((lo, hi))
    # Слить полосы по высоте с одинаковым отрезком.
    boxes = []
    for (axis, line, a, c), hs in runs.items():
        hs.sort()
        cur = list(hs[0])
        for lo, hi in hs[1:]:
            if lo <= cur[1] + 0.01:
                cur[1] = max(cur[1], hi)
            else:
                boxes.append((axis, line, a, c, cur[0], cur[1]))
                cur = [lo, hi]
        boxes.append((axis, line, a, c, cur[0], cur[1]))
    return boxes


if __name__ == "__main__":
    res = Batch()
    nodes = Batch()
    sizes = set()

    def box_res(sx, sy, sz, folder):
        name = f"box_{sx:g}x{sy:g}x{sz:g}".replace(".", "_")
        path = f"{folder}{name}.tres"
        if path not in sizes:
            sizes.add(path)
            res.res(path, "BoxOccluder3D", size=(sx, sy, sz))
        return path

    # Плита над погребами: y −0.1…−0.02, между потолком погреба и плиткой пола поверхности.
    CEL = "res://levels/castle/cellars/cellars.tscn"
    COF = "res://levels/castle/cellars/occluders/"
    nodes.add(CEL, ".", "Node3D", "Occluders")
    slab = rects((-13.5, 52.5, -93.0, -36.0), HOLES)
    for i, (x0, x1, z0, z1) in enumerate(slab, 1):
        p = box_res(round(x1 - x0, 3), 0.08, round(z1 - z0, 3), COF)
        nodes.add(CEL, "Occluders", "OccluderInstance3D", f"Slab{i}", pos=((x0 + x1) / 2, -0.06, (z0 + z1) / 2), occluder=p)

    P2 = "res://levels/castle/part_2/part_2.tscn"
    POF = "res://levels/castle/part_2/occluders/"
    nodes.add(P2, ".", "Node3D", "Occluders")
    boxes = wall_runs("levels/castle/part_2/part_2.tscn", {"Walls", "Tower"})
    n = 0
    for axis, line, a, c, lo, hi in sorted(boxes):
        length = round(c - a, 3)
        if length < 2.9:
            continue
        n += 1
        if axis == "x":
            p = box_res(length, round(hi - lo, 3), 0.3, POF)
            pos = ((a + c) / 2, (lo + hi) / 2, line)
        else:
            p = box_res(0.3, round(hi - lo, 3), length, POF)
            pos = (line, (lo + hi) / 2, (a + c) / 2)
        nodes.add(P2, "Occluders", "OccluderInstance3D", f"Occluder{n}", pos=pos, occluder=p)
    print("плита:", len(slab), "стены:", n, "ресурсов:", len(sizes))
    if "--dry" in sys.argv:
        sys.exit(0)
    import os
    os.makedirs(ROOT + "levels/castle/cellars/occluders", exist_ok=True)
    os.makedirs(ROOT + "levels/castle/part_2/occluders", exist_ok=True)
    if res.run("occ7_res.json"):
        sys.exit(1)
    sys.exit(nodes.run("occ7_nodes.json", "--each"))
