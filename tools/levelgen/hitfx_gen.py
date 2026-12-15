"""Эффекты попадания мечом: частицы (кровь, кость, жижа моба), декали (порезы, трещины, пятна),
компонент HitFx. Новые сцены и ресурсы — --batch. Подключение к префабам врагов — hitfx_each.json (--each)."""
import json
import sys
sys.path.insert(0, ".")
from mcpgen import Batch

b = Batch()
F = "res://components/hit_fx/fx/"
T = "res://assets/textures/fx/"
ONE_SHOT = "res://actors/enemies/projectiles/one_shot_effect.gd"
FADING = "res://components/hit_fx/fading_decal.gd"


def color(r, g, bb, a=1.0):
    return {"r": r, "g": g, "b": bb, "a": a}


def material(name, albedo, alpha=False, rough=0.6):
    path = F + name + "_material.tres"
    b.res(path, "StandardMaterial3D", albedo_color=albedo, roughness=rough)
    if alpha:
        b.mod(path, "transparency", 1)
    return path


def box_mesh(name, size, mat):
    path = F + name + "_mesh.tres"
    b.res(path, "BoxMesh", size=(size, size, size), material=mat)
    return path


def process(name, spread, vel, gravity, scale, damping=(0.5, 1.0)):
    path = F + name + "_process.tres"
    b.res(path, "ParticleProcessMaterial", direction=(0, 0, 1), spread=spread,
          initial_velocity_min=vel[0], initial_velocity_max=vel[1], gravity=(0, -gravity, 0),
          scale_min=scale[0], scale_max=scale[1], damping_min=damping[0], damping_max=damping[1],
          angular_velocity_min=-360.0, angular_velocity_max=360.0)
    return path


def burst(name, lifetime, layers):
    """layers: (имя, количество, время жизни, процесс, меш)."""
    path = F + name + ".tscn"
    b.scene(path, "Node3D", name.title().replace("_", ""))
    b.set(path, ".", "script", ONE_SHOT)
    b.set(path, ".", "lifetime", lifetime)
    for node, amount, life, proc, mesh in layers:
        b.add(path, ".", "GPUParticles3D", node, cast_shadow=0, amount=amount, lifetime=life, one_shot=True,
              explosiveness=0.95, process_material=proc, draw_pass_1=mesh)
    return path


# --- Кровь (зомби) ---
blood = material("blood", color(0.33, 0.02, 0.02), rough=0.3)
burst("blood_burst", 1.2, [
    ("Drops", 42, 0.8, process("blood_drops", 38.0, (2.5, 5.5), 9.8, (0.5, 1.4)), box_mesh("blood_drop", 0.045, blood)),
    ("Spray", 12, 0.35, process("blood_spray", 70.0, (0.8, 2.0), 3.0, (1.0, 2.2), (3.0, 5.0)),
     box_mesh("blood_spray", 0.09, blood)),
])
# --- Кость (скелеты): осколки и пыль ---
bone = material("bone_chip", color(0.82, 0.78, 0.68), rough=0.8)
dust = material("bone_dust", color(0.42, 0.4, 0.36, 0.45), alpha=True, rough=1.0)
burst("bone_burst", 1.2, [
    ("Chips", 18, 0.9, process("bone_chips", 45.0, (2.0, 4.5), 9.8, (0.6, 1.5)), box_mesh("bone_chip", 0.05, bone)),
    ("Dust", 10, 0.7, process("bone_dust", 80.0, (0.4, 1.2), 0.5, (1.5, 3.0), (2.0, 3.0)), box_mesh("bone_dust", 0.12, dust)),
])
# --- Чёрная жижа (хоррор-моб) ---
ichor = material("ichor", color(0.02, 0.02, 0.025), rough=0.2)
burst("ichor_burst", 1.2, [
    ("Drops", 36, 0.8, process("ichor_drops", 40.0, (2.0, 5.0), 9.8, (0.6, 1.6)), box_mesh("ichor_drop", 0.05, ichor)),
])


def decal(name, texture, size, cull_mask, life, group="", normal_fade=0.4):
    path = F + name + ".tscn"
    b.scene(path, "Decal", name.title().replace("_", ""))
    b.set(path, ".", "script", FADING)
    b.set(path, ".", "texture_albedo", T + texture)
    b.set(path, ".", "size", {"x": size[0], "y": size[1], "z": size[2]})
    b.set(path, ".", "cull_mask", cull_mask)
    b.set(path, ".", "normal_fade", normal_fade)
    b.set(path, ".", "life", life)
    if group:
        b.set(path, ".", "group", group)
    return path


BODY = 1 << 3       # HitFx.BODY_LAYER
WORLD = 1 | BODY    # пол и стены (слой 1), без вьюмодели и своего тела
decal("blood_splatter", "blood_splatter.png", (1.1, 0.5, 1.1), WORLD, 45.0, "hit_splatters")
decal("wound_cuts", "wound_cuts.png", (0.38, 0.8, 0.38), BODY, 600.0)
decal("bone_cracks", "bone_cracks.png", (0.32, 0.8, 0.32), BODY, 600.0)

# --- Компонент ---
C = "res://components/hit_fx/hit_fx.tscn"
b.scene(C, "Node", "HitFx")
b.set(C, ".", "script", "res://components/hit_fx/hit_fx.gd")

if __name__ == "__main__" and "--dry" not in sys.argv:
    b.run("hitfx.json", "--batch")

# --- Подключение к префабам врагов (--each) ---
E = "res://actors/enemies/"
each = []
for scene, burst_name, wound, splat in (
        (E + "zombie/zombie.tscn", "blood_burst", "wound_cuts", "blood_splatter"),
        (E + "skeleton_warrior/skeleton_warrior.tscn", "bone_burst", "bone_cracks", None),
        (E + "skeleton_archer/skeleton_archer.tscn", "bone_burst", "bone_cracks", None),
        (E + "skeleton_mage/skeleton_mage.tscn", "bone_burst", "bone_cracks", None),
        (E + "horror/horror.tscn", "ichor_burst", None, None)):
    each.append(["scene_action", {"action": "instance", "scene_path": scene, "node_path": ".", "instance_path": C,
                                  "node_name": "HitFx"}])
    for prop, val in (("burst_scene", burst_name), ("wound_scene", wound), ("splatter_scene", splat)):
        if val:
            each.append(["scene_action", {"action": "set_prop", "scene_path": scene, "node_path": "HitFx",
                                          "property": prop, "value": F + val + ".tscn"}])
with open("hitfx_each.json", "w", encoding="utf-8") as f:
    json.dump(each, f, ensure_ascii=False, indent=0)
