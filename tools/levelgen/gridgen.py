"""Сетка комнат 3×3 м → вызовы MCP: полы, потолки, стены, проёмы, колонны на углах.

Клетка задаётся центром (cx, cz): cx кратно 3, cz = 3k − 1.5 (как в Части 1).
Стена между клетками лежит на линии x = cx ± 1.5 или z = cz ± 1.5.
Регион — комната: внутри региона стен нет, на границе регионов и снаружи — стены.
"""
from mcpgen import deg

P = "res://levels/pieces/"
PIECE = {
    "wall": P + "wall/wall.tscn",
    "wall_tall": P + "wall_tall/wall_tall.tscn",
    "door": P + "wall_doorway/wall_doorway.tscn",
    "bars": P + "wall_bars/wall_bars.tscn",
    "broken": P + "wall_broken/wall_broken.tscn",
    "beams": P + "wall_beams/wall_beams.tscn",
    "window": P + "wall_window/wall_window.tscn",
    "tall_window": P + "wall_tall_window/wall_tall_window.tscn",
    "arched": P + "wall_tall_arched/wall_tall_arched.tscn",
    "shelves": P + "wall_shelves/wall_shelves.tscn",
    "hole": P + "horror_hole/horror_hole.tscn",
    "pillar": P + "pillar/pillar.tscn",
    "floor": P + "floor/floor.tscn",
    "floor_dirt": P + "floor_dirt/floor_dirt.tscn",
    "ceiling": P + "ceiling/ceiling.tscn",
}


class Region:
    def __init__(self, name, height=3, floor="floor", wall="wall", ceiling=True, ceiling_y=None, roof=False):
        self.name = name
        self.height = height
        self.floor = floor
        self.wall = wall
        self.ceiling = ceiling
        # Высота потолка над полом региона: по умолчанию под полом следующего этажа (как в башне).
        self.ceiling_y = height - 0.16 if ceiling_y is None else ceiling_y
        self.roof = roof


class Grid:
    def __init__(self, batch, scene, base_y=0.0, parent="."):
        self.b = batch
        self.s = scene
        self.y = base_y
        self.parent = parent
        self.regions = {}
        self.cells = {}
        self.edges = {}        # ключ ребра → вид ("door", "open", "bars", …)
        self.no_floor = set()
        self.no_ceiling = set()
        self.counter = {}
        self.groups = set()

    # --- описание ---------------------------------------------------------
    def region(self, name, **kw):
        self.regions[name] = Region(name, **kw)

    def room(self, region, xs, zs):
        for cx in xs:
            for cz in zs:
                self.cells[(cx, cz)] = region

    @staticmethod
    def key(a, b):
        return tuple(sorted((a, b)))

    def edge(self, a, b, kind):
        self.edges[self.key(a, b)] = kind

    # --- сборка -----------------------------------------------------------
    def group(self, name):
        path = name if self.parent == "." else f"{self.parent}/{name}"
        if path not in self.groups:
            self.b.add(self.s, self.parent, "Node3D", name)
            self.groups.add(path)
        return path

    def put(self, group, src, prefix, x, y, z, ry=0.0):
        g = self.group(group)
        self.counter[prefix] = self.counter.get(prefix, 0) + 1
        n = f"{prefix}{self.counter[prefix]}"
        self.b.inst(self.s, g, src, n, pos=(x, y, z), rot=(0, deg(ry), 0))
        return f"{g}/{n}"

    def _stack(self, kind, height):
        """Куски стены снизу вверх: [(сцена, dy)]."""
        if kind == "open":
            return []
        if height <= 3:
            return [(PIECE[kind], 0)]
        # 6 м: цельные высокие куски или низ + простая стена сверху.
        if kind in ("wall", "wall_tall"):
            return [(PIECE["wall_tall"], 0)]
        if kind in ("tall_window", "arched"):
            return [(PIECE[kind], 0)]
        return [(PIECE[kind], 0), (PIECE["wall"], 3)]

    def build(self, group_prefix=""):
        gw, gf, gc, gp = (group_prefix + n for n in ("Walls", "Floors", "Ceilings", "Corners"))
        dirs = ((3, 0), (-3, 0), (0, 3), (0, -3))
        done = set()
        wall_edges = {}   # (вершина) → список направлений стен, для колонн
        for (cx, cz), rname in sorted(self.cells.items()):
            reg = self.regions[rname]
            if reg.floor and (cx, cz) not in self.no_floor:
                self.put(gf, PIECE[reg.floor], "Floor", cx, self.y, cz)
            if reg.ceiling and (cx, cz) not in self.no_ceiling:
                self.put(gc, PIECE["ceiling"], "Ceiling", cx, self.y + reg.ceiling_y, cz)
            if reg.roof:
                self.put(group_prefix + "Roofs", PIECE["floor"], "Roof", cx, self.y + reg.height, cz)
            for dx, dz in dirs:
                n = (cx + dx, cz + dz)
                k = self.key((cx, cz), n)
                if k in done:
                    continue
                done.add(k)
                other = self.cells.get(n)
                kind = self.edges.get(k)
                if other == rname and kind is None:
                    continue
                if kind is None:
                    kind = reg.wall if other is None else "wall"
                height = max(reg.height, self.regions[other].height if other else 0)
                # Лицо стены — внутрь этой клетки.
                if dx:
                    x, z = cx + dx / 2, cz
                    ry = -90 if dx > 0 else 90
                    verts = ((x, z - 1.5), (x, z + 1.5))
                    axis = "z"
                else:
                    x, z = cx, cz + dz / 2
                    ry = 180 if dz > 0 else 0
                    verts = ((x - 1.5, z), (x + 1.5, z))
                    axis = "x"
                pieces = self._stack(kind, height)
                for src, dy in pieces:
                    self.put(gw, src, "Wall", x, self.y + dy, z, ry)
                if pieces:
                    for v in verts:
                        wall_edges.setdefault(v, []).append((axis, height))
        # Колонны: углы, Т-стыки и концы стен (на прямом ходе не нужны).
        for (vx, vz), walls in sorted(wall_edges.items()):
            axes = {a for a, _ in walls}
            if len(walls) == 2 and len(axes) == 1:
                continue
            top = max(h for _, h in walls)
            for dy in range(0, int(top), 3):
                self.put(gp, PIECE["pillar"], "Corner", vx, self.y + dy, vz)
