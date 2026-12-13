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
| `sounds/bigsoundbank/` | BigSoundBank (Joseph Sardin): «Sword», «Sword Through the Air», «Sword That Cuts», свисты 1795–1797 (тишина в начале обрезана), шаги по гравию и каменной лестнице (длинные записи, порежем для опушки) | https://bigsoundbank.com | CC0 |

## Текстуры

| Папка | Что | Источник | Лицензия |
|---|---|---|---|
| `textures/polyhaven/stone_brick_wall_001/` | каменная кладка, 1k: diff, nor_gl, rough | https://polyhaven.com/a/stone_brick_wall_001 | CC0 |
| `textures/polyhaven/floor_pattern_01/` | каменный пол, 1k | https://polyhaven.com/a/floor_pattern_01 | CC0 |
| `textures/polyhaven/concrete_wall_008/` | грязный бетон (слой грязи), 1k | https://polyhaven.com/a/concrete_wall_008 | CC0 |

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
