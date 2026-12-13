# SuperDungeon — план реализации (утверждён 2026-12-13)

## Контекст

Проект пустой: есть `project.godot`, доки (`docs/`) и `CLAUDE.md`. Нужен план всей игры по этапам:
у каждого этапа запускаемый результат и способ проверки. Первый этап расписан до нод, остальные крупнее.
Хоррор-моб, финал и сохранение подробно не планируются, под них оставлено место в архитектуре.

**Решения пользователя (2026-12-13), записать в `docs/GameDesign.md`:**
- Обновляемся на **Redot 26.3**.
- Замок из **3 частей и 2 подземелий**: Часть 1 «Внешний двор и главный зал» → Погреба → Часть 2 «Казармы и часовня» → Катакомбы → Часть 3 «Донжон» (финал).
- **Общий кошелёк** команды.
- Друг играет **с Windows**: в конце этапа 1 нужна Windows-сборка.
- **Цель игры:** отбить замок у нежити, подняв флаги на башнях всех трёх частей. Флаг на донжоне (часть 3) — победа.
- **Поднятый флаг освобождает часть:**
  - нежить там больше не возрождается, нового лута почти нет;
  - часть становится безопасным путём, за деньгами приходится идти дальше;
  - флаг виден с опушки.
  - Подземелья не освобождаются никогда: каждый переход между частями остаётся риском из-за хоррор-моба.
- **Захват = удержание с волной:**
  - игроки забираются на вершину башни части и зажимают E у флагштока;
  - флаг медленно ползёт вверх (~60 с), пока на башню волнами лезет нежить;
  - один крутит ворот, остальные держат лестницу.
- **Опушка и замок — один бесшовный мир**, во время игры никаких загрузок.

## Проверка окружения (2026-12-13)

| Что | Состояние |
|---|---|
| Redot MCP | отвечает: проект SuperDungeon, Redot 26.2 (база Godot 4.5.2) |
| Blender MCP | аддон 1.7, протокол 9, Blender 5.3.1, всё актуально |
| Poly Pizza / Poly Haven | обе интеграции включены. Поиск Poly Pizza сейчас падает по таймауту, перепроверю при скачивании |
| Tailscale | установлен и поднят на машине пользователя |

### Почему 26.3: ограничения MCP

Проверено по исходникам тегов `redot-26.2-stable` и `redot-26.3-stable` (`modules/mcp/mcp_tools.cpp`).

| Возможность | 26.2 | 26.3 |
|---|---|---|
| Прикрепить скрипт (`set_prop script`) | нет, молча врёт «Set property» | да, по `res://` пути |
| Поставить ресурс (shape, mesh, material, environment, replication_config) | нет | да, по пути к готовому `.tres` (инлайн-сабресурсов нет) |
| `add_input`, `add_autoload` | пустышки | работают |
| Ресурс со своим `class_name` | нет | `create type=Resource` → `modify script` → `modify` полей |
| Группы нод | нет | нет → `add_to_group()` в `_ready()` скрипта префаба |
| `SceneReplicationConfig` (`properties/N/path`) | нет | нет (JSON не даёт NodePath/int) → `.tres` пишем текстом |
| `run` | один экземпляр, без аргументов, видимое окно | так же |
| `game_control` | только экземпляр из `run`; `click` по `node_path` только для Control | так же |

Отсюда правило работы (дописать в CLAUDE.md): сцены и ресурсы через MCP. Текстом правим только то, что MCP не умеет:
`SceneReplicationConfig` `.tres`, `export_presets.cfg`, кнопки мыши в Input Map (если `add_input` их не примет).
После каждой текстовой правки проверяем: `scene_action get_node` или `resource_action inspect`, затем запуск.

## Сквозная архитектура

### Бесшовный мир: одна сцена, одна загрузка
- **Мир — одна сцена** `levels/world/world.tscn`: опушка + `levels/castle/castle.tscn`.
  - Замок инстансит части и подземелья: `part_1/`, `cellars/`, `part_2/`, `catacombs/`, `part_3/`.
  - Мир грузится один раз: у хоста при «Создать игру», у клиента при подключении. Дальше загрузок нет.
  - Смерть и возрождение — перенос игрока на опушку, не смена сцены.
- **Почему всё загружено сразу:** игроки могут быть в разных частях, а хост считает всех врагов. Производительность держим так:
  - occlusion culling (`OccluderInstance3D`);
  - `visibility_range` (LOD): силуэт замка и флаги видны с опушки, детали интерьеров — нет;
  - затухание света по дистанции;
  - ИИ спит, если рядом нет игроков.
- **Улица и интерьеры без швов:**
  - один `WorldEnvironment` на весь мир: ночное небо, слабый холодный лунный `DirectionalLight3D`;
  - в интерьерах ambient неба гасят `ReflectionProbe` (`interior = true`, свой тёмный ambient);
  - локальный туман подземелий — `FogVolume`.
- **Каждая часть замка — узел `CastlePart`** (`part_id`). Точки спавна врагов и лута знают свою часть. Хост не заселяет освобождённые части (`GameState.liberated_parts`).
- **Тестовые уровни** (`test_room`, `arena`, `hub_test`) нужны только для разработки. Хост грузит их тем же `LevelSpawner`, а в финальной игре через него грузится только `world.tscn`.

### Дерево `main.tscn` (корень игры)
```
Main (Node) [main.gd]                      @export player_scene, start_level
├─ WorldView (SubViewportContainer) [pixel_view.gd]  stretch, texture_filter=Nearest, material=post_fx_material.tres
│  └─ GameViewport (SubViewport) %GameViewport       audio_listener_enable_3d=true, msaa off
│     └─ World (Node3D) %World
│        ├─ Level (Node3D) %LevelRoot
│        ├─ Players (Node3D) %Players
│        ├─ Enemies (Node3D) %Enemies              (этап 2)
│        ├─ Items (Node3D) %Items                  (этап 3)
│        ├─ LevelSpawner (MultiplayerSpawner)      spawn_path=../Level
│        └─ PlayerSpawner (MultiplayerSpawner)     spawn_path=../Players
├─ Hud (инстанс ui/hud/hud.tscn)                  CanvasLayer 1
├─ PauseMenu (инстанс ui/pause_menu/pause_menu.tscn)  CanvasLayer 5
├─ MainMenu (инстанс ui/main_menu/main_menu.tscn)     CanvasLayer 10
└─ DevCli (Node) [dev_cli.gd]                      аргументы командной строки для тестов
```
3D рисуется в `SubViewport` в разрешении экрана (`pixel_scale 1`), UI — поверх. Пути нод одинаковы у всех пиров, поэтому спавнеры и синхронизаторы работают внутри `SubViewport`.

