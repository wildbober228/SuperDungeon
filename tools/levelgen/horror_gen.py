"""Этап 9.2: хоррор-моб — данные, звуки, материалы, префаб моба, режиссёр, скрежет в норе."""
import sys
sys.path.insert(0, ".")
from mcpgen import Batch, deg

new = Batch()     # новые сцены и ресурсы: --batch
old = Batch()     # сцены, подключённые к main.tscn: --each
H = "res://actors/enemies/horror/"
SFX = "res://resources/sfx/"
OGA = "res://assets/sounds/oga_80_rpg/"
ANIM = "res://assets/models/kaykit_animations/Rig_Medium_"


def randomizer(name, streams, pitch=1.1, volume=2.0):
    path = f"{SFX}{name}.tres"
    new.res(path, "AudioStreamRandomizer", streams_count=len(streams), random_pitch=pitch,
            random_volume_offset_db=volume)
    for i, s in enumerate(streams):
        new.mod(path, f"stream_{i}/stream", s)
    return path


# Свой класс MCP не создаёт: обычный Resource и скрипт на него.
new.res("res://resources/enemies/horror.tres", "Resource", script="res://resources/enemies/horror_data.gd")
SCRAPE = randomizer("sfx_horror_scrape", [f"{OGA}stones_0{i}.ogg" for i in (1, 2, 3, 4)], 1.25)
SCREAM = randomizer("sfx_horror_scream", [f"{OGA}creature_roar_0{i}.ogg" for i in (1, 2, 3)], 1.08)
GRAB = randomizer("sfx_horror_grab", [f"{OGA}creature_monster_0{i}.ogg" for i in (1, 2, 3, 4)], 1.1)
CRAWL = randomizer("sfx_horror_crawl", [f"{OGA}item_stone_0{i}.ogg" for i in (1, 2, 3, 4)], 1.2)

new.res(H + "horror_dark_material.tres", "StandardMaterial3D", roughness=1.0,
        albedo_color={"r": 0.025, "g": 0.025, "b": 0.03, "a": 1.0})
new.res(H + "horror_face_material.tres", "StandardMaterial3D", roughness=0.9,
        albedo_color={"r": 0.8, "g": 0.78, "b": 0.72, "a": 1.0}, emission_enabled=True,
        emission={"r": 0.75, "g": 0.74, "b": 0.7, "a": 1.0}, emission_energy_multiplier=0.06)
new.res(H + "horror_capsule.tres", "CapsuleShape3D", radius=0.35, height=1.8)
new.res(H + "horror_hurt_shape.tres", "CapsuleShape3D", radius=0.5, height=2.1)

S = H + "horror.tscn"
new.scene(S, "CharacterBody3D", "Horror")
new.set(S, ".", "script", H + "horror.gd")
new.set(S, ".", "collision_layer", 4)
new.set(S, ".", "collision_mask", 1)
new.set(S, ".", "data", "res://resources/enemies/horror.tres")
for prop, lib in (("general", "General"), ("combat", "CombatMelee"), ("special", "Special"),
                  ("movement", "MovementBasic"), ("advanced", "MovementAdvanced")):
    new.set(S, ".", f"{prop}_library", f"{ANIM}{lib}.glb")
new.set(S, ".", "dark_material", H + "horror_dark_material.tres")
new.set(S, ".", "face_material", H + "horror_face_material.tres")
new.add(S, ".", "CollisionShape3D", "CollisionShape3D", pos=(0, 0.9, 0), shape=H + "horror_capsule.tres")
# Высокий и тощий: разбойник KayKit, вытянутый по высоте и сжатый по ширине. Перед — −Z.
new.inst(S, ".", "res://assets/models/kaykit_skeletons/characters/Skeleton_Rogue.glb", "Model",
         rot=(0, deg(180), 0), scl=(0.85, 1.25, 0.85), unique_name_in_owner=True)
new.add(S, ".", "AnimationPlayer", "AnimationPlayer", unique_name_in_owner=True, root_node="../Model")
new.add(S, ".", "NavigationAgent3D", "Agent", unique_name_in_owner=True, path_desired_distance=0.6,
        path_postprocessing=1, height=1.8, radius=0.4)
new.inst(S, ".", "res://components/hurtbox/hurtbox.tscn", "Hurtbox", unique_name_in_owner=True,
         collision_layer=16, collision_mask=0, monitoring=False)
new.add(S, "Hurtbox", "CollisionShape3D", "Shape", pos=(0, 1.1, 0), shape=H + "horror_hurt_shape.tres")
new.add(S, ".", "MultiplayerSynchronizer", "Sync", replication_config=H + "horror_sync.tres")
for name, stream, volume, unit, far, y in (
        ("StepSound", SFX + "sfx_footstep.tres", -16.0, 2.5, 14.0, 0.1),
        ("ScreamSound", SCREAM, 2.0, 8.0, 60.0, 1.9),
        ("GrabSound", GRAB, 0.0, 5.0, 40.0, 1.9),
        ("HitSound", SFX + "sfx_bone_hit.tres", -4.0, 3.0, 25.0, 1.3),
        ("CrawlSound", CRAWL, -6.0, 3.0, 20.0, 0.8)):
    new.add(S, ".", "AudioStreamPlayer3D", name, unique_name_in_owner=True, pos=(0, y, 0), stream=stream,
            volume_db=volume, unit_size=unit, max_distance=far, bus="SFX")

DIR = H + "horror_director.tscn"
new.scene(DIR, "Node3D", "HorrorDirector")
new.set(DIR, ".", "script", H + "horror_director.gd")
new.set(DIR, ".", "data", "res://resources/enemies/horror.tres")
new.set(DIR, ".", "horror_scene", S)
new.set(DIR, ".", "voice_config", "res://systems/voice/voice_config.tres")
new.add(DIR, ".", "AudioStreamPlayer3D", "Mimic", unique_name_in_owner=True,
        stream="res://components/voice_speaker/voice_generator.tres", unit_size=5.0, max_distance=40.0,
        pitch_scale=0.93, bus="Voice")
new.set(DIR, "Mimic", "script", H + "mimic_speaker.gd")
new.set(DIR, "Mimic", "config", "res://systems/voice/voice_config.tres")

# Подключённые сцены: скрежет в норе, режиссёр в замке.
HOLE = "res://levels/pieces/horror_hole/horror_hole.tscn"
old.add(HOLE, ".", "AudioStreamPlayer3D", "Scrape", pos=(0, 1.3, 0), stream=SCRAPE, volume_db=-2.0,
        unit_size=5.0, max_distance=30.0, bus="SFX")
old.inst("res://levels/castle/castle.tscn", ".", DIR, "HorrorDirector")

step = sys.argv[1] if len(sys.argv) > 1 else "new"
sys.exit(new.run("horror_new.json") if step == "new" else old.run("horror_old.json", "--each"))
