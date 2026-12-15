# Источники ассетов

Игра приватная, некоммерческая. Всё ниже скачано 2026-12-13.

## Модели

| Папка | Что | Автор, источник | Лицензия | Изменения |
|---|---|---|---|---|
| `models/kaykit_dungeon/` | KayKit Dungeon Pack 1.1 Free: стены, полы, лестницы, колонны, факелы, мебель, лут. Только glTF | Kay Lousberg, https://kaylousberg.itch.io/kaykit-dungeon-pack | CC0 (`License.txt`) | Атлас `dungeon_texture.png` затемнён (яркость ×0.6, насыщенность ×0.7, холоднее). Оригинал: `originals/kaykit_dungeon_texture.png` |
| `models/kaykit_adventurers/` | KayKit Adventurers 2.0 Free: персонажи (`characters/`), оружие и щиты (`items/`) | Kay Lousberg, https://kaylousberg.itch.io/kaykit-adventurers | CC0 (`License.txt`) | Текстура рыцаря `Knight_knight_texture.png` (извлечена из glb) затемнена. Оригинал: `originals/kaykit_knight_texture.png` |
| `models/kaykit_animations/` | KayKit Character Animations 1.1 Free, риг Rig_Medium | Kay Lousberg, https://kaylousberg.itch.io/kaykit-character-animations | CC0 (`License.txt`) | — |
| `models/viewmodel/viewmodel_sword.glb` | Руки PSX с двуручным мечом KayKit (уменьшен до 1.4 м) в хвате, действие `sword_idle` | собрано в Blender из `psx_arms` и `kaykit_adventurers/items/sword_2handed` | CC0 (производное) | Исходник: `originals/viewmodel_source.blend` |
| `models/lantern/lantern.glb` | Фонарь на пояс, 104 грани | смоделирован Claude в Blender 2026-12-13 | свой | — |
| `models/viewmodel/viewmodel_sword.glb` (v2, этап 2) | Руки PSX в латах (перекрашены) + свой двуручник, 7 анимаций боя | Claude, `tools/blender/viewmodel_build.py` 2026-12-13 | CC0 руки + свой меч | Исходник: `originals/viewmodel_v2.blend` |
| `models/dummy/dummy.glb` | Тренировочный манекен-квинтана | смоделирован Claude, `tools/blender/dummy_build.py` 2026-12-13 | свой | — |
| `models/zombie/zombie_texture.png` | Атлас варвара KayKit, перекрашенный в зомби (PIL) | из KayKit Adventurers | CC0 | кожа — трупная зелень, одежда темнее |
| `models/kaykit_forest/` | KayKit Forest Nature Pack 1.0 Free: деревья, сухие деревья, камни, кусты, трава. Только glTF. Скачано 2026-12-13 (архив 6.1 МБ, в проекте 1.9 МБ) | Kay Lousberg, https://kaylousberg.itch.io/kaykit-forest | CC0 (`License.txt`) | Атлас `forest_texture.png` затемнён (яркость ×0.5, насыщенность ×0.6, холоднее). Оригинал: `originals/kaykit_forest_texture.png` |
| `models/loot/` | Кольцо, кубок, ожерелье, самоцвет, статуэтка, канделябр | смоделированы Claude, `tools/blender/loot_build.py` 2026-12-13 | свой | — |
| `resources/gear/icons/*.png` (в `res://`, не в `assets/`) | Иконки снаряжения: меч (модель KayKit `sword_2handed_color`), фонарь (свой), броня, амулет, рюкзак (свои, bmesh) | Claude, `tools/blender/gear_build.py` 2026-12-13 | CC0 / свой | — |
| `models/campfire/campfire.glb` | Костёр: брёвна шалашом, кольцо камней, зола | смоделирован Claude, `tools/blender/campfire_build.py` 2026-12-13 | свой | — |
| `models/kaykit_skeletons/` | KayKit Skeletons 1.1 Free: воин, разбойник (лучник), маг, миньон; клинок, топор, щиты, посох, стрелы, колчан, арбалет. Только glTF. Скачано 2026-12-13 (архив 7.7 МБ, в проекте 1.6 МБ) | Kay Lousberg, https://kaylousberg.itch.io/kaykit-skeletons | CC0 (`License.txt`) | Атлас затемнён (яркость ×0.62, насыщенность ×0.65, холоднее): `characters/Skeleton_*_skeleton_texture.png` и `items/skeleton_texture.png`. Оригинал: `originals/kaykit_skeleton_texture.png`. Лук лучника — `kaykit_adventurers/items/bow_withString.gltf` |
| `models/psx_arms/` | PSX First Person Arms Free v1.1: руки с ригом, текстуры | Drillimpact, https://drillimpact.itch.io/psx-first-person-arms-free | CC0 (по странице itch.io) | — |

## Анимации (исходники, в игре не используются)