### Сеть
- **Клиент — authority своего `Player`**: движение, поворот камеры, состояние блока (с этапа 2). Это даёт отзывчивость без предсказаний, для игры с другом достаточно.
- **Всё остальное — хост**: спавн уровня, игроков, врагов, лута; HP, выносливость, урон, ИИ, ловушки, деньги, карта.
- **Паттерн:** клиент шлёт RPC-запрос (`request_*`) → хост проверяет и меняет состояние → `MultiplayerSynchronizer` или `MultiplayerSpawner` раздаёт всем. В этапе 1 отрабатываем его на двери.
- **Удар:** клиент сразу играет анимацию и сам ловит попадания в окне удара, шлёт `report_hit(target)`, хост проверяет дистанцию и состояние и наносит урон. Атаки врагов считает хост по синхронизированному состоянию блока цели.
- Автозагрузка `GameState` — сцена (`game_state.tscn`) со своим `MultiplayerSynchronizer`: путь `/root/GameState` одинаков у всех.

### Компоненты, данные, слои
- **Компонент = сцена с корнем-скриптом.** Такие сцены MCP добавляет через `instance`. Компонентам с формой (`Hitbox`, `Hurtbox`, `Interactable`) форму добавляем дочерней `CollisionShape3D` прямо в префабе-владельце. Добавлять детей к инстансу можно без editable children.
- **Классы данных:** `PlayerStats`, `WeaponData`, `CombatRules`, `EnemyData`, `ItemData`, `LootTable`, `UpgradeData`, `TrapData`. Скрипт класса лежит рядом с `.tres` в `resources/<тема>/`.
- **Слои физики:** 1 world, 2 players, 3 enemies, 4 hitboxes, 5 hurtboxes, 6 interactables, 7 items, 8 triggers.
- **Слои рендера:** 1 world, 2 own_body (своё тело: только тень), 3 viewmodel.

### Место под открытые вопросы
- **Хоррор-моб.** Объёмы `ZoneArea` (поверхность или подземелье) в замке. Сигналы `Events.player_zone_changed`. ИИ врагов — стейт-машина на `EnemyData`, без хардкода под зомби. `Voice` отдаёт громкость говорящего (хук «слышит голос»). Узел `HorrorDirector` потом ставится в `castle.tscn`.
- **Финал.** Условие победы известно: флаг на донжоне → `Events.castle_liberated`. Что ждёт у донжона (босс, особая волна, сцена) — решаем потом. Место под это — `FlagCaptureData` донжона и комната `FinalRoom`.
- **Сохранение.** Всё постоянное хранится только в `GameState` (деньги, `liberated_parts`, снаряжение) и `MapState`. У обоих `to_dict()` / `from_dict()`. Запись в `user://saves/` на хосте добавляется одной функцией.

## Обзор этапов

Порядок из `Status.md` с правками:
- модульный кит появляется уже в этапе 1 (тестовая комната собрана из него);
- свет фонаря без масла — в этапе 1, без него стиль не оценить;
- дверь с `Interactable` в этапе 1 — проверка паттерна хост-авторитета;
- **скелеты перед первой частью замка**: тогда первый настоящий плейтест сразу со всеми мобами;
- голосовой чат независим, его можно поднять раньше, если Discord неудобен.

| # | Этап | Оценка | Что можно пощупать | Как проверяем |
|---|---|---|---|---|
| 1 | Каркас, сеть, стиль | ~9–12 ч | Меню «Создать / Подключиться». Двое бегают по тёмному срезу «улица под луной → зал с факелами и туманом», видят друг друга, открывают дверь. Windows-сборка для друга | 2 окна на 127.0.0.1 (MCP + shell), скриншоты обоих, логи; затем игра с другом по Tailscale |
| 2 | Боёвка | ~12–16 ч | Меч, блок, выносливость, клинч, оглушения; манекен; зомби с ИИ и клинчем; HUD-полоски | Арена: манекен + 3 зомби, вдвоём; сценарный ввод через DevCli; числа сверяем с таблицей в логах |
| 3 | Лут и торговец | ~10–13 ч | Опушка с торговцем, вход в замок, лут на точках спавна, рюкзак, крупный лут в руках, продажа, общий кошелёк | Вынести 3 мелких и 1 крупный предмет, продать; деньги одинаковы у обоих |
| 4 | Выживание и улучшения | ~7–9 ч | Фонарь с маслом и флягами, смерть → труп со всем добром, возрождение через 10 с на опушке, обыск трупа, покупка улучшений | Умереть, вернуться, забрать вещи; купить меч ур.2 и проверить урон; масло кончается → темнота |
| 5 | Скелеты | ~8–11 ч | Воин (клинч 1.3, сам блокирует), лучник (дистанция, отбив стрел), маг (телеграф 1.5 с) | Арена; тест отбива в окне 0.2 с; урон по блоку ×1.5 от магии |
| 6 | Часть 1 замка, флаг, карта | ~18–26 ч | Бесшовный `world.tscn`: опушка + Часть 1 (двор, главный зал, кордегардия, башня с флагштоком). Ловушки, секрет, точки спавна, перезаселение вылазки, пергаментная карта на M. **Захват флага с волнами** → часть освобождена | Полная вылазка с другом по Tailscale: дойти от опушки до башни без загрузок, поднять флаг, увидеть его с опушки; после следующей вылазки в части 1 пусто. FPS ≥ 60 у обоих |
| 7 | Погреба и Часть 2 | ~14–18 ч | Переход через подземелье, провалы в погреба, слой карты «подземелья», Часть 2 со своей башней и флагом | Пройти из части 1 в часть 2 только через погреба; провал роняет в нужное место; захват флага части 2 |
| 8 | Голосовой чат | ~6–10 ч | 3D-голос из головы, тембр от HP, push-to-talk | Два экземпляра с микрофоном; HP 10% → голос выше |
| 9 | Хоррор-моб | ? | — | После отдельного обсуждения |
| 10 | Катакомбы, Часть 3, финал, сохранение | ~18–26 ч | Катакомбы, донжон, флаг на донжоне = победа, финал (решим), сохранение у хоста | Полное прохождение: все 3 флага подняты |

