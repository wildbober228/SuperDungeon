"""Этап 9.3: пристройки к Частям 1 и 2 под хоррор-моба — обходы и норы в помещениях.

Две новые подсцены (--batch), мировые координаты, сетка как в gridgen (клетка 3×3, cx кратно 3, cz = 3k − 1.5):
- levels/castle/part_1/part_1_wings.tscn: кухня и пекарня (запад от зала), людская (восток от зала),
  северная галерея из людской в башню в обход коридора с ловушками;
- levels/castle/part_2/part_2_wings.tscn: лазарет (восток от казарм), восточная галерея вдоль колокольни,
  библиотека (восток от часовни).
Общие границы со старыми комнатами — «open»: стену там оставляет старая сцена. Двери в старые комнаты строит
эта сцена, а старый кусок стены на месте двери убирает wings_each.py (--each), он же ставит норы в старые
комнаты и инстансит подсцены в part_1.tscn / part_2.tscn. Врагов не добавляем, только лут.
"""
import sys
sys.path.insert(0, ".")
from mcpgen import Batch
from gridgen import Grid

b = Batch()
P = "res://levels/pieces/"
SMALL = P + "loot_spawn/loot_spawn_small.tscn"
LARGE = P + "loot_spawn/loot_spawn_large.tscn"
TORCH = P + "torch_wall/torch_wall.tscn"
CANDLES = P + "candles/candles.tscn"
TALL = dict(height=6, ceiling_y=3.19, roof=True)     # как низкие комнаты Части 2: стены 6 м, потолок 3 м


def on_wall(cell, side, off=0.375):
    """Точка на стене клетки со стороны n (−z), s (+z), w (−x), e (+x) и поворот лицом в клетку."""
    cx, cz = cell
    return {"n": (cx, cz - 1.5 + off, 0), "s": (cx, cz + 1.5 - off, 180),
            "w": (cx - 1.5 + off, cz, 90), "e": (cx + 1.5 - off, cz, -90)}[side]


def open_side(g, cells, d):
    """Граница со старой сценой: стену не строим (её держит старая сцена)."""
    for cx, cz in cells:
        g.edge((cx, cz), (cx + d[0], cz + d[1]), "open")


def build(scene, root, rooms, edges, shared, holes, props, torches, candles, loot, rich=False):
    b.scene(scene, "Node3D", root)
    g = Grid(b, scene, 0.0)
    for name, kw, xs, zs in rooms:
        if name not in g.regions:
            g.region(name, **kw)
        g.room(name, xs, zs)
    for cells, d in shared:
        open_side(g, cells, d)
    for a, c, kind in edges:
        g.edge(a, c, kind)
    for cell, out in holes:
        assert cell in g.cells and out not in g.cells, (cell, out)
        g.edge(cell, out, "hole")
    g.build()
    for name, x, z, ry, y in props:
        g.put("Props", f"{P}{name}/{name}.tscn", name.title().replace("_", ""), x, y, z, ry)
    for cell, side, y in torches:
        x, z, ry = on_wall(cell, side)
        g.put("Lights", TORCH, "Torch", x, y, z, ry)
    for x, z, y in candles:
        g.put("Lights", CANDLES, "Candles", x, y, z)
    for kind, x, y, z in loot:
        n = g.put("Loot", SMALL if kind == "s" else LARGE, "LootSmall" if kind == "s" else "LootLarge", x, y, z)
        if rich:
            b.set(scene, n, "table", "res://items/loot_tables/loot_%s_rich.tres" % ("small" if kind == "s" else "large"))
    return g


