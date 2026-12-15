"""Rebuild the two static stage 10 scenes. Run from the project root."""
from pathlib import Path
from math import radians
from collections import Counter

OUT = Path("levels/castle")
refs, nodes, counts = {}, [], Counter()


def ref(path, kind="PackedScene"):
    key = refs.setdefault((path, kind), str(len(refs)+1))
    return f'ExtResource("{key}")'


def piece(kind, x, y, z, angle=0, *, parent=".", path=None, props=""):
    path = path or f"levels/pieces/{kind}/{kind}.tscn"
    name = kind.title().replace("_", "")
    counts[name] += 1
    name += str(counts[name])
    assert Path(path).exists(), path
    node = f'[node name="{name}" parent="{parent}" instance={ref(path)}]\nposition = Vector3({x}, {y}, {z})'
    if angle:
        node += f"\nrotation = Vector3(0, {radians(angle):.8f}, 0)"
    nodes.append(node + ("\n"+props if props else ""))
    return name


def finish(filename, name, extra=""):
    header = f"[gd_scene load_steps={len(refs)+1} format=3]\n\n"
    for (path, kind), key in refs.items():
        header += f'[ext_resource type="{kind}" path="res://{path}" id="{key}"]\n'
    header += f'\n[node name="{name}" type="Node3D"]'+extra
    (OUT/filename).write_text(header+"\n\n"+"\n\n".join(nodes)+"\n")
    refs.clear()
    nodes.clear()
    counts.clear()


def enemy(kind, x, y, z):
    scene = ref(f"actors/enemies/{kind}/{kind}.tscn")
    piece("guard", x, y+0.08, z, 180, path="actors/enemies/enemy_spawn_point.tscn",
          props="enemy_scene = "+scene)


def loot(x, y, z):
    table = ref("items/loot_tables/loot_small_rich.tres", "Resource")
    piece("cache", x, y, z, path="levels/pieces/loot_spawn/loot_spawn_small.tscn",
          props="table = "+table)


def location(title, x, y, z, w, h, d, region="Катакомбы", hunt=True):
    path = f'levels/castle/vol_{w}_{h}_{d}.tres'
    Path(path).write_text(f'[gd_resource type="BoxShape3D" format=3]\n\n[resource]\nsize = Vector3({w}, {h}, {d})\n')
    if title:
        part = "" if region == "Катакомбы" else "part_3"
        parent = piece("location_area", x,y,z, props=f'region = "{region}"\ndisplay_name = "{title}"\nhunting = {str(hunt).lower()}\npart_id = &"{part}"')
        if title in ["Зал усопших","Костница","Тронный зал"]:
            clip = "castle/drop.wav" if title=="Зал усопших" else "oga_80_rpg/chain_02.ogg"
            sound = ref("assets/sounds/"+clip,"AudioStream")
            script = ref("levels/pieces/location_area/room_sound.gd","Script")
            nodes.append(f'[node name="Echo" type="AudioStreamPlayer3D" parent="{parent}"]\nposition = Vector3(3,0,1)\nstream = {sound}\nbus = &"Ambient"\nunit_size = 4.0\nvolume_db = -14.0\nmax_distance = 15.0\nscript = {script}\nbase_pitch = 0.73')
    else:
        parent = piece("zone_area", x,y,z)
    nodes.append(f'[node name="Volume" type="CollisionShape3D" parent="{parent}"]\nshape = {ref(path,"Shape3D")}')


# North stair from the chapel, two paths around a sealed ossuary, stairs to the keep.
tiles = set()
def room(x0,x1,n0,n1):
    for x in range(x0,x1+1,3):
        for n in range(n0,n1,3):
            tiles.add((x,n+1.5))


room(45,45,84,90)
room(39,51,90,102)
room(36,39,96,105)
room(30,48,105,111)
room(48,51,102,111)
room(21,27,96,111)
room(12,21,102,108)
room(9,15,99,111)
room(12,12,111,117)
for x,n in sorted(tiles):
    stair = n<90 or n>111
    if not stair:
        piece("floor_dirt",x,-3,-n)
        piece("ceiling",x,-0.16,-n)
    for dx,dn,angle in [(0,3,0),(0,-3,180),(3,0,-90),(-3,0,90)]:
        if (x+dx,n+dn) in tiles or n+dn<84 or n+dn>117:
            continue
        a,b = x+dx/2,n+dn/2
        hole = (a,b) in [(45,102),(22.5,97.5),(10.5,109.5),(30,111),(51,90)]
        piece("horror_hole" if hole else "wall",a,-3,-b,angle)
        if stair:
            piece("wall",a,0,-b,angle)
            if dx>0:
                piece("ceiling",x,3,-n)
piece("torch_wall",43.9,1.3,-86,90)
piece("torch_wall",10.9,1.3,-115,90)
piece("stairs_long",45,-3,-84,180)
piece("stairs_long",12,-3,-117)
# Leave the centre aisle clear for the party and the pursuing creature.
for x in (43,47):
    for n in (94.5,98):
        piece("sarcophagus",x,-3,-n)
for x in (21,27):
    for n in (99,102,108):
        piece("sarcophagus",x,-3,-n,90 if x==21 else -90)