**Итого без хоррор-моба: ~100–140 ч работы Claude.** Это грубые оценки чистой работы, без ожидания твоих ответов и скачиваний. После этапа 1 откалибрую их по факту.

### Как отчитываюсь о ходе работы
- **После каждого шага** (подшаги 1.0, 1.1, … и их аналоги в других этапах) — короткий отчёт из трёх строк:
  - ✅ что сделано и как проверено;
  - ⏱ сколько осталось: по этапу (оценка в часах и какие шаги) и по игре (сумма оставшихся этапов);
  - ➡️ что делаю дальше и нужно ли от тебя что-то (скачивание, ответ, перезапуск сессии).
- **В начале каждой сессии:** тот же блок из `docs/Status.md`.
- **Если шаг идёт заметно дольше оценки** (в 1.5 раза и больше) — говорю сразу, почему, и даю новую оценку.
- **`docs/Status.md`** хранит таблицу этапов с оценкой, фактом и остатком, обновляю после каждого шага.
- Правило «сообщай оценку, остаток и следующий шаг» записываю в `CLAUDE.md`, раздел «Как работаем с пользователем».

## Этап 1 подробно: каркас, сеть, стиль (~9–12 ч)

Порядок работы такой: 1.0 → 1.1–1.3 → 1.4 → 1.5 → 1.6 → 1.7 → 1.8 → 1.9 → 1.10 → 1.12, а 1.11 (Windows-сборка) — после того, как локальная проверка прошла.

### 1.0 Подготовка (до любой сборки) — ~45 мин + твой перезапуск сессии
1. `git init` и `.gitignore` (+ `build/`, `.redot/`). Страховка от взаимной перезаписи MCP и редактора. Коммитим только по просьбе.
2. **Redot 26.3.** Скачиваю `Redot_v26.3-stable_linux_x64.zip` с GitHub-релиза в `/home/wildbober/Redot/26.3/`, только после отдельного «ок» с размером. 26.2 не удаляю. Правлю путь в `.mcp.json`, `CLAUDE.md`, `docs/Tools.md`. **Затем перезапуск сессии Claude**: MCP-сервер подхватывается только при старте.
3. **Спайк MCP 26.3** (~15 мин, временная папка `res://_spike/`, потом удаляется). Проверяю: скрипт через `set_prop`; shape из `.tres`; `Resource` + `script` → свой класс; `add_input` с кнопкой мыши; `add_autoload`; `_spawnable_scenes` массивом; `replication_config` из `.tres`; `click` по кнопке. Итог записываю в `docs/Tools.md`.
4. Шаблоны экспорта 26.3 (`Redot_v26.3-stable_export_templates.tpz`, ~1.3 ГБ) скачиваю ближе к концу этапа, тоже после отдельного «ок».

### 1.1 Настройки проекта (`project_config set_setting`) — ~10 мин
| Ключ | Значение |
|---|---|
| `application/run/main_scene` | `res://main/main.tscn` |
| `display/window/size/viewport_width` / `_height` | 1920 / 1080 (база канваса; было 1280 / 720) |
| `display/window/stretch/mode` / `aspect` | `canvas_items` / `expand` |
| `rendering/anti_aliasing/quality/msaa_3d`, `screen_space_aa`, `use_taa` | 0, 0, false |
| `rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality` | 0 (жёсткие) |
| `rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality` | 0 |
| `rendering/textures/canvas_textures/default_texture_filter` | 0 (Nearest) |
| `layer_names/3d_physics/layer_1..8` | world, players, enemies, hitboxes, hurtboxes, interactables, items, triggers |
| `layer_names/3d_render/layer_1..3` | world, own_body, viewmodel |

Физика остаётся GodotPhysics: Jolt в 4.5 экспериментальный, нам он не нужен.

### 1.2 Input Map (`add_input`) — ~5 мин
Этап 1: `move_forward` W, `move_back` S, `move_left` A, `move_right` D, `jump` Space, `sprint` Shift,
`attack` ЛКМ, `block` ПКМ (пока пустые), `interact` E, `pause` Esc.
Позже: `drop_item` Q (этап 3), `inventory` Tab (3), `map` M (6), `push_to_talk` V (8).
**Предложение (в GameDesign):** бег Shift (с этапа 2 тратит выносливость), прыжок Space.

### 1.3 Автозагрузки (`add_autoload`) — ~45 мин
- **`Net`** — `res://systems/net/net.gd`:
  - сигналы `players_changed`, `hosted`, `joined`, `join_failed(reason)`, `session_ended(reason)`; только на хосте — `player_registered(peer_id)`, `player_left(peer_id)` (по ним `main.gd` спавнит и удаляет игроков);
  - `const DEFAULT_PORT := 7777`, `MAX_PLAYERS := 4`, `var players: Dictionary[int, String]` (peer_id → имя);
  - `host(name, port)`, `join(name, address, port)`, `leave()`;
  - RPC `_register(name)` (клиент → хост) и `_sync_players(data)` (хост → все);
  - свой таймаут подключения 8 с → «Хост не отвечает»;
  - `get_tailscale_ip()`: ищет адрес 100.x среди `IP.get_local_addresses()` — показываем хосту, чтобы продиктовал другу.
- **`Events`** — `res://systems/events/events.gd`: только сигналы (`player_spawned`, `player_despawned`, дальше пополняется).
- `GameState` (этап 3), `MapState` (этап 6), `Voice` (этап 8) добавляются в своих этапах.

### 1.4 Визуальный стиль — ~1 ч
**Курс поменян 2026-12-13 по решению пользователя:** чистый low poly в темноте вместо пиксельного Buckshot-фильтра.
- **`shaders/post_fx/post_fx.gdshader`** (canvas_item, висит на `WorldView`) + `post_fx_material.tres`. Все параметры — uniform'ы:

  | Параметр | Сейчас |
  |---|---|
  | `vignette_strength` / `vignette_radius` | 0.5 / 0.75 |
  | `contrast` / `contrast_pivot` / `saturation` | 1.05 / 0.2 / 0.85 |
  | `grain_strength` | 0.03 |
  | `posterize` (постеризация + Bayer 4×4) | выкл. |
