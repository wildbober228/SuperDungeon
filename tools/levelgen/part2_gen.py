"""Этап 7.5: Часть 2 «Казармы и часовня» (CastlePart part_2). Мировые координаты, x 31.5…64.5, z −42…−84.
Попасть только снизу: лестница из цистерны выходит в кладовую казарм (36, −45…−51)."""
import sys
sys.path.insert(0, ".")
from mcpgen import Batch, deg
from gridgen import Grid, PIECE

b = Batch()
S = "res://levels/castle/part_2/part_2.tscn"
P = "res://levels/pieces/"
E = "res://actors/enemies/"
D = "res://levels/castle/part_2/"

# --- Данные: богатые таблицы лута и флаг части ----------------------------------------
I = "res://items/data/"
b.res("res://items/loot_tables/loot_small_rich.tres", "Resource")
b.mod("res://items/loot_tables/loot_small_rich.tres", "script", "res://items/data/loot_table.gd")
b.res("res://items/loot_tables/loot_large_rich.tres", "Resource")
b.mod("res://items/loot_tables/loot_large_rich.tres", "script", "res://items/data/loot_table.gd")
b.res("res://resources/flags/part_2_flag.tres", "Resource")
b.mod("res://resources/flags/part_2_flag.tres", "script", "res://resources/flags/flag_capture_data.gd")
for prop, value in (("raise_time", 75.0), ("wave_size", {"x": 5, "y": 7}), ("max_wave_alive", 12)):
    b.mod("res://resources/flags/part_2_flag.tres", prop, value)

b.scene(S, "Node3D", "Part2")
b.set(S, ".", "script", "res://levels/castle/castle_part.gd")
b.set(S, ".", "part_id", "part_2")
b.set(S, ".", "display_name", "Казармы и часовня")

# --- Сетка комнат -----------------------------------------------------------------------
g = Grid(b, S, 0.0)
LOW = dict(height=6, ceiling_y=3.19, roof=True)
g.region("store", **LOW)
g.region("barracks", **LOW)
g.region("mess", **LOW)
g.region("chapel", height=6, ceiling_y=6.19)
g.region("yard", height=6, ceiling=False)
g.region("tower", height=6, floor=None, ceiling=False, wall="open")

g.room("store", (33, 36), (-43.5, -46.5, -49.5))
g.room("barracks", range(39, 64, 3), (-43.5, -46.5, -49.5))
g.room("mess", (33, 36, 39), [-52.5 - 3 * i for i in range(7)])
g.room("yard", (42, 45, 48, 51), [-52.5 - 3 * i for i in range(7)])
g.room("yard", (54, 57, 60, 63), (-52.5, -67.5, -70.5))
g.room("tower", (54, 57, 60, 63), (-55.5, -58.5, -61.5, -64.5))
g.room("chapel", range(33, 64, 3), (-73.5, -76.5, -79.5, -82.5))
# Стены башни строит её собственный код: с двором — открыто.
for cx in (54, 57, 60, 63):
    g.edge((cx, -55.5), (cx, -52.5), "open")
    g.edge((cx, -64.5), (cx, -67.5), "open")
for cz in (-55.5, -58.5, -61.5, -64.5):
    g.edge((54, cz), (51, cz), "open")

# Проходы.
g.edge((36, -43.5), (39, -43.5), "door")
g.edge((48, -49.5), (48, -52.5), "door")
g.edge((60, -49.5), (60, -52.5), "door")
g.edge((42, -61.5), (39, -61.5), "door")
g.edge((48, -70.5), (48, -73.5), "door")
g.edge((36, -70.5), (36, -73.5), "door")
# Окна: нижние у низких комнат (потолок 3 м), арочные верхние у часовни.
for cx in (42, 48, 54, 60):
    g.edge((cx, -43.5), (cx, -40.5), "window")
for cz in (-55.5, -64.5):
    g.edge((33, cz), (30, cz), "window")
    g.edge((42, cz), (39, cz), "window")
for cx in (42, 54, 60):
    g.edge((cx, -70.5), (cx, -73.5), "arched")
