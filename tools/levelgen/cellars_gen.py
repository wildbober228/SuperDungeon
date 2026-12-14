"""Этап 7.3: погреба под Частью 1 с туннелем под Часть 2. Пол на y = −3, потолок под полом поверхности.
Координаты мировые (сцена ставится в castle.tscn в начало координат)."""
import sys
sys.path.insert(0, ".")
from mcpgen import Batch, deg
from gridgen import Grid, PIECE

b = Batch()
S = "res://levels/castle/cellars/cellars.tscn"
D = "res://levels/castle/cellars/"
P = "res://levels/pieces/"
E = "res://actors/enemies/"
Y = -3.0

# --- Компонент зоны -----------------------------------------------------------
ZA = P + "zone_area/zone_area.tscn"
b.scene(ZA, "Area3D", "ZoneArea")
b.set(ZA, ".", "script", P + "zone_area/zone_area.gd")
b.set(ZA, ".", "collision_layer", 128)
b.set(ZA, ".", "collision_mask", 2)
b.set(ZA, ".", "monitorable", False)

# --- Корень -------------------------------------------------------------------
b.scene(S, "Node3D", "Cellars")

g = Grid(b, S, Y)
g.region("store", floor="floor_dirt", wall="beams")      # кладовые под двором
g.region("passage", floor="floor_dirt")                  # ход с севера на юг
g.region("crypt")                                        # склеп под западом зала
g.region("wine", floor="floor_dirt")                     # винный погреб под востоком зала
g.region("dungeon")                                      # темница под башней
g.region("tunnel_w", floor="floor_dirt", wall="beams")
g.region("tunnel_e", floor="floor_dirt", wall="beams")
g.region("cistern")                                      # цистерна под двором Части 2
g.region("stairs2", floor="floor_dirt")                  # ниша лестницы в Часть 2

g.room("store", (-9, -6, -3, 0), (-37.5, -40.5, -43.5, -46.5))
g.room("passage", (0,), (-49.5, -52.5, -55.5, -58.5, -61.5, -64.5, -67.5, -70.5, -73.5, -76.5, -79.5))
g.room("crypt", (-12, -9, -6, -3), (-58.5, -61.5, -64.5, -67.5))
g.room("wine", (3, 6, 9, 12), (-58.5, -61.5, -64.5, -67.5))
g.room("dungeon", (0, 3), (-82.5, -85.5, -88.5, -91.5))
for i, cz in enumerate((-82.5, -85.5, -88.5, -91.5)):
    g.region(f"cell_w{i}")
    g.region(f"cell_e{i}")
    g.room(f"cell_w{i}", (-3,), (cz,))
    g.room(f"cell_e{i}", (6,), (cz,))
    g.edge((-3, cz), (0, cz), "door" if i == 1 else "bars")
    g.edge((6, cz), (3, cz), "door" if i == 3 else "bars")
g.room("tunnel_w", (15, 18, 21, 24), (-58.5,))
g.room("tunnel_e", (21, 24, 27), (-55.5,))
g.room("cistern", (30, 33, 36, 39, 42, 45, 48, 51), (-52.5, -55.5, -58.5, -61.5, -64.5, -67.5))
g.room("stairs2", (36,), (-46.5, -49.5))

# Проходы между комнатами.
g.edge((0, -46.5), (0, -49.5), "door")
g.edge((0, -58.5), (-3, -58.5), "door")
g.edge((0, -64.5), (3, -64.5), "door")
g.edge((0, -79.5), (0, -82.5), "door")
g.edge((12, -58.5), (15, -58.5), "door")
g.edge((21, -58.5), (21, -55.5), "open")
g.edge((24, -58.5), (24, -55.5), "open")
g.edge((27, -55.5), (30, -55.5), "door")
g.edge((36, -52.5), (36, -49.5), "open")
# Под верхом лестницы из зала — стена, чтобы под лестницу не залезть.
g.edge((12, -58.5), (12, -61.5), "wall")
# Разнообразие стен: проломы и балки.
g.edge((-9, -37.5), (-9, -34.5), "broken")
g.edge((-12, -67.5), (-12, -70.5), "broken")
g.edge((51, -67.5), (51, -70.5), "broken")
g.edge((30, -64.5), (27, -64.5), "broken")
g.edge((9, -67.5), (9, -70.5), "shelves")
g.edge((6, -67.5), (6, -70.5), "shelves")