- **`main/pixel_view.gd`** на `WorldView`: сам задаёт размер `SubViewport` в пикселях экрана (а не канваса) и масштаб контейнера. `@export pixel_scale := 1` — родное разрешение с MSAA 4×; 2 и больше — пиксельный вид с целым масштабом на любом мониторе.
- **`resources/env/world_env.tres`** (Environment, один на весь мир):
  - ночное небо (`Sky` + `ProceduralSkyMaterial`, очень тёмное, холодное);
  - ambient от неба, энергия 0.12;
  - в интерьерах ambient гасит `ReflectionProbe` (`interior`, ambient `#0a0a10`);
  - тонмаппинг AgX;
  - лёгкий glow (0.4);
  - SSAO;
  - объёмный туман: плотность 0.025, альбедо `#1a1a22`, длина 40 м.
- **Материалы:**
  - стены и полы — трипланарный `StandardMaterial3D` с тёмными каменными текстурами Poly Haven 1k, обычная фильтрация с mipmap, roughness 1 (переехало в 1.5: нужны скачивания);
  - пропсы KayKit — их общий атлас, затемнённый и обесцвеченный через PIL (`resources/materials/`).
- **Свет:**
  - внутри только тёплые точечные (факелы, фонарь) с жёсткими тенями, `light_size 0`;
  - снаружи плюс слабая холодная луна (`DirectionalLight3D`, тени жёсткие);
  - через проёмы луна в интерьеры почти не попадает.

### 1.5 Префабы кита для тестовой комнаты (`levels/pieces/<name>/<name>.tscn`) — ✅ сделано 2026-12-13
Масштаб KayKit 0.75 при импорте: шаг сетки 3 м, стена 3×3×0.75, проём 1.5×2.06 м, рыцарь 1.9 м.
Шаблон каждого куска:
```
<Name> (StaticBody3D, layer world, mask 0)
├─ Model (инстанс .gltf из assets/models/kaykit_dungeon/ или MeshInstance3D с вытащенным мешем .res)
└─ CollisionShape3D (shape = <name>_shape.tres)
```
Куски: `floor` (floor_tile_large), `wall`, `wall_doorway` (3 формы: бока и перемычка), `pillar`, `stairs` (наклонная плита 45°, верх у z=0), `barrel` (barrel_small, цилиндр), `crate` (box_small).
- **`torch_wall`** (Node3D): `Model` (вытащенный меш, без тени) + `Light` (OmniLight3D [torch_flicker.gd], range 6, тёплый, тени) + `Flame` (светящаяся призма).
- **`door`** — створка из самого KayKit (`wall_doorway_door`), меши рамы и створки вытащены в `.res`:
  ```
  Door (Node3D) [door.gd]                 @export open_angle=95, open_time=0.6, is_open
  ├─ Frame (StaticBody3D) → Model + 3 CollisionShape3D
  ├─ Hinge (AnimatableBody3D) %Hinge      на петле x=-0.615; Model + CollisionShape3D
  ├─ Interactable (инстанс компонента) %Interactable  prompt «Открыть»/«Закрыть»
  │  └─ CollisionShape3D (door_interact_shape.tres)
  └─ Sync (MultiplayerSynchronizer)       door_sync.tres: is_open, on change
  ```
  `door.gd`: на `Interactable.interacted(peer_id)` хост переключает `is_open`; у всех setter твинит `Hinge`.

### 1.6 Компоненты — ✅ сделано 2026-12-13
- **`components/interactable/interactable.tscn`** — Area3D [interactable.gd], layer interactables:
  - `@export var prompt: String`;
  - `signal interacted(peer_id: int)`;
  - `request_interact()` — RPC к хосту: хост ищет игрока в группе `players` по имени = peer_id, проверяет дистанцию ≤ `max_distance` (3 м) и эмитит `interacted`.

### 1.7 Игрок (`actors/player/`) — ✅ сделано 2026-12-13
```
Player (CharacterBody3D) [player.gd]   layer players, mask world; @export stats: PlayerStats
├─ CollisionShape3D                    player_capsule.tres (r 0.35, h 1.8), y 0.9
├─ Body (инстанс player_body/player_body.tscn)   рыцарь от 3-го лица
├─ Head (Node3D) %Head                 y 1.6, наклон камеры
│  └─ Camera (Camera3D) %Camera        fov 75, near 0.05, current только у владельца
│     ├─ ViewModel (инстанс view_model/view_model.tscn)  виден только владельцу
│     └─ InteractRay (RayCast3D) %InteractRay  2.5 м, mask interactables, collide_with_areas
├─ Lantern (инстанс lantern/lantern.tscn)        на поясе, OmniLight3D: range 7, тени; масло в этапе 4
├─ NameLabel (Label3D) %NameLabel      над головой, billboard, скрыт у владельца
└─ Sync (MultiplayerSynchronizer)      player_sync.tres
```
- **`player_sync.tres`:** `player_name` — только при спавне; `sync_position`, `sync_yaw` — always + при спавне; `sync_pitch`, `move_speed`, `grounded` — always. Владелец пишет их каждый физический кадр, чужие плавно догоняют в `_process`.
- **Фонарь** — свой low poly (Blender), свет с `shadow_caster_mask` без слоя `own_body`. **Вьюмодель** — PSX-руки с мечом KayKit в хвате, поза из Blender (`docs/Tools.md`).
- **`player.gd`:**
  - в `_enter_tree` ставит authority по `name.to_int()`;
  - у владельца: камера current, захват мыши, движение (walk/sprint/jump из `PlayerStats`);
  - у владельца: тело переносится на слой `own_body` и рисует только тень (камера этот слой не видит);
  - у чужих: плавная интерполяция к синхронизированной позиции, `ViewModel` скрыт;
  - физика не стартует, пока не загружен уровень (защита от падения клиента сквозь пол).
- **`player_body/player_body.tscn`** (Node3D [player_body.gd]):
  - `Model` (KayKit рыцарь) + `AnimationPlayer` из glb;
  - `WeaponAttach` (BoneAttachment3D, external skeleton → кисть) с двуручным мечом;
  - `set_locomotion(speed, on_floor)` → idle / walk / run / jump.
- **`view_model/view_model.tscn`** (Node3D [view_model.gd], слой viewmodel):
  - `Pivot` → `Model`: двуручный меч KayKit + руки PSX First Person Arms, в Blender поставлены в хват;
  - процедурные покачивание и боб в скрипте, параметры в `@export`;
  - анимации удара и блока и шейдер от клиппинга — в этапе 2.