g.edge((45, -82.5), (45, -85.5), "door")  # северный спуск в катакомбы
for cx in (39, 51, 57):
    g.edge((cx, -82.5), (cx, -85.5), "arched")
for cz in (-76.5, -79.5):
    g.edge((63, cz), (66, cz), "arched")
    g.edge((33, cz), (30, cz), "arched")

# Дыры в полу: лестница из погребов, колодец, ловушка трапезной (её плита — своя).
g.no_floor |= {(36, -46.5), (36, -49.5), (45, -61.5), (36, -61.5), (48, -52.5), (60, -76.5), (60, -79.5)}
g.build()


def put(group, src, prefix, x, y, z, ry=0.0):
    return g.put(group, src, prefix, x, y, z, ry)


def prop(name, x, z, ry=0.0, y=0.0, group="Props"):
    return put(group, f"{P}{name}/{name}.tscn", name.title().replace("_", ""), x, y, z, ry)


# --- Колокольня: 12×12, 5 этажей (15 м), центр (58.5, −60), вход с юга -------------------
T = "Tower"
TX, TZ = 58.5, -60.0
cols = (-4.5, -1.5, 1.5, 4.5)
for row in range(5):
    y = 3 * row
    for i, c in enumerate(cols):
        win = row in (1, 3, 4) and i in (1, 2)
        kind = PIECE["window"] if win else PIECE["wall"]
        put(T, kind, "Wall", TX - 6, y, TZ + c, 90)
        put(T, kind, "Wall", TX + 6, y, TZ + c, -90)
        put(T, kind, "Wall", TX + c, y, TZ - 6)
        put(T, PIECE["door"] if (row == 0 and c == -1.5) else kind, "Wall", TX + c, y, TZ + 6, 180)
    for sx in (-6, 6):
        for sz in (-6, 6):
            put(T, PIECE["pillar"], "Corner", TX + sx, y, TZ + sz)
holes = {3: 4.5, 6: -4.5, 9: 4.5, 12: -4.5, 15: 4.5}
for y in (0, 3, 6, 9, 12, 15):
    for cx in cols:
        for cz in cols:
            if y in holes and cx == holes[y] and cz in (-1.5, 1.5):
                continue
            put(T, PIECE["floor"], f"Floor{y}_", TX + cx, y, TZ + cz)
            if y > 0:
                put(T, PIECE["ceiling"], f"Ceiling{y}_", TX + cx, y - 0.16, TZ + cz)
for i, y in enumerate((0, 3, 6, 9, 12)):
    if i % 2 == 0:
        put(T, P + "stairs_long/stairs_long.tscn", "Stairs", TX + 4.5, y, TZ - 3)
    else:
        put(T, P + "stairs_long/stairs_long.tscn", "Stairs", TX - 4.5, y, TZ + 3, 180)
for c in cols:
    put(T, P + "parapet/parapet.tscn", "Parapet", TX + c, 15, TZ - 6)
    put(T, P + "parapet/parapet.tscn", "Parapet", TX + c, 15, TZ + 6, 180)
    put(T, P + "parapet/parapet.tscn", "Parapet", TX - 6, 15, TZ + c, 90)
    put(T, P + "parapet/parapet.tscn", "Parapet", TX + 6, 15, TZ + c, -90)
for c in (-3, 0, 3):
    for mx, mz, ry in ((TX + c, TZ - 6, 0), (TX + c, TZ + 6, 0), (TX - 6, TZ + c, 90), (TX + 6, TZ + c, 90)):
        put(T, P + "merlon/merlon.tscn", "Merlon", mx, 15, mz, ry)
for sx in (-6, 6):
    for sz in (-6, 6):
        put(T, P + "merlon/merlon.tscn", "Merlon", TX + sx, 15, TZ + sz)
# Колонна через все этажи (на ней флагшток).
for y in (0, 3, 6, 9, 12):
    put(T, PIECE["pillar"], "Column", TX, y, TZ)