# Дыры в потолке: лестницы, провал во дворе, ловушка в зале, колодец и ловушка Части 2.
g.no_ceiling |= {(12, -61.5), (12, -64.5), (36, -46.5), (36, -49.5),
                 (-6, -40.5), (-3, -40.5), (-12, -61.5), (45, -61.5), (36, -61.5)}
g.build()


def put(group, src, prefix, x, y, z, ry=0.0):
    return g.put(group, src, prefix, x, y, z, ry)


# --- Лестницы -------------------------------------------------------------------
STAIRS = P + "stairs_long/stairs_long.tscn"
put("Stairs", STAIRS, "HallStairs", 12, Y, -60, 180)      # из главного зала вниз, на север
put("Stairs", STAIRS, "Part2Stairs", 36, Y, -45, 180)     # из цистерны вверх, на юг

# Колонны внутри склепа и цистерны.
for x, z in ((-7.5, -63), (37.5, -57), (37.5, -63), (43.5, -57), (49.5, -57), (49.5, -63)):
    put("Columns", PIECE["pillar"], "Column", x, Y, z)

# --- Свет: факелы на стенах (y = пол + 2), свечи -----------------------------------
TORCH = P + "torch_wall/torch_wall.tscn"
CANDLES = P + "candles/candles.tscn"
for x, z, ry in ((-6, -47.625, 0), (1.125, -58.5, -90), (-13.125, -64.5, 90), (3, -68.625, 0),
                 (0, -92.625, 0), (18, -57.375, 180), (28.875, -61.5, 90), (52.125, -58.5, -90),
                 (45, -51.375, 180)):
    put("Lights", TORCH, "Torch", x, Y + 2, z, ry)
for x, y, z in ((-12.6, Y, -58.0), (-4.0, Y, -67.6), (-9.0, Y, -66.0), (33.0, Y, -68.4), (30.0, Y, -65.5)):
    put("Lights", CANDLES, "Candles", x, y, z)

# --- Обстановка -------------------------------------------------------------------
def prop(name, x, z, ry=0.0, y=Y):
    return put("Props", f"{P}{name}/{name}.tscn", name.title().replace("_", ""), x, y, z, ry)


# Кладовые: ящики и бочки вдоль стен, завал у провала.
prop("crates_stacked", -9.6, -36.8, 15)
prop("crate_pile", -6.6, -36.9)
prop("barrel", 0.6, -37.0)
prop("barrel", 0.8, -38.4)
prop("shelves", 1.1, -43.5, -90)
prop("crate", -9.8, -46.8, 30)
prop("rubble", -4.5, -44.4, 180)
prop("table_medium", -9.0, -43.0, 90)
# Склеп: «гробы» (сундуки), знамёна, завал.
for x, z, ry in ((-11.8, -64.0, 90), (-11.8, -67.2, 90), (-3.6, -61.2, -90), (-6.6, -67.8, 0)):
    prop("trunk", x, z, ry)
prop("banner", -9.0, -69.0, 0, Y + 0.6)
prop("banner", -3.0, -69.0, 0, Y + 0.6)
prop("rubble", -10.0, -57.9, 0)
# Винный погреб: бочки, бочонки, полки.
for x, z in ((3.6, -57.8), (6.6, -57.8), (9.6, -57.8)):
    prop("barrel_stack", x, z, 180)
for x, z in ((2.4, -61.0), (2.4, -67.8), (8.5, -66.0), (8.5, -63.4)):
    prop("keg", x, z, 90)
prop("crates_stacked", 10.0, -68.2, 0)
# Темница: подстилки в камерах, ящик в проходе.
for x, z in ((-3.0, -82.6), (-3.0, -88.6), (6.0, -85.6), (6.0, -88.6)):
    prop("bed_mat", x, z, 90)
prop("crate", 4.0, -92.0, 20)
# Туннель: ящик и бочка в нише.
prop("crate", 24.6, -59.4, 10)
prop("barrel", 15.6, -59.6)
# Цистерна: завал под колодцем, бочки, ящики.
prop("rubble", 45.0, -67.6, 0)
prop("barrel", 51.6, -67.8)
prop("barrel", 50.4, -68.0)
prop("crate_pile", 29.6, -52.2)
prop("crates_stacked", 51.4, -52.0, 180)
prop("shelves", 29.0, -58.5, 90)