- **`resources/player/player_stats.gd`** + `player_stats.tres`:
  - `walk_speed 4.0`, `sprint_speed 6.5`, `acceleration 12`, `jump_velocity 4.5`, `air_control 0.3`;
  - `mouse_sensitivity 0.0025` — временно, потом переедет в настройки;
  - этап 2 добавит `max_hp`, `max_stamina`, `stamina_regen`, …

### 1.8 UI (`ui/`) — ✅ сделано 2026-12-13
- **`ui/theme/game_theme.tres`** (тема проекта, `gui/theme/custom`): шрифты Alegreya Sans (текст) и Alegreya SC (заголовки, кнопки), рамка панели и кнопки от Codex (`StyleBoxTexture`), поля ввода `StyleBoxFlat`; вариации `TitleLabel`, `HeaderLabel`, `HintLabel`, `PromptLabel`.
- **`main_menu/main_menu.tscn`** (CanvasLayer → Control):
  - фон, заголовок «SuperDungeon»;
  - поля «Имя», «IP» (по умолчанию 127.0.0.1), «Порт»;
  - кнопки `%HostButton` «Создать игру», `%JoinButton` «Подключиться», «Выход»;
  - `%Status` (ошибки, «Твой Tailscale-IP: 100.x.y.z»);
  - имя и IP запоминаются в `user://settings.cfg`.
- **`hud/hud.tscn`:**
  - точка прицела;
  - подсказка `%Prompt` («[E] Открыть»);
  - отладочная строка: FPS, пинг (RTT ENet), число игроков; переключается F3.
- **`pause_menu/pause_menu.tscn`:**
  - Esc освобождает мышь;
  - кнопки «Продолжить», «Отключиться», «Выйти»;
  - игра не ставится на паузу (сеть); открывается только в игре (мышь захвачена);
  - «Отключиться» шлёт `disconnect_requested` — его ловит `main.gd` (1.10).
- Игрок не реагирует на движение и E, пока мышь свободна (меню или пауза).

### 1.9 Тестовый уровень (`levels/test_room/test_room.tscn`) — ✅ сделано 2026-12-13
Срез бесшовного мира из кита (сетка 3 м), ~180 инстансов, собран генератором через `tools/mcp_call.py --batch`.
```
TestRoom (Node3D) [level.gd]          группа "level", get_spawn_transform(i)
├─ WorldEnvironment, Moon             луна: light_cull_mask без слоя viewmodel
├─ Outside                            ground (двор 60×60, брусчатка Poly Haven) + 12 елей pine
├─ Hall                               зал 15×15×6 м: арка-вход, 2 яруса стен, колонны, балкон с перилами
│                                     и лестницей, дверь под балконом, InteriorProbe (тёмный ambient)
├─ Corridor                           коридор 3 тайла → тёмная комната 3×3 без света, DarkProbe
├─ Lights                             4 × torch_wall
├─ Props                              бочки, ящики
└─ PlayerSpawns %PlayerSpawns         4 × Marker3D во дворе, лицом ко входу
```
Новые префабы: `ceiling` (ceiling_tile), `railing` (barrier), `ground`, `pine` (ель из конусов).
Проверено сценарием: двор → зал прямым ходом, подъём на балкон, дверь по E, проход в тёмную комнату; фонарь (энергия 3, затухание 0.6, радиус 9) освещает её.

### 1.10 Скрипты `main/` — ✅ сделано 2026-12-13
- **`main.gd`:**
  - на `Net.hosted` спавнит уровень через `LevelSpawner` и игрока хоста;
  - на регистрации клиента спавнит его `Player` (имя = peer_id, позиция из `level.get_spawn_transform`);
  - на `peer_disconnected` удаляет игрока;
  - на `session_ended` возвращает в меню с причиной.
- **`dev_cli.gd`** — разбирает `OS.get_cmdline_user_args()`:
  - `--host`, `--join=IP`, `--name=…`, `--port=…` — автостарт без меню;
  - `--shot=СЕК --shot-path=ФАЙЛ` — скриншот вьюпорта в PNG;
  - `--quit=СЕК` — выход;
  - `--press=interact@3,move_forward@4-6` — сценарный ввод событиями `InputEventAction` (их видят и опрос, и `_unhandled_input`), пригодится и для тестов боёвки;
  - `--warp=x,y,z,yaw@сек` — поставить своего игрока в точку (для автотестов).
- Игроков создаёт `spawn_function` у `PlayerSpawner` из данных хоста `{id, name, position, yaw}` — у всех пиров одинаково. Spawn-свойства синхронизатора игрока не годятся: его authority — клиент, и хост их не отправляет (найдено в 1.12).
- Проверено двумя окнами на 127.0.0.1: гость видит уровень и хоста, хост видит гостя с именем, дверь, открытая гостем, открыта у обоих.

### 1.11 Windows-сборка для друга — ✅ сделано 2026-12-13 (`build/SuperDungeon_win64.zip`, подробности в `docs/Tools.md`)
- `export_presets.cfg` с пресетом «Windows Desktop» (текстом: MCP его не умеет).
- Экспорт: `redot --headless --path . --export-release "Windows Desktop" build/windows/SuperDungeon.exe`.
- Zip другу. В `docs/Tools.md` — инструкция: Tailscale, IP хоста, открыть UDP 7777, если на хосте включён файрвол.

### 1.12 Проверка этапа 1 — автоматическая часть ✅ 2026-12-13
1. `code_intel validate` для всех `.gd`.
2. **Соло:** `project_config run` → 4 с → `game_control click` по `%HostButton` → `capture`. Ждём: тёмная комната, факелы, туман, жёсткие тени. `inspect_live`: в `Players` есть `1`.
3. **Кооп автоматом** (раздел ниже): хост из MCP + клиент из shell с `--join --press --shot`. На скриншоте хоста видно гостя, у клиента — хоста; дверь, открытая клиентом, открыта у хоста.
4. **Сбои:** убить клиента → его игрок исчез у хоста (`inspect_live`); остановить хост → клиент в меню с сообщением (лог клиента); подключение на неверный IP → «Хост не отвечает» через 8 с.
5. **Ручная проверка пользователем:** `tools/coop_local.sh`, два окна рядом.
6. **С другом по Tailscale** на Windows-сборке.