for x,n in [(45,97),(24,103)]:
    nodes.append(f'[node name="ColdLight{x}" type="OmniLight3D" parent="."]\nposition = Vector3({x},-0.8,{-n})\nlight_color = Color(0.35,0.6,0.95,1)\nlight_energy = 0.85\nomni_range = 5.0\ndistance_fade_enabled = true\ndistance_fade_begin = 18.0')
for x,n in [(42,93),(48,93),(42,99),(48,99),(24,99),(24,105),(12,102)]:
    piece("pillar",x,-3,-n)
for x,n,a in [(39,90.4,0),(51,110.6,180),(33,110.6,180),(21,96.4,0),(9,99.4,0)]:
    piece("torch_wall",x,-1,-n,a)
for x,n in [(41,93),(49,99),(25,99),(11,102),(37,104),(47,107),(15,109)]:
    piece("candles",x,-3,-n)
    piece("rubble",x+0.4,-3,-n)
for x,n in [(46,93),(40,100),(50,109),(34,107),(22,100),(10,109)]:
    piece("dust",x,-1.45,-n,path="levels/castle/cellars/dust.tscn")
for x,n in [(40,91),(50,100),(49,109),(23,97),(26,109),(10,100),(15,110)]:
    loot(x,-3,-n)
for kind,x,n in [('warrior',42,96),('zombie',49,95),('archer',50,108),('zombie',37,99),
                 ('warrior',30,108),('mage',24,97),('warrior',22.5,106),('zombie',9,105)]:
    enemy(kind if kind=="zombie" else "skeleton_"+kind,x,-3,-n)
location("",30,-2,-103,48,3,28)
location("Зал усопших",45,-1.9,-95,15,2.8,14)
location("Обходная галерея",39,-1.9,-106.5,27,2.8,9)
location("Костница",24,-1.9,-103.5,9,2.8,15)
location("Северный ход",13.5,-1.9,-107,12,2.8,20)
finish("catacombs.tscn","Catacombs")

# Courtyard and the square keep. Alternate staircases between floors.
for x in range(3,25,3):
    for n in [118.5,121.5,124.5]:
        piece("floor",x,0,-n)
    if x!=12:
        piece("wall",x,0,-117,180)
    if x not in (9,12,15,18):
        piece("wall",x,0,-126)
for x,a in [(1.5,90),(25.5,-90)]:
    for n in [118.5,121.5,124.5]:
        piece("wall",x,0,-n,a)
        piece("parapet",x,3,-n,a)
for x in [6,21]:
    piece("torch_wall",x,2,-125.6)
    piece("pillar",x,0,-120)
    piece("banner",x,0.6,-117,180,path="levels/pieces/banner/banner_red.tscn")
for x in [3,24]:
    piece("barrel_stack",x,0,-118.5)
    loot(x,0,-124)
enemy("skeleton_warrior",9,0,-123)
enemy("skeleton_archer",22,0,-122)
enemy("skeleton_warrior",16,0,-120)
location("Двор последней стражи",13.5,2,-121.5,24,6,9,"Донжон",False)
for i,title in enumerate(["Караульная","Арсенал","Зал совета","Тронный зал","Крыша донжона"]):
    y=i*3
    location(title,13.5,y+1.5,-132,12,3,12,"Донжон",False)
    for x in [9,12,15,18]:
        for z in [-127.5,-130.5,-133.5,-136.5]:
            if i and x==(18 if i%2 else 9) and z in (-130.5,-133.5):
                continue
            piece("floor",x,y,z)
            if i: piece("ceiling",x,y-0.16,z)
        for a,b,rot in [(x,-138,0),(x,-126,180),(7.5,-x-118.5,90),(19.5,-x-118.5,-90)]:
            k="wall_window" if i and x in (12,15) else "wall"
            if i==0 and a==12 and b==-126: k="wall_doorway"
            piece("parapet" if i==4 else k,a,y,b,rot)
    for x in (7.5,19.5):
        for z in (-126,-138):
            piece("merlon" if i==4 else "pillar",x,y,z)
    if i==4: break
    piece("stairs_long",9 if i%2 else 18,y,-129 if i%2 else -135,180 if i%2 else 0)
    piece("pillar",13.5,y,-132)
    if i==3:
        piece("banner",12,9.5,-138,path="levels/pieces/banner/banner_blue.tscn")
    piece("torch_wall",12,y+1.9,-137.6)
    piece("banner",15,y+0.5,-138,path="levels/pieces/banner/banner_red.tscn")
    piece(["crate_pile","weapon_rack","shelves","chair"][i],15,y,-136.6,180)
    piece("candles",14.4,y,-131.6)
    loot(15,y,-128)
    enemy(["skeleton_warrior","skeleton_archer","skeleton_mage","skeleton_warrior"][i],12,y,-133)
pole=piece("flagpole",13.5,12,-132,props='data = '+ref("resources/flags/part_3_flag.tres","Resource"))
for i,(x,y,z) in enumerate([(1.5,-3,4),(-1.5,-3,4.5),(0,-6,4),(1,-9,4)]):
    nodes.append(f'[node name="WavePoint{i}" type="Marker3D" parent="{pole}"]\nposition = Vector3({x}, {y}, {z})')
reveal=piece("map_reveal_area",13.5,13.5,-132,props="reveal_size = Vector2(36, 36)")
nodes.append(f'[node name="Shape" type="CollisionShape3D" parent="{reveal}"]\nshape = {ref("levels/castle/part_1/tower_view_shape.tres","Shape3D")}')
finish("donjon.tscn","Donjon")