# Флагшток, точки волн (этажи под крышей), обзор карты.
fp = put(T, P + "flagpole/flagpole.tscn", "Flagpole", TX, 15, TZ)
b.set(S, fp, "data", "res://resources/flags/part_2_flag.tres")
b.set(S, fp, "banner_low", 0.2)
b.set(S, fp, "banner_high", 4.4)
for i, (x, y, z) in enumerate(((1.5, -3, 4), (-1.5, -3, 4.5), (0.3, -6, 4.2), (0, -9, 4.5)), 1):
    b.add(S, fp, "Marker3D", f"WavePoint{i}", pos=(x, y, z))
mr = put(T, P + "map_reveal_area/map_reveal_area.tscn", "MapReveal", TX, 16.5, TZ)
b.set(S, mr, "reveal_size", {"x": 40, "y": 46})
b.set(S, mr, "reveal_center", {"x": -10.5, "y": -3})
b.add(S, mr, "CollisionShape3D", "Shape", shape="res://levels/castle/part_1/tower_view_shape.tres")

# Этажи колокольни: 0 — притвор, 1 — ризница, 2 — келья звонарей, 3 — оружейная, 4 — палата реликвий.
F = 5.625
BELL = [("Bell0", 0), ("Bell1", 3), ("Bell2", 6), ("Bell3", 9), ("Bell4", 12)]
for name, y in BELL:
    b.add(S, T, "Node3D", name)


def fur(floor, name, x, y, z, ry=0.0):
    prefab = "banner_blue" if name == "banner" else name
    return put(f"{T}/{floor}", f"{P}{name}/{prefab}.tscn", name.title().replace("_", ""), TX + x, y, TZ + z, ry)


fur("Bell0", "banner", -3, 0.6, -6)
fur("Bell0", "banner", 3, 0.6, -6)
fur("Bell0", "candles", -4.6, 0, -4.6)
fur("Bell0", "candles", 1.0, 0, -4.8)
fur("Bell0", "chair", -2.6, 0, 1.6, 180)
fur("Bell0", "chair", -1.6, 0, 1.6, 180)
fur("Bell1", "trunk", -2.0, 3, 4.9, 180)
fur("Bell1", "trunk", 1.2, 3, 4.9, 180)
fur("Bell1", "shelves", 3.0, 3, F - 0.1, 180)
fur("Bell1", "candle_shelf", 3.3, 4.5, -F)
fur("Bell2", "bed_simple", -4.5, 6, -4.3)
fur("Bell2", "bed_simple", -2.3, 6, -4.3)
fur("Bell2", "table_medium", 2.4, 6, -4.0, 90)
fur("Bell2", "chair", 2.4, 6, -2.6, 180)
fur("Bell3", "weapon_rack", 0, 11, F, 180)
fur("Bell3", "weapon_rack", -3.0, 11, F, 180)
fur("Bell3", "barrel_stack", 4.0, 9, 4.9, 180)
fur("Bell3", "crates_stacked", 1.6, 9, 4.6, 10)
fur("Bell4", "table_cloth", -1.5, 12, -4.2, 90)
fur("Bell4", "candles", -3.4, 12.75, -4.2)
fur("Bell4", "candles", 0.4, 12.75, -4.2)
fur("Bell4", "chest_gold", 3.6, 12, -4.6, 0)
fur("Bell4", "banner", -6, 12.6, 1.5, 90)

# --- Казармы и кладовая ----------------------------------------------------------------
for x, z in ((34.5, -46.5), (34.5, -49.5)):
    put("Rails", P + "railing/railing.tscn", "StairRail", x, 0, z, 90)
prop("crates_stacked", 32.4, -43.0, 10)
prop("barrel", 32.3, -50.2)
prop("barrel", 33.3, -50.4)
prop("shelves", 32.0, -47.0, 90)
for x in (40.5, 43.5, 46.5, 49.5, 52.5, 55.5, 58.5, 61.5):
    prop("bed" if x in (40.5, 52.5) else "bed_simple", x, -43.6)
for x in (40.5, 43.5, 52.5, 55.5):
    prop("bed_simple", x, -49.4, 180)
for x in (43.5, 49.5, 58.5):
    prop("trunk", x, -45.4, 180)
