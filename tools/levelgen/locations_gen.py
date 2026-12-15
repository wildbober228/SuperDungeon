"""Этап 9: названия локаций (9.2б) и где охотится хоррор-моб (9.3: hunting, part_id). Префаб LocationArea и сцена levels/world/locations/locations.tscn
со всеми локациями мира (коробки в мировых координатах). Сцена подключена к world.tscn, поэтому генератор
пишет locations_new.tscn (--batch), потом `mv locations_new.tscn locations.tscn` (как cellars2_gen.py).
Префаб пересоздаётся только с флагом --prefab.

Коробки: (x0, x1, z0, z1) по полу, высота — по слою. Погреба: пол y = −3. Поверхность: пол y = 0.
Этажи башен — по 3 м. Точка игрока — ноги + 0.9 м, поэтому слои режутся на −0.6.
"""
import sys
sys.path.insert(0, ".")
from mcpgen import Batch

b = Batch()
PREFAB = "res://levels/pieces/location_area/location_area.tscn"
S = "res://levels/world/locations/locations_new.tscn"
D = "res://levels/world/locations/"

if "--prefab" in sys.argv:
    b.scene(PREFAB, "Area3D", "LocationArea")
    b.set(PREFAB, ".", "script", "res://levels/pieces/location_area/location_area.gd")
    b.set(PREFAB, ".", "collision_layer", 0)
    b.set(PREFAB, ".", "collision_mask", 0)
    b.set(PREFAB, ".", "monitoring", False)
    b.set(PREFAB, ".", "monitorable", False)

UNDER = (-3.6, -0.6)      # погреба
SURF = (-0.6, 20.0)       # поверхность
FOREST = (-6.0, 30.0)


def floors(top_name, names):
    """Этажи башни по 3 м и крыша."""
    out = [(n, (3 * k - 0.6, 3 * k + 2.4)) for k, n in enumerate(names)]
    out.append((top_name, (3 * len(names) - 0.6, 3 * len(names) + 10.0)))
    return out


# регион, имя узла, название, [(x0, x1, z0, z1)], (y0, y1)
LOCS = [
    ("Опушка", "Forest", "", [(-50, 50, -24, 45)], FOREST),
    # Часть 1
    ("Внешний двор и главный зал", "Gate", "Ворота", [(-1.5, 1.5, -30, -24)], SURF),
    ("Внешний двор и главный зал", "Guardhouse", "Кордегардия", [(-13.5, -1.5, -30, -24)], SURF),
    ("Внешний двор и главный зал", "Stash", "Тайник", [(-22.5, -13.5, -30, -24)], SURF),
    ("Внешний двор и главный зал", "Armory", "Оружейная", [(1.5, 22.5, -30, -24)], SURF),
    ("Внешний двор и главный зал", "Courtyard", "Внешний двор", [(-22.5, 22.5, -51, -30)], SURF),
    ("Внешний двор и главный зал", "Hall", "Главный зал", [(-13.5, 13.5, -69, -51)], SURF),
    ("Внешний двор и главный зал", "Corridor", "Узкий коридор", [(-1.5, 1.5, -81, -69)], SURF),
    # Пристройки этапа 9.3 (wings_gen.py)
    ("Внешний двор и главный зал", "Kitchen", "Кухня", [(-22.5, -13.5, -60, -51)], SURF),
    ("Внешний двор и главный зал", "Bakery", "Пекарня", [(-22.5, -13.5, -69, -60)], SURF),
    ("Внешний двор и главный зал", "Servants", "Людская", [(13.5, 22.5, -69, -51)], SURF),
    ("Внешний двор и главный зал", "NorthGallery", "Северная галерея",
     [(13.5, 16.5, -84, -69), (7.5, 13.5, -84, -81)], SURF),
]
for i, (name, ys) in enumerate(floors("Крыша башни", ["Башня — караульня", "Башня — кладовая",
                                                     "Башня — казарма", "Башня — стрелковая",
                                                     "Башня — покои коменданта"])):
    LOCS.append(("Внешний двор и главный зал", f"Tower{i}", name, [(-4.5, 7.5, -93, -81)], ys))

