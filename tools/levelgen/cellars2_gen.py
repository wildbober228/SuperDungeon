"""Этап 9: расширенные погреба под хоррор-моба. Пол на y = −3. Координаты мировые.

Что изменилось против этапа 7 (cellars_gen.py): ход с юга на север — 6 м вместо 3; три пути на восток
(южный лаз, главный туннель, северный туннель через сток) вместо одного; западная галерея в обход хода;
логово моба в северо-восточном тупике; ниши-укрытия; норы (стены с проломом) в каждой комнате.
Собирается новой сценой cellars_new.tscn (--batch), потом файл встаёт на место cellars.tscn.
Точки стыка с поверхностью те же: лестница зала, провал двора, ловушка зала, лестница, колодец и ловушка Части 2.
"""
import os
import sys
sys.path.insert(0, ".")
from mcpgen import Batch, deg, PROJECT
from gridgen import Grid, PIECE
from occ7_gen import rects

b = Batch()
S = "res://levels/castle/cellars/cellars_new.tscn"
D = "res://levels/castle/cellars/"
P = "res://levels/pieces/"
E = "res://actors/enemies/"
Y = -3.0


def span(a, c, step=3.0):
    """Центры клеток от a до c включительно (в любую сторону)."""
    n = int(round(abs(c - a) / step))
    s = step if c >= a else -step
    return tuple(a + s * i for i in range(n + 1))


b.scene(S, "Node3D", "Cellars")
g = Grid(b, S, Y)
g.region("store", floor="floor_dirt", wall="beams")      # кладовые под двором
g.region("passage", floor="floor_dirt")                  # главный ход с юга на север, 6 м
g.region("crypt")                                        # склеп под западом зала
g.region("wine", floor="floor_dirt")                     # винный погреб под востоком зала
g.region("dungeon")                                      # темница под башней
g.region("gallery")                                      # западная галерея: обход хода
g.region("tunnel", floor="floor_dirt", wall="beams")     # главный туннель на восток, 6 м
g.region("north", floor="floor_dirt", wall="beams")      # северный туннель, 6 м
g.region("drain")                                        # сток: зал посреди северного туннеля
g.region("lair", floor="floor_dirt")                     # логово моба
g.region("south", floor="floor_dirt", wall="beams")      # южный лаз, 3 м
g.region("ossuary")                                      # костница между южным лазом и туннелем
g.region("cistern")                                      # цистерна под двором Части 2
g.region("stairs2", floor="floor_dirt")                  # ниша лестницы в Часть 2
for n in "abcd":
    g.region(f"niche_{n}", floor="floor_dirt")           # ниши-укрытия

g.room("store", span(-12, 0), span(-37.5, -46.5))
g.room("passage", (-3, 0), span(-49.5, -79.5))
g.room("crypt", span(-15, -6), span(-58.5, -67.5))
g.room("wine", span(3, 12), span(-58.5, -67.5))
g.room("dungeon", (-3, 0), span(-82.5, -91.5))
for i, cz in enumerate(span(-82.5, -91.5)):
    g.region(f"cell_w{i}")
    g.region(f"cell_e{i}")
    g.room(f"cell_w{i}", (-6,), (cz,))
    g.room(f"cell_e{i}", (3,), (cz,))
    g.edge((-6, cz), (-3, cz), "door" if i == 1 else "bars")
    g.edge((3, cz), (0, cz), "door" if i == 3 else "bars")
g.room("gallery", (-15,), (-46.5,))
g.room("gallery", (-18,), span(-46.5, -76.5))
g.room("gallery", span(-15, -6), (-76.5,))
g.room("tunnel", span(15, 27), (-55.5, -58.5))
g.room("north", span(3, 39), (-73.5, -76.5))
g.room("north", (6,), (-70.5,))                          # перемычка из винного погреба
g.room("north", (39,), (-70.5,))                         # спуск в цистерну с севера
g.room("drain", span(18, 24), span(-70.5, -79.5))
g.room("lair", span(42, 51), span(-73.5, -82.5))
g.room("south", span(3, 30), (-43.5,))
g.room("south", (30,), (-46.5, -49.5))
g.room("south", (15,), (-52.5,))                         # перемычка костница — туннель
g.room("ossuary", span(12, 18), (-46.5, -49.5))
g.room("cistern", span(30, 51), span(-52.5, -67.5))
g.room("stairs2", (36,), (-46.5, -49.5))
g.room("niche_a", (3,), (-52.5,))
g.room("niche_b", (-21,), (-52.5,))
g.room("niche_c", (30,), (-79.5,))
g.room("niche_d", (9,), (-40.5,))