prop("weapon_rack", 51.0, -50.6, 0, 2.0)
prop("weapon_rack", 64.1, -46.5, -90, 2.0)
prop("table_medium", 63.0, -49.6, 0)

# --- Трапезная и кухня ------------------------------------------------------------------
for z in (-55.5, -66.0):
    prop("table_feast", 36, z)
    for dz in (-0.9, 0.9):
        prop("chair", 34.85, z + dz, 90)
        prop("chair", 37.15, z + dz, -90)
for x, z in ((32.4, -70.8), (33.5, -71.2)):
    prop("barrel", x, z)
prop("keg", 39.6, -70.6, 0)
prop("crate_pile", 39.4, -68.6, 0)
prop("shelves", 32.0, -61.5, 90)
prop("banner", 31.5, -52.5, 90, 0.6)

# --- Двор с колодцем ---------------------------------------------------------------------
for x, z, ry in ((45, -60, 0), (45, -63, 0), (46.5, -61.5, 90)):
    put("Rails", P + "railing/railing.tscn", "WellRail", x, 0, z, ry)
put("Props", P + "forest/dead_tree_b/dead_tree_b.tscn", "DeadTree", 50.5, 0, -66.5, 40)
prop("rubble", 61.0, -71.0, 180)
prop("crates_stacked", 41.6, -52.0, 20)
prop("barrel", 51.6, -52.2)

# --- Часовня ------------------------------------------------------------------------------
for x in (37.5, 43.5, 49.5, 55.5):
    for z in (-75, -81):
        for y in (0, 3):
            put("Columns", PIECE["pillar"], "Column", x, y, z)
for x in (40.0, 42.0, 45.0, 47.0, 51.0, 53.0):
    for z in (-76.0, -76.8, -79.2, -80.0):
        prop("chair", x, z, 90, group="Pews")
prop("table_cloth", 62.5, -78.0)
for z in (-75.6, -80.4):
    prop("candles", 62.6, z)
for z in (-76.5, -79.5):
    put("Props", f"{P}banner/banner_red.tscn", "Banner", 64.5, 0.6, z, -90)
prop("candle_shelf", 64.1, -73.6, -90, 1.5)
prop("candle_shelf", 64.1, -82.4, -90, 1.5)
prop("candles", 34.0, -73.8)
prop("candles", 34.0, -82.2)
prop("rubble", 36.0, -82.6, 0)

# --- Свет ------------------------------------------------------------------------------------
TORCH = P + "torch_wall/torch_wall.tscn"
for x, y, z, ry in ((42, 2, -50.625, 0), (54, 2, -50.625, 0),            # казармы
                    (31.875, 2, -58.5, 90), (31.875, 2, -67.5, 90),        # трапезная
                    (45, 2, -51.375, 180), (51, 2, -71.625, 0),             # двор
                    (31.875, 2, -76.5, 90), (31.875, 2, -79.5, 90),        # часовня, западная стена
                    (TX - 5.625, 2, TZ - 3, 90), (TX + 5.625, 5, TZ + 3, -90), (TX - 5.625, 8, TZ - 3, 90),
                    (TX + 5.625, 11, TZ + 3, -90), (TX - 5.625, 14, TZ - 3, 90)):
    put("Lights", TORCH, "Torch", x, y, z, ry)

# --- Ловушки ------------------------------------------------------------------------------
put("Traps", "res://traps/collapsing_floor/collapsing_floor.tscn", "CollapsingFloorMess", 36, 0, -61.5)
put("Traps", "res://traps/spikes/spikes.tscn", "SpikesYard", 48, 0, -52.5)
put("Traps", "res://traps/spikes/spikes.tscn", "SpikesAltarN", 60, 0, -76.5)
put("Traps", "res://traps/spikes/spikes.tscn", "SpikesAltarS", 60, 0, -79.5)
put("Traps", "res://traps/arrow_trap/arrow_trap.tscn", "ArrowTrapTower", 54, 0, -52.5, -90)

