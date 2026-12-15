"""Этап 9: нора хоррор-моба — стена с проломом, за ней чёрная пустота, точка выхода перед норой."""
import sys
sys.path.insert(0, ".")
from mcpgen import Batch

b = Batch()
D = "res://levels/pieces/horror_hole/"
S = D + "horror_hole.tscn"

b.res(D + "void_material.tres", "StandardMaterial3D", shading_mode=0,
      albedo_color={"r": 0.0, "g": 0.0, "b": 0.0, "a": 1.0})
b.res(D + "void_mesh.tres", "BoxMesh", size=(2.4, 2.2, 1.0), material=D + "void_material.tres")

b.scene(S, "StaticBody3D", "HorrorHole")
b.set(S, ".", "script", D + "horror_hole.gd")
b.set(S, ".", "collision_mask", 0)
b.inst(S, ".", "res://assets/models/kaykit_dungeon/wall_broken.gltf", "Model")
b.add(S, ".", "CollisionShape3D", "CollisionShape3D", pos=(0, 1.5, 0), shape="res://levels/pieces/wall/wall_shape.tres")
# Чернота сразу за стеной: сквозь пролом не видно ни пустоты уровня, ни соседней комнаты.
b.add(S, ".", "MeshInstance3D", "Void", pos=(0, 1.3, -0.78), mesh=D + "void_mesh.tres", cast_shadow=0)
b.add(S, ".", "Marker3D", "Exit", pos=(0.1, 0, 1.1))

sys.exit(b.run("hole.json"))