**Итоги автоматической проверки (2026-12-13):** все 16 скриптов валидны; соло через MCP (меню → «Создать игру» → уровень и игрок); кооп хост в MCP + клиент из шелла, оба видят друг друга; дверь от гостя открыта у обоих; 4 игрока (хост + 3 headless) на своих точках с именами у всех, FPS 60; упавший гость пропадает у хоста за ~11 с; выход хоста → клиент в меню «Хост отключился»; неверный IP → «Хост не отвечает» за 8 с. Найдено и исправлено: гости спавнились в (0,0,0) и без имени у третьих игроков → `spawn_function`; ENet по умолчанию ловил обрыв до 30 с → таймауты 3–8 с.

## Тест коопа на одной машине

- **`tools/coop_local.sh`** (в `tools/` с `.gdignore`) запускает два окна рядом:
  ```bash
  R=/home/wildbober/Redot/26.3/redot.linuxbsd.editor.x86_64; P=/home/wildbober/ForDanikProd
  "$R" --path "$P" --position 0,40 --resolution 960x540 -- --host --name=Хост &
  sleep 1
  "$R" --path "$P" --position 960,40 --resolution 960x540 -- --join=127.0.0.1 --name=Гость &
  wait
  ```
  `--position` и `--resolution` — встроенные флаги движка, они проверены в `--help`.
- **Из редактора:** Отладка → «Настроить запуск экземпляров…» → 2 экземпляра с аргументами `--host --name=Хост` и `--join=127.0.0.1 --name=Гость` → F5 запускает оба.
- **Как проверяю я (Claude):**
  1. Хост — через MCP `run` (аргументы не передать, поэтому `game_control click` по «Создать игру»); `capture` и `inspect_live` смотрят на хост.
  2. Клиент — через Bash в фоне:
     ```bash
     redot --path . -- --join=127.0.0.1 --name=Гость --press=… --shot=8 --shot-path=<scratch>/client.png --quit=12 > <scratch>/client.log
     ```
     PNG открываю через Read, лог читаю из файла.
  3. Нагрузка на 4 игрока: хост + 3 клиента с `--headless` (сеть и логика без окон).
- **Задержка как у Tailscale** (по желанию, команды запускает пользователь, нужен sudo):
  ```bash
  sudo tc qdisc add dev lo root netem delay 40ms 10ms
  ```
  Снять: `sudo tc qdisc del dev lo root`.
- Порт один на машину: хост слушает 7777, клиенты подключаются к нему, конфликтов нет.

## Этапы 2–10 крупнее

### Этап 2 — Боёвка
- **Компоненты:**
  - `health/health_component.tscn`: хост меняет HP, сигналы `damaged`, `died`;
  - `stamina/stamina_component.tscn`: регенерация 20/с через 1 с, во время блока не восстанавливается;
  - `hitbox/hitbox.tscn`, `hurtbox/hurtbox.tscn`.
- **Данные:**
  - `resources/weapons/weapon_data.gd` + `two_handed_sword.tres`: урон 35, удар 0.7 с, 15 выносливости, окно попадания, дальность;
  - `resources/combat/combat_rules.tres` — все числа из таблицы GameDesign: блок ×0.8, магия ×1.5, отбив 0.2 с, клинч 25/с, +7%, +2, −15%/с, отброс 3 м, оглушение 2.5 с, пробой 1.2 с;
  - в `PlayerStats` добавятся HP, выносливость, расход на бег.
- **Игрок:**
  - узел `Combat` [player_combat.gd] со стейт-машиной: idle / attack / block / clinch / stunned;
  - сеть по схеме выше; клинч ведёт хост, клики клиента идут RPC `clinch_click`.
- **Вьюмодель:** анимации idle / swing / block / block_hit / clinch / guard_broken. Делаю их в Blender на риге PSX-рук с мечом и экспортирую в glb. Длительность удара — из `WeaponData`. Шейдер вьюмодели против клиппинга в стены.
- **Манекен** `actors/dummy/` — показывает урон. Вариант «атакующий манекен» бьёт раз в N с, на нём проверяем блок и клинч.
- **Зомби** `actors/enemies/zombie/zombie.tscn`:
  - CharacterBody3D + модель + `NavigationAgent3D` + Health + Hitbox + Hurtbox;
  - `Sync`: authority хост;
  - `enemy_ai.gd`: стейт-машина idle / chase / attack / clinch / stunned / dead;
  - `resources/enemies/zombie.tres` (`EnemyData`: HP 80, урон 15, 2 м/с, клинч 1.0, дистанции, замах).
- **Спавн и навигация:** `EnemySpawner` в `World`. Навмеш хост печёт при загрузке уровня (`NavigationRegion3D.bake_navigation_mesh`).
- **Временная смерть игрока:** возрождение на спавне через 3 с (настоящая смерть — этап 4).
- **HUD:** полоски HP и выносливости, полоска клинча по центру, красная виньетка при уроне.
- **Звук:** свист меча, удар по плоти, звон блока, отбив, стоны зомби.
- **Уровень:** `levels/arena/arena.tscn`.

### Этап 3 — Лут, рюкзак, торговец, опушка
- **`GameState`** (`systems/game_state/game_state.tscn`): общий кошелёк, номер вылазки, синхронизатор, `to_dict` / `from_dict`.
- **`ItemData`:** id, имя, иконка, `kind` (мелкий / крупный / расходник), цена, `world_scene`.
  - мелкие: монеты, кольцо, кубок, ожерелье, самоцвет;
  - крупные: сундучок, статуэтка, канделябр.
- **Мир:**
  - префабы `items/world/<item>/` (RigidBody3D + модель + форма + `Interactable` + `ItemPickup`);
  - точки `levels/pieces/loot_spawn/` с `LootTable`.
- **Инвентарь:**
  - `components/inventory/inventory_component.tscn`: слоты рюкзака (по умолчанию 6), хост хранит и синхронизирует;
  - крупный лут в руках: скорость ×0.6, нет удара и блока, Q бросает (хост спавнит предмет с импульсом).
