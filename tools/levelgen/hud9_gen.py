"""Этап 9: названия локаций, глобальные цели, опыт и навыки. Данные (.tres) и новые сцены HUD — --batch.
Массивы ресурсов (progression.skills, objectives.objectives) и вариант темы XpBar дописываются текстом
(hud9_text.py), подключение в hud.tscn и main — hud9_each.json (--each)."""
import sys
sys.path.insert(0, ".")
from mcpgen import Batch

b = Batch()
SK = "res://resources/skills/"
OB = "res://resources/objectives/"
SC_FONT = "res://assets/fonts/AlegreyaSC-Regular.ttf"
GOLD = {"r": 0.82, "g": 0.68, "b": 0.42, "a": 1.0}

# --- Навыки: id, название, описание ранга, stat, за ранг, проценты ---
SKILLS = [
    ("vitality", "Крепкое тело", "+{v} к запасу здоровья", 0, 12.0, False),
    ("might", "Тяжёлая рука", "Меч бьёт на {v} сильнее", 1, 0.08, True),
    ("haste", "Быстрый клинок", "Удар на {v} быстрее", 2, 0.05, True),
    ("endurance", "Выносливость", "+{v} к запасу выносливости", 3, 12.0, False),
    ("second_wind", "Второе дыхание", "Выносливость восстанавливается на {v} быстрее", 4, 0.10, True),
    ("swift", "Лёгкий шаг", "Ходьба и бег на {v} быстрее", 5, 0.04, True),
    ("bloodthirst", "Жажда крови", "Каждое попадание мечом лечит {v} HP", 6, 2.0, False),
    ("steady", "Стальная стойка", "Блок тратит на {v} меньше выносливости", 7, 0.08, True),
    ("grip", "Мёртвая хватка", "Клинч побеждаешь на {v} быстрее", 8, 0.12, True),
    ("thrift", "Бережливость", "Масло в фонаре горит на {v} медленнее", 9, 0.10, True),
    ("quiet", "Тихий шаг", "Тварь в стенах слышит твой бег, удары и голос на {v} хуже", 10, 0.12, True),
    ("regen", "Живучесть", "+{v} HP в секунду", 11, 0.3, False),
]
for sid, title, desc, stat, per, pct in SKILLS:
    b.res(f"{SK}{sid}.tres", "Resource", script=SK + "skill_data.gd", id=sid, title=title, description=desc,
          stat=stat, per_rank=per, percent=pct, max_rank=5)
b.res(SK + "progression.tres", "Resource", script=SK + "progression_data.gd", first_level_xp=50, xp_growth=1.25,
      max_level=40, choices=3)

# --- Цели ---
OBJ = [
    ("part_1", "Поднимите флаг над Частью 1",
     "Башня за главным залом. Держите E у флагштока и отбивайтесь от волн нежити."),
    ("part_2", "Поднимите флаг над Частью 2",
     "Путь — через погреба: лестница в главном зале, дальше на восток к цистерне. Флаг — на колокольне."),
    ("part_3", "Поднимите флаг над донжоном",
     "Путь к донжону лежит через Катакомбы. Их ещё предстоит найти."),
]
for pid, title, hint in OBJ:
    b.res(f"{OB}{pid}.tres", "Resource", script=OB + "objective_data.gd", title=title, hint=hint, part_id=pid)
b.res(OB + "objectives.tres", "Resource", script=OB + "objective_list.gd", goal="Отбить замок",
      finished="Замок отбит!", side_hint="Добычу — торговцу на опушке. Под землёй не шумите.")

# --- Опыт за мобов ---
for name, xp in (("zombie", 10), ("skeleton_warrior", 15), ("skeleton_archer", 15), ("skeleton_mage", 20),
                 ("training_dummy", 0)):
    b.mod(f"res://resources/enemies/{name}.tres", "xp_reward", xp)

b.res("res://ui/theme/bar_xp_style.tres", "StyleBoxFlat", bg_color={"r": 0.42, "g": 0.6, "b": 0.82, "a": 1.0},
      corner_radius_top_left=2, corner_radius_top_right=2, corner_radius_bottom_right=2,
      corner_radius_bottom_left=2)


def label(scene, parent, name, variation, size=None, align=None, **props):
    path = b.add(scene, parent, "Label", name, unique_name_in_owner=True, mouse_filter=2,
                 theme_type_variation=variation, **props)
    if size:
        b.set(scene, path, "theme_override_font_sizes/font_size", size)
    if align is not None:
        b.set(scene, path, "horizontal_alignment", align)
    return path


def anchors(scene, path, l, t, r, bt, ol, ot, orr, ob):
    for k, v in (("anchor_left", l), ("anchor_top", t), ("anchor_right", r), ("anchor_bottom", bt),
                 ("offset_left", ol), ("offset_top", ot), ("offset_right", orr), ("offset_bottom", ob)):
        b.set(scene, path, k, v)


def full_rect(scene, path):
    anchors(scene, path, 0.0, 0.0, 1.0, 1.0, 0.0, 0.0, 0.0, 0.0)