# --- Враги ------------------------------------------------------------------------
SPAWN = E + "enemy_spawn_point.tscn"
for kind, x, z, ry, count in (
        ("zombie", -4.5, -37.5, 0, 2),                # кладовые
        ("skeleton_warrior", 0, -52.5, 180, 1),       # ход
        ("zombie", -9.0, -60.5, 90, 2),               # склеп
        ("skeleton_warrior", -4.5, -65.5, 90, 1),
        ("skeleton_archer", 6.0, -67.0, 180, 1),      # винный погреб, напротив лестницы
        ("zombie", 4.0, -61.0, 0, 1),
        ("zombie", 1.5, -87.0, 0, 2),                 # темница
        ("skeleton_warrior", 21.0, -58.0, -90, 1),    # туннель
        ("skeleton_warrior", 40.5, -60.0, -90, 2),    # цистерна
        ("skeleton_mage", 49.0, -66.0, 0, 1),
        ("zombie", 34.0, -55.0, 0, 1)):
    n = put("EnemySpawns", SPAWN, kind.title().replace("_", ""), x, Y + 0.05, z, ry)
    b.set(S, n, "enemy_scene", f"{E}{kind}/{kind}.tscn")
    if count > 1:
        b.set(S, n, "count", count)

# --- Лут --------------------------------------------------------------------------
SMALL = P + "loot_spawn/loot_spawn_small.tscn"
LARGE = P + "loot_spawn/loot_spawn_large.tscn"
for x, y, z in ((-9.0, Y + 0.8, -43.0), (0.6, Y, -46.6), (-8.0, Y, -39.5),       # кладовые
                (-3.6, Y + 0.9, -61.2), (-11.8, Y + 0.9, -64.0),                 # склеп, на «гробах»
                (3.0, Y, -66.2), (12.6, Y, -57.8),                               # винный погреб
                (-3.4, Y, -85.0), (6.4, Y, -91.8),                               # темница, открытые камеры
                (24.4, Y + 0.7, -59.4),                                          # ниша туннеля
                (31.0, Y, -68.0), (51.2, Y, -61.0), (42.0, Y, -53.0)):           # цистерна
    put("Loot", SMALL, "LootSmall", x, y, z)
for x, y, z in ((-6.6, Y, -66.6), (-2.6, Y, -86.6), (-5.0, Y, -46.8)):
    put("Loot", LARGE, "LootLarge", x, y, z)

# --- Темнота: свой тёмный ambient (интерьерные пробы), туман в цистерне ---------------
b.add(S, ".", "Node3D", "Probes")
for name, cx, cz, sx, sz in (("Store", -4.5, -42, 13, 13), ("Passage", 0, -64.5, 4, 32),
                             ("Crypt", -7.5, -63, 13, 13), ("Wine", 7.5, -63, 13, 13),
                             ("Dungeon", 1.5, -87, 13, 13), ("Tunnel", 21, -57, 16, 7),
                             ("Cistern", 40.5, -59, 25, 20)):
    b.add(S, "Probes", "ReflectionProbe", f"{name}Probe", pos=(cx, Y + 1.5, cz),
          size=(sx, 3.2, sz), interior=True, ambient_mode=2,
          ambient_color={"r": 0.015, "g": 0.015, "b": 0.022, "a": 1.0})

b.res(D + "cistern_fog.tres", "FogMaterial", density=0.05,
      albedo={"r": 0.12, "g": 0.12, "b": 0.14, "a": 1.0})
b.add(S, ".", "FogVolume", "CisternFog", pos=(40.5, Y + 1.5, -60), size=(24, 3, 18),
      material=D + "cistern_fog.tres")

# --- Зона «под землёй»: всё ниже −0.45 м в границах погребов ---------------------------
b.res(D + "underground_shape.tres", "BoxShape3D", size=(70, 2.9, 62))
b.inst(S, ".", ZA, "Underground")
b.add(S, "Underground", "CollisionShape3D", "Shape", pos=(19.5, -1.9, -64), shape=D + "underground_shape.tres")

sys.exit(b.run("cellars.json"))