- **Опушка** `levels/forest/forest.tscn`: тёмный лес, тропа к воротам, костёр, телега торговца.
- **Торговец** `actors/merchant/` + `ui/merchant/merchant_window.tscn`: «Продать», «Продать всё». Продажа = RPC хосту.
- **`levels/hub_test/hub_test.tscn`:** опушка + вход в замок + 3–4 комнаты из кита.
- **Предложение по вылазке (мир бесшовный, поэтому перезаселение невидимое):** хост заново расставляет лут и мобов во всех неосвобождённых частях, когда все живые игроки вышли на опушку и кто-то снова проходит ворота замка.

### Этап 4 — Выживание и улучшения
- **Фонарь:** `LanternData` (ёмкость, расход в секунду), фляги масла, свет мерцает и гаснет при < 15%. Масло считает хост.
- **Снаряжение = предметы с уровнем.**
  - `Loadout`: меч (`WeaponData`), броня (HP), амулет выносливости, фонарь, рюкзак.
  - Улучшение = покупка следующего уровня (`UpgradeData`: слот, уровень, цена, результат).
  - Поэтому улучшенное снаряжение и лежит в трупе.
  - **Предложение:** выносливость улучшаем «амулетом», чтобы он тоже был снаряжением.
- **Смерть:**
  - хост спавнит `actors/player/corpse/corpse.tscn` (модель + `LootBag` со всем добром + `Interactable` «Обыскать»);
  - экран «Возрождение через 10…»;
  - возрождение на опушке со стартовым набором (`resources/player/starter_loadout.tres`).
- **Окно обыска** `ui/loot_window/` (пригодится и для сундуков).

### Этап 5 — Скелеты
- **Воин:** `EnemyData` (60 HP, 20 урона, 3.5 м/с, клинч 1.3), иногда блокирует.
- **Лучник:** держит 10–15 м; префаб стрелы `actors/enemies/projectiles/arrow.tscn`. Отбив в окне 0.2 с бесплатен, обычный блок стоит выносливость.
- **Маг:** телеграф 1.5 с (свечение, частицы, звук), снаряд; блок ×1.5, отбить нельзя.

### Этап 6 — Часть 1 замка, флаг, карта
- **Кит замка:** внешние стены, башни, двор, зубцы, лестницы, флагшток с воротом.
- **Уровень:** бесшовный `world.tscn` (опушка из этапа 3 переезжает сюда), `castle.tscn`, `part_1/` как `CastlePart`. Точки спавна врагов и лута, перезаселение вылазки.
- **Захват флага** — префаб `levels/pieces/flagpole/flagpole.tscn`:
  - `Interactable` с удержанием (в компонент добавляется `hold_time`);
  - прогресс подъёма у хоста, синхронизируется; флаг ползёт вверх;
  - точки появления волны вокруг башни.
- **`FlagCaptureData` (.tres), стартовые числа:**
  - 60 с подъёма; прогресс не падает, но стоит, пока никто не держит;
  - волна каждые 15 с, 4–6 мобов из таблицы части;
  - пока держишь E, драться нельзя.
- **После захвата:**
  - `GameState.liberated_parts += part_id` → хост больше не заселяет часть;
  - флаг поднят у всех и виден с опушки (`visibility_range` не режет флаги);
  - `Events.part_liberated`.
- **Ловушки** (`traps/`, данные в `TrapData`, все на хосте): плита + стрелы, шипы, решётка, маятник, проваливающийся пол.
- **Секрет:** фальш-стена + рычаг.
- **Производительность:** occlusion culling, затухание света, сон ИИ.
- **`MapState` и карта:**
  - заранее отрендеренная ортокамерой подложка каждого слоя;
  - маска открытия по клеткам: где был любой игрок, плюс объёмы `MapRevealArea` у башен;
  - шейдер пергамента; окно карты на M.

### Этап 7 — Погреба и Часть 2
- `ZoneArea` (поверхность / подземелье), слой карты «подземелья».
- Провалы — настоящие дыры в геометрии над погребами.
- Часть 2 «Казармы и часовня». Попасть в неё можно только через погреба.

### Этап 8 — Голосовой чат
- **`Voice`:** `AudioStreamMicrophone` + `AudioEffectCapture`, настройка `audio/driver/enable_input`.
- **Кодек:** Opus через аддон, если найдётся совместимый с 26.3. Иначе PCM 16 кГц моно (~256 кбит/с на говорящего — для Tailscale нормально).
- **Канал:** `unreliable_ordered`.
- **Воспроизведение:** `AudioStreamGenerator` в `AudioStreamPlayer3D` на голове. Pitch shift на шине игрока: 1.0 → 1.6 при падении HP со 100% до 10%.
- **Управление:** push-to-talk V или активация голосом.
- **Хук для хоррора:** сигнал `speaking(peer_id, loudness)`.

### Этап 9 — Хоррор-моб
После обсуждения. Хуки уже есть: `ZoneArea`, `Events`, `Voice.speaking`, ИИ на `EnemyData`.

### Этап 10 — Катакомбы, Часть 3, финал, сохранение
Сохранение = `GameState` и `MapState` → `user://saves/` на хосте. Полировка звука и Windows-сборка.

## Ассеты для этапов 1–3

Проверено по страницам паков и GitHub-спискам файлов (2026-12-13). Ничего не скачано.
Перед каждым скачиванием спрашиваю отдельно. Каждый источник записывается в `assets/CREDITS.md`.

Главная ставка — экосистема KayKit:
- Adventurers, Skeletons и Character Animations сидят на одном риге Rig_Medium;
- одна библиотека анимаций (100+, в том числе двуручник, блок, скелетные версии) работает на игроках, скелетах и, при перекраске, на зомби.