# --- Враги --------------------------------------------------------------------------------
SPAWN = E + "enemy_spawn_point.tscn"
for kind, x, y, z, ry, count in (
        ("zombie", 33.0, 0, -46.0, 90, 1),
        ("zombie", 45.0, 0, -46.5, 0, 3),
        ("skeleton_warrior", 55.0, 0, -47.0, 0, 1),
        ("skeleton_warrior", 61.0, 0, -45.5, 90, 1),
        ("skeleton_archer", 42.5, 0, -54.0, 180, 1),
        ("skeleton_archer", 51.0, 0, -69.5, 0, 1),
        ("skeleton_archer", 62.0, 0, -68.0, 0, 1),
        ("skeleton_warrior", 48.0, 0, -64.5, 0, 1),
        ("skeleton_warrior", 36.0, 0, -58.5, 90, 2),
        ("skeleton_mage", 33.5, 0, -69.0, 0, 1),
        ("skeleton_warrior", 50.0, 0, -78.0, -90, 3),
        ("skeleton_mage", 63.0, 0, -74.5, -90, 1),
        ("skeleton_mage", 63.0, 0, -81.5, -90, 1),
        ("zombie", 40.0, 0, -78.0, 90, 2),
        ("skeleton_warrior", TX - 1, 3, TZ - 1, 90, 1),
        ("zombie", TX - 1, 6, TZ + 2, 0, 2),
        ("skeleton_archer", TX + 1, 9, TZ - 2, 0, 1),
        ("skeleton_mage", TX - 2, 12, TZ + 2.5, 0, 1),
        ("skeleton_warrior", TX + 2, 15, TZ + 2, 180, 1)):
    n = put("EnemySpawns", SPAWN, kind.title().replace("_", ""), x, y + 0.05, z, ry)
    b.set(S, n, "enemy_scene", f"{E}{kind}/{kind}.tscn")
    if count > 1:
        b.set(S, n, "count", count)

# --- Лут (богатые таблицы) ------------------------------------------------------------------
SMALL = P + "loot_spawn/loot_spawn_small.tscn"
LARGE = P + "loot_spawn/loot_spawn_large.tscn"
smalls = [(32.6, 0, -44.6), (33.2, 0, -48.6),                                     # кладовая
          (43.5, 0.8, -45.4), (49.5, 0.8, -45.4), (58.5, 0.8, -45.4), (63.0, 0.8, -49.6),  # казармы
          (36.3, 0.8, -55.0), (35.7, 0.8, -66.6), (38.0, 0, -70.8),               # трапезная
          (44.0, 0, -53.0), (63.2, 0, -53.0),                                      # двор
          (62.5, 0.8, -77.2), (34.6, 0, -76.0), (46.0, 0, -82.8), (63.0, 0, -82.6),  # часовня
          (TX - 2.0, 3.8, TZ + 4.9), (TX + 2.4, 6.8, TZ - 4.0), (TX - 4.6, 9, TZ + 4.6),
          (TX - 1.5, 12.8, TZ - 4.2), (TX + 4.6, 15, TZ - 4.6)]
for x, y, z in smalls:
    n = put("Loot", SMALL, "LootSmall", x, y, z)
    b.set(S, n, "table", "res://items/loot_tables/loot_small_rich.tres")
for x, y, z in ((40.5, 0, -45.6), (39.6, 0, -66.6), (63.4, 0, -80.8), (TX + 1.8, 12, TZ - 4.6), (40.0, 0, -83.0)):
    n = put("Loot", LARGE, "LootLarge", x, y, z)
    b.set(S, n, "table", "res://items/loot_tables/loot_large_rich.tres")

# Мерлоны по внешним стенам (через 6 м) и на углах.
for x in range(33, 64, 6):
    for z in (-42, -84):
        put("Battlements", P + "merlon/merlon.tscn", "Merlon", x - 1.5, 6, z)
for z in (-45, -51, -57, -63, -69, -75, -81):
    put("Battlements", P + "merlon/merlon.tscn", "Merlon", 31.5, 6, z, 90)
for z in (-45, -51, -69, -75, -81):
    put("Battlements", P + "merlon/merlon.tscn", "Merlon", 64.5, 6, z, 90)

sys.exit(b.run("part2.json"))