# Проходы между комнатами.
for a, c, kind in (
        ((0, -46.5), (0, -49.5), "door"), ((-3, -46.5), (-3, -49.5), "door"),      # кладовые — ход
        ((-12, -46.5), (-15, -46.5), "door"),                                      # кладовые — галерея
        ((0, -43.5), (3, -43.5), "door"),                                          # кладовые — южный лаз
        ((-3, -58.5), (-6, -58.5), "door"),                                        # ход — склеп
        ((0, -64.5), (3, -64.5), "door"),                                          # ход — винный погреб
        ((0, -52.5), (3, -52.5), "door"),                                          # ход — ниша
        ((-3, -76.5), (-6, -76.5), "door"),                                        # ход — галерея (север)
        ((0, -73.5), (3, -73.5), "open"), ((0, -76.5), (3, -76.5), "open"),        # ход — северный туннель
        ((0, -79.5), (0, -82.5), "door"), ((-3, -79.5), (-3, -82.5), "bars"),      # ход — темница
        ((-18, -67.5), (-15, -67.5), "door"),                                      # галерея — склеп
        ((-18, -52.5), (-21, -52.5), "door"),                                      # галерея — ниша
        ((6, -67.5), (6, -70.5), "door"),                                          # винный погреб — север
        ((12, -58.5), (15, -58.5), "door"),                                        # винный погреб — туннель
        ((27, -55.5), (30, -55.5), "door"), ((27, -58.5), (30, -58.5), "door"),    # туннель — цистерна
        ((15, -55.5), (15, -52.5), "door"), ((15, -52.5), (15, -49.5), "door"),    # туннель — костница
        ((15, -46.5), (15, -43.5), "door"),                                        # костница — южный лаз
        ((9, -43.5), (9, -40.5), "door"),                                          # южный лаз — ниша
        ((30, -49.5), (30, -52.5), "door"),                                        # южный лаз — цистерна
        ((36, -52.5), (36, -49.5), "open"),                                        # цистерна — лестница
        ((15, -73.5), (18, -73.5), "open"), ((15, -76.5), (18, -76.5), "open"),    # северный туннель — сток
        ((24, -73.5), (27, -73.5), "open"), ((24, -76.5), (27, -76.5), "open"),
        ((30, -76.5), (30, -79.5), "door"),                                        # северный туннель — ниша
        ((39, -70.5), (39, -67.5), "door"),                                        # северный туннель — цистерна
        ((39, -76.5), (42, -76.5), "open"),                                        # северный туннель — логово
        ((12, -58.5), (12, -61.5), "wall")):                                       # под верхом лестницы из зала
    g.edge(a, c, kind)

# Норы: клетка → сосед снаружи (за стеной сплошной камень).
HOLES_AT = (((-9, -37.5), (-9, -34.5)),     # кладовые
            ((0, -70.5), (3, -70.5)),       # ход
            ((-12, -67.5), (-12, -70.5)),   # склеп
            ((12, -67.5), (15, -67.5)),     # винный погреб, у низа лестницы из зала
            ((0, -91.5), (0, -94.5)),       # темница, тупик
            ((-18, -58.5), (-21, -58.5)),   # галерея
            ((-9, -76.5), (-9, -79.5)),     # северный рукав галереи
            ((21, -58.5), (21, -61.5)),     # главный туннель
            ((12, -76.5), (12, -79.5)),     # северный туннель, запад
            ((33, -73.5), (33, -70.5)),     # северный туннель, восток
            ((21, -79.5), (21, -82.5)),     # сток
            ((51, -79.5), (54, -79.5)),     # логово
            ((45, -82.5), (45, -85.5)),     # логово
            ((18, -43.5), (18, -40.5)),     # южный лаз
            ((12, -49.5), (9, -49.5)),      # костница
            ((51, -67.5), (51, -70.5)),     # цистерна
            ((30, -64.5), (27, -64.5)))     # цистерна