# --- Название локации ---
LT = "res://ui/hud/location_title/location_title.tscn"
b.scene(LT, "Control", "LocationTitle")
b.set(LT, ".", "script", "res://ui/hud/location_title/location_title.gd")
b.set(LT, ".", "mouse_filter", 2)
full_rect(LT, ".")
r = label(LT, ".", "Region", "HintLabel", 26, 1)
b.set(LT, r, "theme_override_fonts/font", SC_FONT)
b.set(LT, r, "theme_override_colors/font_color", GOLD)
anchors(LT, r, 0.5, 0.0, 0.5, 0.0, -700.0, 250.0, 700.0, 286.0)
p = label(LT, ".", "Place", "HeaderLabel", 64, 1)
b.set(LT, p, "theme_override_colors/font_shadow_color", {"r": 0.0, "g": 0.0, "b": 0.0, "a": 0.9})
b.set(LT, p, "theme_override_constants/shadow_offset_x", 2)
b.set(LT, p, "theme_override_constants/shadow_offset_y", 4)
anchors(LT, p, 0.5, 0.0, 0.5, 0.0, -800.0, 284.0, 800.0, 364.0)

# --- Цели справа сверху ---
OP = "res://ui/hud/objectives/objectives_panel.tscn"
b.scene(OP, "VBoxContainer", "Objectives")
b.set(OP, ".", "script", "res://ui/hud/objectives/objectives_panel.gd")
b.set(OP, ".", "objectives", OB + "objectives.tres")
b.set(OP, ".", "mouse_filter", 2)
b.set(OP, ".", "theme_override_constants/separation", 2)
anchors(OP, ".", 1.0, 0.0, 1.0, 0.0, -560.0, 30.0, -30.0, 330.0)
label(OP, ".", "LocationLine", "HintLabel", 20, 2)
h = label(OP, ".", "Header", "HintLabel", 20, 2, text="Цель")
b.set(OP, h, "theme_override_fonts/font", SC_FONT)
b.set(OP, h, "theme_override_colors/font_color", GOLD)
label(OP, ".", "ObjectiveTitle", "PromptLabel", 26, 2, autowrap_mode=3)
label(OP, ".", "ObjectiveHint", "HintLabel", 19, 2, autowrap_mode=3)
label(OP, ".", "ObjectiveProgress", "HintLabel", 18, 2)
label(OP, ".", "SideHint", "HintLabel", 17, 2, autowrap_mode=3)

# --- Карточка навыка ---
CARD = "res://ui/hud/skills/skill_card.tscn"
b.scene(CARD, "PanelContainer", "SkillCard")
b.set(CARD, ".", "script", "res://ui/hud/skills/skill_card.gd")
b.set(CARD, ".", "mouse_filter", 2)
b.set(CARD, ".", "custom_minimum_size", {"x": 330.0, "y": 160.0})
b.add(CARD, ".", "VBoxContainer", "Box", mouse_filter=2)
b.set(CARD, "Box", "theme_override_constants/separation", 2)
k = label(CARD, "Box", "Key", "PromptLabel", 22, 1)
label(CARD, "Box", "Title", "HeaderLabel", 30, 1)
rk = label(CARD, "Box", "Ranks", "HintLabel", 18, 1)
b.set(CARD, rk, "theme_override_colors/font_color", GOLD)
label(CARD, "Box", "Description", "HintLabel", 20, 1, autowrap_mode=3,
      custom_minimum_size={"x": 290.0, "y": 0.0})

# --- Опыт и выбор навыка ---
LH = "res://ui/hud/skills/level_hud.tscn"
b.scene(LH, "Control", "LevelHud")
b.set(LH, ".", "script", "res://ui/hud/skills/level_hud.gd")
b.set(LH, ".", "mouse_filter", 2)
full_rect(LH, ".")
xp = b.add(LH, ".", "ProgressBar", "XpBar", unique_name_in_owner=True, mouse_filter=2,
           theme_type_variation="XpBar", max_value=1.0, step=0.001, show_percentage=False)
anchors(LH, xp, 0.0, 0.0, 1.0, 0.0, 24.0, 8.0, -24.0, 16.0)
lv = label(LH, ".", "LevelLabel", "HintLabel", 20, 0, text="Ур. 1")
anchors(LH, lv, 0.0, 0.0, 0.0, 0.0, 24.0, 18.0, 300.0, 46.0)
pk = b.add(LH, ".", "VBoxContainer", "Picker", unique_name_in_owner=True, mouse_filter=2)
b.set(LH, pk, "theme_override_constants/separation", 8)
b.set(LH, pk, "alignment", 2)
anchors(LH, pk, 0.5, 1.0, 0.5, 1.0, -560.0, -340.0, 560.0, -120.0)
label(LH, pk, "PickerHeader", "PromptLabel", 26, 1)
cards = b.add(LH, pk, "HBoxContainer", "Cards", mouse_filter=2, alignment=1)
b.set(LH, cards, "theme_override_constants/separation", 16)
for i in (1, 2, 3):
    b.inst(LH, cards, CARD, f"Card{i}", unique_name_in_owner=True)
b.add(LH, ".", "AudioStreamPlayer", "LevelUpSound", unique_name_in_owner=True,
      stream="res://assets/sounds/oga_80_rpg/spell_01.ogg", volume_db=-4.0, bus="SFX")

if __name__ == "__main__" and "--dry" not in sys.argv:
    b.run("hud9.json", "--batch")