# ===== Часть 1 =====================================================================================
W, E3 = (-21, -18, -15), (15, 18, 21)
KITCHEN_Z, BAKERY_Z = (-52.5, -55.5, -58.5), (-61.5, -64.5, -67.5)
SERV_Z = (-52.5, -55.5, -58.5, -61.5, -64.5, -67.5)
G1 = [(15, -70.5), (15, -73.5), (15, -76.5), (15, -79.5), (15, -82.5), (12, -82.5), (9, -82.5)]
build("res://levels/castle/part_1/part_1_wings.tscn", "Wings",
      rooms=[("kitchen", TALL, W, KITCHEN_Z), ("bakery", TALL, W, BAKERY_Z), ("servants", TALL, E3, SERV_Z)]
      + [("gallery", dict(roof=True), (cx,), (cz,)) for cx, cz in G1],
      edges=[((-18, -52.5), (-18, -49.5), "door"),     # кухня — двор
             ((-15, -58.5), (-12, -58.5), "door"),     # кухня — зал
             ((-18, -58.5), (-18, -61.5), "door"),     # кухня — пекарня
             ((18, -52.5), (18, -49.5), "door"),       # людская — двор
             ((15, -52.5), (12, -52.5), "door"),       # людская — зал
             ((15, -67.5), (15, -70.5), "door"),       # людская — галерея
             ((9, -82.5), (6, -82.5), "door")],        # галерея — башня (этаж 0)
      shared=[([(cx, -52.5) for cx in W + E3], (0, 3)),             # северная стена двора
              ([(-15, cz) for cz in KITCHEN_Z + BAKERY_Z], (3, 0)),  # западная стена зала
              ([(15, cz) for cz in SERV_Z], (-3, 0))],               # восточная стена зала
      holes=[((-21, -55.5), (-24, -55.5)),     # кухня
             ((-21, -64.5), (-24, -64.5)),     # пекарня
             ((21, -61.5), (24, -61.5)),       # людская
             ((15, -76.5), (18, -76.5))],      # северная галерея
      props=[("campfire", -21.3, -59.6, 0, 0),            # очаг кухни
             ("table_medium", -17.0, -55.6, 90, 0),
             ("barrel", -21.9, -51.7, 0, 0), ("keg", -14.3, -51.8, 0, 0),
             ("shelves", -14.1, -55.0, -90, 0),
             ("crates_stacked", -21.8, -68.3, 15, 0), ("crate_pile", -15.2, -68.1, 0, 0),
             ("barrel_stack", -14.3, -63.6, -90, 0), ("table_medium", -17.6, -65.4, 0, 0),
             ("bed_simple", 20.9, -54.2, -90, 0), ("bed_simple", 20.9, -67.0, -90, 0),
             ("bed_simple", 15.1, -60.6, 90, 0), ("bed_simple", 15.1, -63.6, 90, 0),
             ("table_medium", 18.2, -59.2, 0, 0), ("chair", 18.2, -57.6, 180, 0), ("trunk", 21.2, -57.4, -90, 0),
             ("banner", 15.0, -84.0, 0, 0.6), ("crate", 16.0, -83.3, 20, 0), ("weapon_rack", 13.9, -72.5, 90, 0)],
      torches=[((-15, -64.5), "e", 2), ((15, -58.5), "w", 2), ((15, -73.5), "w", 2)],
      candles=[(-16.6, -65.0, 0.8), (18.6, -59.6, 0.8), (12.0, -83.5, 0)],
      loot=[("s", -17.4, 0.8, -55.0), ("s", -21.6, 0, -53.2), ("s", -17.0, 0.8, -66.0), ("l", -14.6, 0, -61.0),
            ("s", 17.6, 0.8, -59.6), ("s", 20.0, 0, -68.0), ("l", 19.5, 0, -65.5), ("s", 14.2, 0, -82.9)])

# ===== Часть 2 =====================================================================================
X3, X2 = (66, 69, 72), (66, 69)
INF_Z = (-43.5, -46.5, -49.5)
GAL_Z = (-52.5, -55.5, -58.5, -61.5, -64.5, -67.5, -70.5)
LIB_Z = (-73.5, -76.5, -79.5, -82.5)
build("res://levels/castle/part_2/part_2_wings.tscn", "Wings",
      rooms=[("infirmary", TALL, X3, INF_Z), ("gallery", TALL, X2, GAL_Z),
             ("library", dict(height=6, ceiling_y=6.19, roof=True), X3, LIB_Z)],
      edges=[((66, -46.5), (63, -46.5), "door"),       # лазарет — казармы
             ((66, -49.5), (66, -52.5), "door"),       # лазарет — галерея
             ((66, -67.5), (63, -67.5), "door"),       # галерея — двор у колокольни
             ((66, -70.5), (66, -73.5), "door")]       # галерея — библиотека
      + [((72, cz), (75, cz), "shelves") for cz in (-76.5, -79.5, -82.5)]
      + [((cx, -82.5), (cx, -85.5), "shelves") for cx in (66, 69)],
      shared=[([(66, cz) for cz in INF_Z + GAL_Z + LIB_Z], (-3, 0))],
      holes=[((72, -46.5), (75, -46.5)),       # лазарет
             ((69, -61.5), (72, -61.5)),       # галерея
             ((72, -73.5), (75, -73.5))],      # библиотека
      props=[("bed", 66.5, -43.6, 180, 0), ("bed", 69.5, -43.6, 180, 0), ("bed", 72.5, -43.6, 180, 0),
             ("bed_simple", 72.4, -49.4, 0, 0), ("table_medium", 69.4, -47.2, 90, 0), ("shelves", 73.1, -43.6, -90, 0),
             ("trunk", 69.6, -50.4, 0, 0),
             ("banner", 70.5, -55.0, -90, 0.6), ("crate", 70.0, -69.2, 30, 0), ("barrel", 70.0, -52.0, 0, 0),
             ("table_long", 69.0, -78.2, 0, 0), ("chair", 67.4, -78.2, 90, 0), ("chair", 70.6, -78.2, -90, 0),
             ("candle_shelf", 66.0, -83.6, 0, 0)],
      torches=[((66, -43.5), "w", 2), ((66, -58.5), "w", 2), ((66, -64.5), "w", 2)],
      candles=[(69.6, -47.8, 0.8), (69.0, -76.6, 0.8), (72.6, -82.8, 0)],
      loot=[("s", 69.0, 0.8, -46.6), ("s", 70.8, 0, -50.6), ("s", 65.6, 0, -71.0),
            ("s", 68.7, 0.8, -79.6), ("s", 72.8, 0, -76.0), ("l", 65.8, 0, -81.0)],
      rich=True)

if __name__ == "__main__" and "--dry" not in sys.argv:
    b.run("wings.json", "--batch")