for cell, out in HOLES_AT:
    assert cell in g.cells and out not in g.cells, (cell, out)
    g.edge(cell, out, "hole")

# Дыры в потолке: лестницы, провал во дворе, ловушка в зале, колодец и ловушка Части 2.
CEILING_HOLES = {(12, -61.5), (12, -64.5), (36, -46.5), (36, -49.5),
                 (-6, -40.5), (-3, -40.5), (-12, -61.5), (45, -61.5), (36, -61.5)}
assert all(c in g.cells for c in CEILING_HOLES)
g.no_ceiling |= CEILING_HOLES
g.build()
print("клеток:", len(g.cells), "нор:", len(HOLES_AT))


def put(group, src, prefix, x, y, z, ry=0.0):
    return g.put(group, src, prefix, x, y, z, ry)


def on_wall(cell, side, off=0.375):
    """Точка на стене клетки со стороны n (−z), s (+z), w (−x), e (+x) и поворот лицом в клетку."""
    cx, cz = cell
    return {"n": (cx, cz - 1.5 + off, 0), "s": (cx, cz + 1.5 - off, 180),
            "w": (cx - 1.5 + off, cz, 90), "e": (cx + 1.5 - off, cz, -90)}[side]


# --- Лестницы -------------------------------------------------------------------
STAIRS = P + "stairs_long/stairs_long.tscn"
put("Stairs", STAIRS, "HallStairs", 12, Y, -60, 180)      # из главного зала вниз, на север
put("Stairs", STAIRS, "Part2Stairs", 36, Y, -45, 180)     # из цистерны вверх, на юг

# Колонны внутри склепа, стока и цистерны.
for x, z in ((-10.5, -63), (19.5, -75), (22.5, -75),
             (37.5, -57), (37.5, -63), (43.5, -57), (49.5, -57), (49.5, -63)):
    put("Columns", PIECE["pillar"], "Column", x, Y, z)

# --- Свет: 12 факелов на 238 клеток (было 9 на 132), свечи ---------------------------
TORCH = P + "torch_wall/torch_wall.tscn"
CANDLES = P + "candles/candles.tscn"
for cell, side in (((-6, -46.5), "n"), ((0, -58.5), "e"), ((-15, -61.5), "w"), ((3, -67.5), "n"),
                   ((-3, -91.5), "n"), ((18, -55.5), "s"), ((30, -61.5), "w"), ((51, -58.5), "e"),
                   ((45, -52.5), "s"), ((-18, -49.5), "w"), ((27, -73.5), "s"), ((24, -43.5), "n")):
    assert cell in g.cells, cell
    x, z, ry = on_wall(cell, side)
    put("Lights", TORCH, "Torch", x, Y + 2, z, ry)
for x, z in ((-15.9, -57.7), (-5.3, -68.2), (-9.0, -65.0),      # склеп
             (33.0, -68.4), (29.2, -67.9),                       # цистерна
             (18.9, -48.0),                                      # костница
             (16.9, -80.6),                                      # сток
             (3.9, -53.4),                                       # ниша у хода
             (41.2, -83.2)):                                     # логово
    put("Lights", CANDLES, "Candles", x, Y, z)

# --- Обстановка -------------------------------------------------------------------
def prop(name, x, z, ry=0.0, y=Y):
    return put("Props", f"{P}{name}/{name}.tscn", name.title().replace("_", ""), x, y, z, ry)


# Кладовые: ящики и бочки вдоль стен, завал под провалом.
prop("crates_stacked", -12.6, -36.8, 15)
prop("crate_pile", -6.6, -36.9)
prop("barrel", 0.6, -37.0)
prop("barrel", 0.8, -38.4)
prop("shelves", 1.1, -40.5, -90)
prop("crate", -9.8, -46.8, 30)
prop("rubble", -6.5, -43.6, 180)
prop("table_medium", -10.5, -42.0, 90)
# Склеп: «гробы» (сундуки), знамёна, завал.
for x, z, ry in ((-15.8, -60.0, 90), (-15.8, -63.2, 90), (-5.2, -63.5, -90), (-7.5, -68.0, 0)):
    prop("trunk", x, z, ry)