### Этап 1
| Что | Откуда | Лицензия | Заметки |
|---|---|---|---|
| Стены, полы, проёмы, лестницы, колонны, факелы, бочки | KayKit Dungeon Pack (бывш. Remastered), kaylousberg.itch.io/kaykit-dungeon-pack | CC0, glTF/GLB | Сетка, по отзывам, 4 м (не подтверждено) — меряю после импорта. Створки двери в списке нет → Blender (доски) или дверь из Quaternius Medieval Village MegaKit |
| Тело игрока для других + двуручный меч | KayKit Adventurers (Knight, `sword_2handed`), kaylousberg.itch.io/kaykit-adventurers | CC0, glTF | Меч есть в v1.0 на GitHub, в v2.0 проверю |
| Анимации тела | KayKit Character Animations (Rig_Medium) | CC0, glTF | Этап 1: idle/walk/run/jump; этап 2: двуручник, блок, удар, смерть |
| Руки от первого лица | PSX First Person Arms (Drillimpact), drillimpact.itch.io/psx-first-person-arms-free | CC0, GLB, с ригом | Анимаций двуручника нет. Позу хвата и анимации удара/блока делаю сам в Blender. PSX-стиль хорошо ложится на Buckshot |
| Фонарь на поясе | KayKit Lantern, poly.pizza/m/CtHBJ1ufeW (или KayKit RPG Tools Bits) | CC0 | — |
| Каменные текстуры и грязь | Poly Haven (stone wall, cobblestone floor, grunge) | CC0 | Ужимаем до 128 px, nearest |
| Шрифт | Pixelify Sans (основной, пиксельный), Alegreya SC (заголовки) | OFL, кириллица есть | Выберем по скриншоту меню |
| Постобработка | свой шейдер `post_fx` | — | готов в 1.4, скачивать не нужно |
| Звук | Kenney RPG Audio (шаги, скрип), OpenGameArt «Loopable Dungeon Ambience», «Door Open, Door Close Set» | CC0 | — |

### Этап 2
| Что | Откуда | Лицензия | Заметки |
|---|---|---|---|
| Зомби | 1) Kenney Graveyard Kit 5.0 (анимированные персонажи, состав проверю); 2) запасной: KayKit-персонаж, перекрашенный в Blender в гниль, на Rig_Medium | CC0 | Запасной даёт все анимации KayKit бесплатно |
| Манекен | Quaternius Practice Dummy, poly.pizza/m/1pYOHhwjXP | CC0 | — |
| Звук боя | OpenGameArt «20 Sword Sound Effects», «Swishes Sound Pack», Kenney Impact Sounds; стоны зомби — freesound (фильтр CC0) | CC0 | — |

### Этап 3
| Что | Откуда | Лицензия |
|---|---|---|
| Лес опушки | KayKit Forest или Quaternius Stylized Nature MegaKit (затемняем, елей мало → перекраска) | CC0 |
| Ворота и стены замка | Kenney Castle Kit 2.0 (стены, башни, ворота) | CC0 |
| Торговец | KayKit Adventurers `Rogue_Hooded` + прилавок/телега из Quaternius Fantasy Props MegaKit, костёр Quaternius Bonfire (Poly Pizza) | CC0 |
| Лут | монеты, сундучок, свечи — KayKit Dungeon; кубок — Quaternius Chalice (Poly Pizza); фляга — зелья Fantasy Props. Кольцо, ожерелье, самоцвет, статуэтка, канделябр в CC0 не нашлись → поиск Poly Pizza при скачивании, иначе делаю в Blender (простая low poly) | CC0 |
| Звук | монеты и подбор — Kenney RPG Audio | CC0 |

На потом (этапы 5–6): KayKit Skeletons (воин, маг, rogue → лучник). Лука нет, есть арбалет → лук делаю в Blender или берём арбалет. Ещё Kenney Graveyard Kit (декор склепов).
Паки Quaternius с лицензией QAL (Bestiary, Fantasy Races) тоже можно: игра приватная.

### Как доводим ассеты до стиля (чистый low poly в темноте)
- **Разрешение:** родное, MSAA 4×. Пиксельный вид — только если пользователь передумает (`pixel_scale`).
- **Постобработка:** мягкая — виньетка, лёгкое обесцвечивание, чуть зерна.
- **Палитра.** Атлас KayKit затемняем и обесцвечиваем через PIL: яркость ×0.6, насыщенность ×0.7, лёгкий холодный оттенок. Один атлас на весь пак — правка одна.
- **Грязь** (по желанию): detail-слой гранжа Poly Haven (multiply) в материалах кита.
- **Свет:** мало источников, тёплые факелы и фонарь против холодной луны, жёсткие тени, объёмный туман, чёрный фон.
- **Текстуры** с обычной фильтрацией и mipmap. Персонажам — та же перекраска атласа.

## Что генерируем через Codex

Сначала утверждаем образец стиля: `docs/style_refs/codex_goblet_sample.png` или новый. Дальше все иконки генерируются с ним через `-i`.
Одна картинка — около 42 тыс. токенов Codex, всего ~28 картинок.

| Этап | Что | Кол-во |
|---|---|---|
| 1 | фон главного меню (замок ночью, low poly); рамка панели (9-slice, тёмное железо и камень); кнопка (обычная / наведена / нажата) | 3–5 |
| 2 | рамки полосок HP и выносливости, рамка полоски клинча | 2–3 |
| 3 | иконки: монеты, кольцо, кубок, ожерелье, самоцвет, сундучок, статуэтка, канделябр, фляга масла; иконка денег; рамка слота; фон окна торговца | ~12 |
| 4 | иконки улучшений: меч, броня, амулет, фонарь, рюкзак; экран смерти | ~6 |
| 6 | текстура пергамента, метки карты: игрок, башня, торговец | ~4 |

Логотип «SuperDungeon» делаем шрифтом: текст в картинках у генератора ненадёжен.

## Что обновить в документах после утверждения
- **`docs/GameDesign.md`:**
  - решения: цель — флаги на башнях, освобождение частей, захват с удержанием и волнами, бесшовный мир без загрузок, 3 части и 2 подземелья с названиями, общий кошелёк, друг на Windows;
  - в открытых вопросах «Финал» сужается до «что ждёт у донжона»;
  - с пометкой «предложено, поправь»: управление (бег, прыжок, Q), снаряжение с уровнем и амулет выносливости, правило старта вылазки, числа захвата флага.
- **`docs/Status.md`:** утверждённый план этапов, текущий этап.
- **`docs/Tools.md`:** Redot 26.3 (путь, таблица возможностей MCP), раздел «Тест коопа», экспорт под Windows.
- **`CLAUDE.md`:**
  - версия и путь Redot;
  - уточнения правил: что правим текстом, компоненты с формой, группы через `add_to_group`;
  - новые папки `main/` и `tools/`.

## Риски
- **Поиск Poly Pizza сейчас не отвечает.** Основные паки (KayKit, Quaternius, Kenney) качаются напрямую с сайтов, Poly Pizza — запасной вариант.
- **Звук 3D в `SubViewport`** требует `audio_listener_enable_3d`. Ввод мыши идёт через `SubViewportContainer` — проверяем в спайке.
- **Обновление 26.2 → 26.3:** база одна (4.5.2), проект почти пустой, риск минимальный.