LOCS += [
    # Погреба
    ("Погреба", "Store", "Кладовые", [(-13.5, 1.5, -48, -36)], UNDER),
    ("Погреба", "Passage", "Главный ход", [(-4.5, 1.5, -81, -48)], UNDER),
    ("Погреба", "Crypt", "Склеп", [(-16.5, -4.5, -69, -57)], UNDER),
    ("Погреба", "Wine", "Винный погреб", [(1.5, 13.5, -69, -57)], UNDER),
    ("Погреба", "Dungeon", "Темница", [(-7.5, 4.5, -93, -81)], UNDER),
    ("Погреба", "Gallery", "Западная галерея",
     [(-19.5, -16.5, -78, -45), (-16.5, -13.5, -48, -45), (-16.5, -4.5, -78, -75)], UNDER),
    ("Погреба", "Tunnel", "Главный туннель", [(13.5, 28.5, -60, -54)], UNDER),
    ("Погреба", "North", "Северный туннель",
     [(1.5, 40.5, -78, -72), (4.5, 7.5, -72, -69), (37.5, 40.5, -72, -69)], UNDER),
    ("Погреба", "Drain", "Сток", [(16.5, 25.5, -81, -69)], UNDER),
    ("Погреба", "Lair", "Логово", [(40.5, 52.5, -84, -72)], UNDER),
    ("Погреба", "South", "Южный лаз",
     [(1.5, 31.5, -45, -42), (28.5, 31.5, -51, -45), (13.5, 16.5, -54, -51)], UNDER),
    ("Погреба", "Ossuary", "Костница", [(10.5, 19.5, -51, -45)], UNDER),
    ("Погреба", "Cistern", "Цистерна", [(28.5, 52.5, -69, -51), (34.5, 37.5, -51, -45)], UNDER),
    ("Погреба", "Niches", "Ниша",
     [(1.5, 4.5, -54, -51), (-22.5, -19.5, -54, -51), (28.5, 31.5, -81, -78), (7.5, 10.5, -42, -39)], UNDER),
    # Часть 2
    ("Казармы и часовня", "Store2", "Кладовая казарм", [(31.5, 37.5, -51, -42)], SURF),
    ("Казармы и часовня", "Barracks", "Казармы", [(37.5, 64.5, -51, -42)], SURF),
    ("Казармы и часовня", "Mess", "Трапезная", [(31.5, 40.5, -72, -51)], SURF),
    ("Казармы и часовня", "Cloister", "Клуатр",
     [(40.5, 52.5, -72, -51), (52.5, 64.5, -54, -51), (52.5, 64.5, -72, -66)], SURF),
    ("Казармы и часовня", "Chapel", "Часовня", [(31.5, 64.5, -84, -72)], SURF),
    ("Казармы и часовня", "Infirmary", "Лазарет", [(64.5, 73.5, -51, -42)], SURF),
    ("Казармы и часовня", "EastGallery", "Восточная галерея", [(64.5, 70.5, -72, -51)], SURF),
    ("Казармы и часовня", "Library", "Библиотека", [(64.5, 73.5, -84, -72)], SURF),
]
for i, (name, ys) in enumerate(floors("Крыша колокольни", ["Колокольня — притвор", "Колокольня — ризница",
                                                          "Колокольня — келья звонарей", "Колокольня — оружейная",
                                                          "Колокольня — палата реликвий"])):
    LOCS.append(("Казармы и часовня", f"Belfry{i}", name, [(52.5, 64.5, -66, -54)], ys))

# Где охотится хоррор-моб: погреба и помещения частей замка. Не охотится: опушка, ворота, дворы, башни и крыши.
NO_HUNT = {"Forest", "Gate", "Courtyard", "Cloister"}
PART = {"Внешний двор и главный зал": "part_1", "Казармы и часовня": "part_2"}

b.scene(S, "Node3D", "Locations")
shapes = {}
for region, node, title, boxes, (y0, y1) in LOCS:
    hunt = node not in NO_HUNT and not node.startswith(("Tower", "Belfry"))
    b.inst(S, ".", PREFAB, node, region=region, display_name=title, hunting=hunt)
    if region in PART:
        b.set(S, node, "part_id", PART[region])
    for k, (x0, x1, z0, z1) in enumerate(boxes):
        size = (round(x1 - x0, 2), round(y1 - y0, 2), round(z1 - z0, 2))
        key = "box_%gx%gx%g" % size
        if key not in shapes:
            shapes[key] = D + key.replace(".", "_") + ".tres"
            b.res(shapes[key], "BoxShape3D", size=size)
        b.add(S, node, "CollisionShape3D", f"Box{k + 1}",
              pos=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), shape=shapes[key])

# Источники звука остаются детьми локаций при пересборке мира.
sounds = {
    "drop": ("castle/drop.wav", -10, 1.0, 2.5, 6, 1),
    "step": ("kenney_impact/Audio/footstep_concrete_003.ogg", -13, 0.82, 14, 26, 3),
    "chain": ("oga_80_rpg/chain_02.ogg", -19, 0.67, 12, 24, 1),
    "beam": ("kenney_rpg/Audio/creak3.ogg", -16, 0.72, 9, 17, 1),
    "book": ("oga_80_rpg/book_02.ogg", -16, 0.88, 12, 20, 1),
}
for room, cue, pos in [
    ("Cistern", "drop", (42, -2.5, -59)), ("Crypt", "step", (-12, -2.7, -65)),
    ("Wine", "drop", (6, -2, -62)), ("Dungeon", "chain", (-4, -2, -88)),
    ("Hall", "beam", (-3, 3, -58)), ("Kitchen", "beam", (-19, 2, -56)),
    ("Barracks", "step", (51, 0.3, -46)), ("Chapel", "chain", (49, 3, -77)),
    ("Library", "book", (68, 1, -78)), ("Infirmary", "beam", (69, 2, -45)),
]:
    path, db, pitch, low, high, beats = sounds[cue]
    b.add(S, room, "AudioStreamPlayer3D", "Ambience", pos=pos, stream="res://assets/sounds/" + path,
          volume_db=db, unit_size=4.5, max_distance=18.0, bus="Ambient",
          script="res://levels/pieces/location_area/room_sound.gd",
          interval={"x":low, "y":high}, beats=beats, base_pitch=pitch)

print("локаций:", len(LOCS), "форм:", len(shapes))
if __name__ == "__main__" and "--dry" not in sys.argv:
    b.run("locations.json", "--batch")