prop("banner", -9.0, -69.0, 0, Y + 0.6)
prop("banner", -6.0, -69.0, 0, Y + 0.6)
prop("rubble", -11.0, -57.9, 0)
# Винный погреб: бочки, бочонки.
for x, z in ((3.6, -57.8), (6.6, -57.8), (9.6, -57.8)):
    prop("barrel_stack", x, z, 180)
# Низ лестницы из зала свободен: у стены с норой ничего не стоит (иначе навмеш отрезает площадку).
for x, z in ((2.4, -61.0), (2.4, -67.8), (9.5, -63.6), (9.5, -61.4)):
    prop("keg", x, z, 90)
prop("crates_stacked", 8.6, -68.2, 0)
# Темница: подстилки в камерах, ящик в проходе.
for x, z in ((-6.0, -82.6), (-6.0, -88.6), (3.0, -85.6), (3.0, -88.6)):
    prop("bed_mat", x, z, 90)
prop("crate", -3.6, -92.0, 20)
# Галерея и её ниша.
prop("crate", -17.1, -55.4, 20)
prop("banner", -18.0, -78.0, 0, Y + 0.6)
prop("bed_mat", -21.0, -52.6, 90)
prop("barrel", -21.9, -51.6)
# Ниша у хода.
prop("crate", 3.8, -51.8, 15)
# Главный туннель.
prop("crate", 24.6, -59.4, 10)
prop("barrel", 15.6, -59.6)
# Северный туннель, сток, ниша.
prop("crate", 9.6, -72.7, 25)
prop("crate_pile", 28.6, -72.8)
prop("barrel", 36.4, -77.4)
prop("barrel_stack", 18.0, -69.8, 180)
prop("barrel_stack", 24.0, -69.8, 180)
prop("keg", 24.6, -80.0, 90)
prop("shelves", 30.0, -80.6, 0)
# Логово: завал, «гнездо» из подстилок, сундук.
prop("rubble", 44.0, -72.9, 180)
prop("bed_mat", 46.5, -78.0, 20)
prop("bed_mat", 48.3, -76.6, 70)
prop("trunk", 51.6, -74.2, -90)
# Южный лаз и его ниша.
prop("crate", 6.4, -42.7, 10)
prop("barrel", 27.6, -42.6)
prop("crates_stacked", 9.8, -39.8, 0)
# Костница: «гробы» вдоль стен.
for x, z, ry in ((18.8, -46.3, -90), (18.8, -49.6, -90), (11.2, -46.4, 90)):
    prop("trunk", x, z, ry)
# Цистерна: завал под колодцем, бочки, ящики.
prop("rubble", 45.0, -67.6, 0)
prop("barrel", 51.6, -63.0)
prop("barrel", 51.8, -64.3)
prop("crate_pile", 33.0, -52.0)
prop("crates_stacked", 51.4, -52.0, 180)

# --- Враги: столько же, сколько было (15), на большей площади ---------------------------
SPAWN = E + "enemy_spawn_point.tscn"
for kind, x, z, ry, count in (
        ("zombie", -4.5, -37.5, 0, 2),                # кладовые
        ("skeleton_warrior", -1.5, -52.5, 180, 1),    # ход
        ("zombie", -9.0, -60.5, 90, 2),               # склеп
        ("skeleton_warrior", -18.0, -70.5, 180, 1),   # галерея
        ("skeleton_archer", 4.5, -66.0, 180, 1),      # винный погреб, напротив лестницы
        ("zombie", 4.0, -61.0, 0, 1),
        ("zombie", -1.5, -87.0, 0, 2),                # темница
        ("skeleton_warrior", 21.0, -57.0, -90, 1),    # главный туннель
        ("zombie", 21.0, -77.0, 180, 1),              # сток
        ("skeleton_warrior", 40.5, -60.0, -90, 2),    # цистерна
        ("skeleton_mage", 49.0, -66.0, 0, 1)):
    n = put("EnemySpawns", SPAWN, kind.title().replace("_", ""), x, Y + 0.05, z, ry)
    b.set(S, n, "enemy_scene", f"{E}{kind}/{kind}.tscn")
    if count > 1:
        b.set(S, n, "count", count)

