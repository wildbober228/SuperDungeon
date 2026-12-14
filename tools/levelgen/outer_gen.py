"""Внешняя земля замка (только для вида с башен) — прямоугольники в обход дыр над погребами."""
import sys
sys.path.insert(0, ".")
from mcpgen import Batch

U = (-102.0, 118.0, -140.0, 20.0)       # x0, x1, z0, z1 — как старая плоскость 220×160
HOLES = [(-7.5, -1.5, -42, -39), (10.5, 13.5, -66, -60), (-13.5, -10.5, -63, -60),
         (34.5, 37.5, -51, -45), (43.5, 46.5, -63, -60), (34.5, 37.5, -63, -60)]


def rects():
    xs = sorted({U[0], U[1], *[h[0] for h in HOLES], *[h[1] for h in HOLES]})
    slabs = []
    for x0, x1 in zip(xs, xs[1:]):
        cut = sorted((h[2], h[3]) for h in HOLES if h[0] <= x0 and h[1] >= x1)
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
    out = []
    for x0, x1, ivs in slabs:
        for z0, z1 in ivs:
            out.append((x0, x1, z0, z1))
    return out


if __name__ == "__main__":
    R = rects()
    print(len(R), "кусков")
    b = Batch()
    D = "res://levels/castle/outer_ground/"
    C = "res://levels/castle/castle.tscn"
    M = D + "outer_ground_mat.tres"
    b.res(M, "StandardMaterial3D", albedo_color={"r": 0.22, "g": 0.23, "b": 0.24, "a": 1.0},
          albedo_texture="res://assets/textures/polyhaven/forrest_ground_01/forrest_ground_01_diff_1k.jpg",
          roughness_texture="res://assets/textures/polyhaven/forrest_ground_01/forrest_ground_01_rough_1k.jpg",
          uv1_triplanar=True, uv1_world_triplanar=True, uv1_scale=(0.37, 0.37, 0.37))
    for i, (x0, x1, z0, z1) in enumerate(R, 1):
        b.res(f"{D}piece_{i}_mesh.tres", "PlaneMesh", size=(x1 - x0, z1 - z0), material=M)
    b.add(C, ".", "Node3D", "OuterGround")
    for i, (x0, x1, z0, z1) in enumerate(R, 1):
        b.add(C, "OuterGround", "MeshInstance3D", f"Piece{i}", pos=((x0 + x1) / 2, -0.06, (z0 + z1) / 2),
              mesh=f"{D}piece_{i}_mesh.tres", cast_shadow=0)
    b.calls.append(["scene_action", {"action": "remove", "scene_path": "res://levels/castle/part_1/part_1.tscn",
                                     "node_path": "OuterGround"}])
    sys.exit(b.run("outer.json", "--each"))