| Папка | Что | Источник | Лицензия |
|---|---|---|---|
| `originals/mixamo/` | «Great Sword Attack», «Two Hand Sword Combo» (FBX, 30 к/с) и треки хвата из них | Mixamo (Adobe), скачал пользователь 2026-12-13 | бесплатно для проектов по условиям Mixamo |

## Звуки

Скачано 2026-12-13. Звуки-заглушки (синтез) удалены, генератор остался в `tools/synth_sfx.py`.

| Папка | Что | Источник | Лицензия |
|---|---|---|---|
| `sounds/kenney_impact/` | Kenney Impact Sounds: удары по металлу, латам, дереву, мягкие, кулаком; шаги по камню, дереву, траве | https://kenney.nl/assets/impact-sounds (скачал пользователь) | CC0 (`License.txt`) |
| `sounds/kenney_rpg/` | Kenney RPG Audio: пряжки и ремни, скрежет клинка, двери, монеты, шаги | https://kenney.nl/assets/rpg-audio (скачал пользователь) | CC0 (`License.txt`) |
| `sounds/mixkit/` | Mixkit: свисты и удары меча, плоть, металл, доспехи, скрежет; рык, дыхание, боль и смерть зомби (24 файла, превью mp3 128 кбит/с) | https://mixkit.co/free-sound-effects/ (sword, monster, zombie) | Mixkit Sound Effects Free License: бесплатно в проектах, без указания автора, нельзя распространять как звуки отдельно |
| `sounds/oga_80_rpg/` | «80 CC0 RPG SFX»: заклинания, огонь, камни, дерево, существа, монеты (80 ogg). Скачано 2026-12-13, 1.8 МБ. Скелетам взяты `spell_*`, `spell_fire_04/06/07`, `wood_01–03`, `item_wood_02`, `stones_01–03` | rubberduck, https://opengameart.org/content/80-cc0-rpg-sfx | CC0 |
| `sounds/bigsoundbank/` | BigSoundBank (Joseph Sardin): «Sword», «Sword Through the Air», «Sword That Cuts», свисты 1795–1797 (тишина в начале обрезана), шаги по гравию и каменной лестнице (длинные записи, порежем для опушки) | https://bigsoundbank.com | CC0 |

## Текстуры

| Папка | Что | Источник | Лицензия |
|---|---|---|---|
| `textures/polyhaven/stone_brick_wall_001/` | каменная кладка, 1k: diff, nor_gl, rough | https://polyhaven.com/a/stone_brick_wall_001 | CC0 |
| `textures/polyhaven/floor_pattern_01/` | каменный пол, 1k | https://polyhaven.com/a/floor_pattern_01 | CC0 |
| `textures/polyhaven/concrete_wall_008/` | грязный бетон (слой грязи), 1k | https://polyhaven.com/a/concrete_wall_008 | CC0 |
| `textures/polyhaven/forrest_ground_01/` | лесная земля (опушка), 1k: diff, nor_gl, rough; скачано 2026-12-13, 2.5 МБ | https://polyhaven.com/a/forrest_ground_01 | CC0 |
| `textures/polyhaven/brown_mud_leaves_01/` | грязь с листьями (тропа к замку), 1k; скачано 2026-12-13, 3.3 МБ | https://polyhaven.com/a/brown_mud_leaves_01 | CC0 |

## Шрифты

| Файл | Источник | Лицензия |
|---|---|---|
| `fonts/AlegreyaSC-Regular.ttf` (заголовки, кнопки) | https://github.com/google/fonts/tree/main/ofl/alegreyasc | SIL OFL 1.1 |
| `fonts/AlegreyaSans-Regular.ttf` (основной текст) | https://github.com/google/fonts/tree/main/ofl/alegreyasans | SIL OFL 1.1 |

## Сгенерировано Codex (2026-12-13)

Исходники в `originals/codex/`.

| Где используется | Что |
|---|---|
| `res://ui/main_menu/menu_bg.jpg` | фон меню: замок на холме ночью, low poly |
| `res://ui/theme/panel_frame.png` | рамка панели, 9-slice (уменьшена до 384 px) |
| `res://ui/theme/button_*.png` | кнопка; состояния наведения, нажатия и недоступности получены PIL из одной картинки |

## Свои текстуры эффектов (нарисованы скриптом, 2026-12-14)

`tools/fx_textures.py` (PIL, многоугольники под low poly), без внешних источников.

| Где используется | Что |
|---|---|
| `res://assets/textures/fx/blood_splatter.png` | пятно крови на полу |
| `res://assets/textures/fx/ichor_splatter.png` | чёрная жижа (пока не используется) |
| `res://assets/textures/fx/wound_cuts.png` | порезы на теле зомби |
| `res://assets/textures/fx/bone_cracks.png` | трещины на костях скелетов |