# --- Лут: старые 16 точек и 10 новых в обходах, нишах и логове ---------------------------
SMALL = P + "loot_spawn/loot_spawn_small.tscn"
LARGE = P + "loot_spawn/loot_spawn_large.tscn"
for x, y, z in ((-10.5, Y + 0.8, -42.0), (0.6, Y, -46.6), (-8.0, Y, -39.5),      # кладовые
                (-5.2, Y + 0.9, -63.5), (-15.8, Y + 0.9, -63.2),                 # склеп, на «гробах»
                (3.0, Y, -66.2), (12.6, Y, -57.8),                               # винный погреб
                (-6.4, Y, -85.0), (3.4, Y, -91.8),                               # темница, открытые камеры
                (24.4, Y + 0.7, -59.4),                                          # ящик в туннеле
                (31.0, Y, -68.0), (51.2, Y, -61.0), (42.0, Y, -53.0),            # цистерна
                (-18.9, Y, -76.9),                                               # конец галереи
                (2.6, Y, -53.2), (30.8, Y, -79.0),                               # ниши
                (21.0, Y, -69.9),                                                # сток
                (18.8, Y + 0.9, -46.3), (11.2, Y + 0.9, -46.4),                  # костница, на «гробах»
                (46.9, Y, -77.4), (42.0, Y, -80.6)):                             # логово
    put("Loot", SMALL, "LootSmall", x, y, z)
for x, y, z in ((-9.5, Y, -66.5), (-5.6, Y, -86.0), (-5.0, Y, -46.8),
                (17.5, Y, -50.2),                                                # костница
                (50.6, Y, -82.6)):                                               # логово, дальний угол
    put("Loot", LARGE, "LootLarge", x, y, z)

# --- Логово: сюда моб утаскивает останки ---------------------------------------------
b.add(S, ".", "Marker3D", "Lair", pos=(46.5, Y, -78.0))

# --- Темнота: свой тёмный ambient (интерьерные пробы), туман в цистерне ---------------
b.add(S, ".", "Node3D", "Probes")
for name, cx, cz, sx, sz in (("SouthWest", -4.5, -46.0, 39, 24), ("NorthWest", -4.5, -76.0, 39, 40),
                             ("SouthEast", 34.0, -52.0, 42, 36), ("NorthEast", 34.0, -77.0, 42, 18)):
    b.add(S, "Probes", "ReflectionProbe", f"{name}Probe", pos=(cx, Y + 1.5, cz),
          size=(sx, 3.2, sz), interior=True, ambient_mode=2,
          ambient_color={"r": 0.015, "g": 0.015, "b": 0.022, "a": 1.0})
b.add(S, ".", "FogVolume", "CisternFog", pos=(40.5, Y + 1.5, -60), size=(24, 3, 18),
      material=D + "cistern_fog.tres")

# --- Зона «под землёй»: всё ниже −0.45 м в границах погребов ---------------------------
b.mod(D + "underground_shape.tres", "size", (82, 2.9, 64))
b.inst(S, ".", P + "zone_area/zone_area.tscn", "Underground")
b.add(S, "Underground", "CollisionShape3D", "Shape", pos=(15.5, -1.9, -64.5), shape=D + "underground_shape.tres")

# --- Окклюдеры: плита между погребами и поверхностью в обход дыр -------------------------
HOLES = [(cx - 1.5, cx + 1.5, cz - 1.5, cz + 1.5) for cx, cz in sorted(CEILING_HOLES)]
b.add(S, ".", "Node3D", "Occluders")
for i, (x0, x1, z0, z1) in enumerate(rects((-22.5, 52.5, -93.0, -36.0), HOLES), 1):
    sx, sz = round(x1 - x0, 3), round(z1 - z0, 3)
    name = f"box_{sx:g}x0.08x{sz:g}".replace(".", "_")
    path = f"{D}occluders/{name}.tres"
    if not os.path.exists(path.replace("res://", PROJECT + "/")) and path not in getattr(b, "_made", set()):
        b._made = getattr(b, "_made", set()) | {path}
        b.res(path, "BoxOccluder3D", size=(sx, 0.08, sz))
    b.add(S, "Occluders", "OccluderInstance3D", f"Slab{i}", pos=((x0 + x1) / 2, -0.06, (z0 + z1) / 2), occluder=path)

if "--dry" in sys.argv:
    print(len(b.calls), "вызовов")
    sys.exit(0)
sys.exit(b.run("cellars2.json"))
