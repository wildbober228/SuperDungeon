# Инструменты и пайплайны

Всё проверено 2026-12-13 на машине пользователя (Linux).

## Redot

- **Бинарник:** `/home/wildbober/Redot/26.3/redot.linuxbsd.editor.x86_64`, версия `26.3.stable.official.85e520394` (релиз `redot-26.3-stable` от 2026-10-15, база Godot 4.5.2). Скачан 2026-12-13 с GitHub, SHA-512 сверен с `SHA512-SUMS.txt` релиза.
- Старый 26.2 (`/home/wildbober/BattleBrothers/redot.linuxbsd.editor.x86_64`) не используем: в нём MCP не умеет скрипты и ресурсы, см. ниже.
- **Проект:** `/home/wildbober/ForDanikProd` (имя SuperDungeon, Forward+). Папка `docs/` закрыта от импорта файлом `.gdignore`.
- **Тесты без окна:** `redot --headless --path . --run-tests=res://tests/<файл>.gd`. В тестовом скрипте должна быть функция `func run():`.

### Redot MCP

Встроен в редактор. Описан в `.mcp.json` проекта как сервер `redot`:

```
/home/wildbober/Redot/26.3/redot.linuxbsd.editor.x86_64 --headless --mcp-server --path /home/wildbober/ForDanikProd
```

- Сервер подхватывается только при старте сессии Claude Code, при первом запуске нужно разрешить его. Если инструментов `mcp__redot__*` нет, перезапусти сессию.
- 2026-12-13 сервер проверен: отвечает как `redot-mcp 1.0.0` и отдаёт 5 инструментов.
- Документация: https://raw.githubusercontent.com/Redot-Engine/redot-engine/master/doc/mcp-integration.md

| Инструмент | Действия (`action`) | Для чего |
|---|---|---|
| `scene_action` | `create`, `add`, `remove`, `instance`, `set_prop`, `connect`, `get_node`, `reparent` | Правка `.tscn`. Параметры: `scene_path`, `node_path` (`.` — корень), `node_type`, `node_name`, `instance_path`, `property`, `value` (объект, например `{x:0, y:1, z:0}`), `signal`, `target_node`, `method`. Сам сервер требует править `.tscn` только через него, не текстом. |
| `resource_action` | `create`, `modify`, `inspect`, `duplicate`, `inspect_asset` | Правка `.tres` и метаданных импорта ассетов |
| `code_intel` | `get_symbols`, `search`, `validate`, `get_docs` | Проверка GDScript и поиск по документации движка |
| `project_config` | `get_info`, `set_setting`, `add_input`, `add_autoload`, `run`, `stop`, `output`, `list_files`, `read_file_res`, `create_file_res`, `open_editor` | Настройки проекта, Input Map, автозагрузки, запуск игры и её логи. Существующие `.gd` сервер советует править обычными инструментами |
| `game_control` | `capture`, `click`, `type`, `trigger_action`, `inspect_live`, `wait` | Скриншоты и ввод в запущенной игре, живое дерево сцены |

После `run` нужно подождать 3–5 с, прежде чем делать скриншоты или ввод. Фоновый запуск (без звука, окно за экраном) есть только в `master`, в 26.2 и 26.3 окно обычное.

### Что MCP 26.3 умеет на самом деле

Проверено спайком 2026-12-13 (`res://_spike/`, потом удалён). В 26.2 почти ничего из этого не работало: скрипты и ресурсы не ставились, `add_input` и `add_autoload` были пустышками.

| Возможность | Как работает в 26.3 |
|---|---|
| Скрипт на ноду | `set_prop script`, значение — строка `res://…gd` ✅ |
| Ресурс на свойство (shape, replication_config, …) | `set_prop`, значение — строка `res://…tres` ✅. Инлайн-сабресурсов нет: сначала `.tres` через `resource_action create` + `modify` |
| Свой класс ресурса | `resource_action create type=Resource` → `modify script` → `modify` полей ✅ (числа, строки, кириллица) |
| `unique_name_in_owner` (`%Имя`) | `set_prop` `true` ✅ |
| `collision_layer` / `mask` | `set_prop` числом (битовая маска) ✅ |
| `position` у Node3D | `{x,y,z}` ✅, в файл пишется как `transform` |
| `NodePath` (`spawn_path`) | строкой `../Body` ✅ |
| `_spawnable_scenes` | JSON-массив строк → `PackedStringArray` ✅ |
| `SceneReplicationConfig` | MCP его не собирает (нужны NodePath и int в `properties/N/*`), `.tres` пишем текстом, ставим через `set_prop replication_config` ✅ |
| Инстанс компонента + дочерняя форма | `instance`, затем `add` `CollisionShape3D` в инстанс ✅, editable children не нужен |
| Сигналы | `connect` ✅ |
| `add_autoload` | `setting=Имя`, `path=res://…gd` ✅ |
| `add_input`, клавиатура | `value={keycode:"E"\|"Shift"\|"Escape"\|32, deadzone}` ✅. Пишет логический `keycode`, `device 0`. Мы потом текстом переводим все клавиши на `physical_keycode`, чтобы WASD не зависели от раскладки |
| `add_input`, мышь | ❌ создаёт действие без событий. Кнопку мыши дописываем текстом в `project.godot` (см. ниже) |
| `set_setting` | числа ✅, но сохраняются как float (`1280.0`), поправляем на int текстом. Голая строка в `value` у Claude не проходит проверку JSON → строковые настройки тоже текстом |
| Группы нод | ❌ → `add_to_group()` в `_ready()` скрипта префаба |
| Transform/Basis/Quaternion в `set_prop` | ❌, только `position`, `rotation`, `scale` векторами |
| `run` | один экземпляр, главная сцена, без аргументов, видимое окно |
| `game_control click` по `node_path` | ✅ для Control: жмёт в центр ноды, сигналы срабатывают |
| `game_control click` по `x, y` | ✅ настоящее `InputEventMouseButton` в координатах окна, доходит до `_unhandled_input` и Input Map |
| `game_control trigger_action` | ✅ прогоняет первое событие действия через ввод (мышь — в точке 0,0) |
| `inspect_live` | показывает тип, позицию и размер Control, но не свойства вроде `button_pressed` |

### Подводные камни (спайк 2026-12-13)

- **Основной MCP держит `project.godot` в памяти с начала сессии.** Любой его `set_setting / add_input / add_autoload` пересохраняет файл целиком и затирает всё, что изменилось после старта сессии: текстовые правки и правки помощника. Поэтому **настройки проекта меняем только через `tools/mcp_call.py`** (проверено: его свежий сервер читает файл с диска, мышь и `physical_keycode` остаются целы). Основной сервер — только `run`, `stop`, `output`, `get_info`.
- **MCP-сервер при старте грузит `application/run/main_scene`.** Если такой сцены нет, сервер падает сразу, и в новой сессии инструментов `mcp__redot__*` не будет. Главная сцена должна существовать всегда.
- **Новый `class_name` игра не видит**, пока не обновлён `.godot/global_script_class_cache.cfg`, а MCP его не обновляет. `code_intel validate` при этом отвечает «Valid». После создания или переименования скрипта с `class_name` запускаем:
  ```bash
  /home/wildbober/Redot/26.3/redot.linuxbsd.editor.x86_64 --headless --path . --import
  ```
  Занимает несколько секунд, `project.godot` не трогает, заодно создаёт файлы `.gd.uid` (их коммитим). Утечки RID в конце лога — норма.
- **`instance`** пишет у инстанса `type=` и копию `script =` компонента. Это безвредно, но если перенести скрипт компонента, ссылку в инстансах придётся поправить.
- **`position` у Control** ставит только левый верхний угол, размер получается нулевым. Для UI задаём `size` или раскладываем контейнерами и якорями.
- **Строковые значения `value`** (пути, NodePath, кириллица) у Claude часто не проходят проверку JSON на стороне клиента («could not be parsed as JSON»). Это не движок. Обход — помощник `tools/mcp_call.py` (ниже).
- **Скрытые свойства молча пропускаются.** `modify` / `set_prop` не ставит свойство, которое сейчас скрыто: например, `emission_*` у материала с `shading_mode = unshaded`. Сначала включаем то, что их открывает, потом проверяем файл.
- **`SubViewportContainer` со `stretch = true` считает размер в единицах канваса**, а не в пикселях экрана: при растяжении `canvas_items` 3D рендерится в базовом разрешении (1920×1080) на любом мониторе и потом растягивается. Поэтому `main/pixel_view.gd` сам ставит размер `SubViewport` в пикселях экрана и масштабирует контейнер (`stretch = false`).
- **`create`** иногда пишет у Control `anchors_preset = 15`, если поставить `anchor_right/bottom = 1`, это нормально.
- **Элементы темы с ресурсами** (`Button/styles/normal`, `Button/fonts/font`) MCP не ставит: пишет `null` или подменяет основным шрифтом. Цвета, размеры и константы ставятся. Поэтому `ui/theme/game_theme.tres` пишем текстом (стилбоксы `.tres` при этом создаёт MCP), проверяем `resource_action inspect` и запуском.
- **Правки детей инстанса не сохраняются.** `set_prop` на `Model/wall/...` внутри инстанса `.gltf` отвечает «Set property», но в файл ничего не пишет. Если префабу нужно управлять мешем модели (тень, материал, отдельная подвижная часть), меш вытаскиваем в `.res` рядом с префабом: `redot --headless --path . -s /home/wildbober/ForDanikProd/tools/extract_mesh.gd -- res://модель.gltf res://папка/меш.res`. Так сделаны рама и створка двери и меш факела.
- **`AnimatableBody3D` с `sync_to_physics` следит только за своим локальным трансформом.** Если крутить его родителя, тело отстаёт на шаг. Поэтому у двери сам `Hinge` — `AnimatableBody3D`, и твин крутит его.
- **В скриптах `-s`** ноды, добавленные в `_initialize()`, получают `_ready` только на первом кадре: перед проверками нужен `await process_frame`.
- **Мышь внутри `SubViewport`:** берём `InputEventMouseMotion.screen_relative`, а не `relative` (тот пересчитывается трансформами вьюпортов). Синтетические события мыши в тестах (`Input.parse_input_event`) смешиваются с настоящей мышью: результат точный, только если мышь не трогают.
- **Вьюмодель на слое рендера 3 (`viewmodel`)**: у луны каждого уровня `light_cull_mask = 1048571` (без слоя 3), иначе меч светится в комнатах без окон (тени он не принимает). Меч подсвечивает свой `FillLight` (только слой 3).
- **Своё тело от света фонаря** не должно отбрасывать тень: тело владельца на слое рендера 2 (`own_body`), у света фонаря `shadow_caster_mask` без этого слоя (1048573). Тени вьюмодели не нужны: скрипт копирует её материалы с `disable_receive_shadows`.
- Если в редакторе открыта сцена, которую правит MCP, редактор предложит перезагрузить её, а сохранение из редактора затрёт правки MCP. То же с настройками проекта: открытый редактор и MCP перезаписывают `project.godot` друг другу.
- **Не проверено спайком:** ввод мыши через `SubViewportContainer` (проверим на шаге 1.4–1.7), `environment` и `material` из `.tres` (тот же механизм, что у shape).

Исходники: `https://github.com/Redot-Engine/redot-engine/blob/redot-26.3-stable/modules/mcp/mcp_tools.cpp`, документация — `doc/mcp-integration.md` в том же теге.

### Ловушки MCP, найденные на этапе 2 (2026-12-13)

- **Кеш сцен в одном процессе.** Сервер при старте грузит `main.tscn` со всеми зависимостями (игрок, вьюмодель, HUD, стартовый уровень, их префабы). Каждая правка такой сцены в том же процессе начинается с этой копии из кеша, поэтому в пакете выживает только последняя правка, а узлы после `instance` «не найдены». Решение — `mcp_call.py --each` (каждый вызов в своём сервере, ~0.2–1 с на вызов). Новые сцены и ресурсы спокойно собираются `--batch` (арена — 369 вызовов за 1.3 с).
- **После нового `class_name` — сначала `--import`**, потом `set_prop script`: иначе скрипт не компилируется, его `@export` не ставятся, а сцена сохраняется без них (так терялись `stats` у игрока и свойства `Combat`). После любого пакета проверяем файл `grep`-ом.
- **Ссылку на узел в `@export var x: Node3D`** MCP не ставит («Failed to load resource»). Делаем разумное значение по умолчанию в скрипте (так `Hurtbox.receiver` = родитель).
- **Нулевой вектор `{"x":0,"y":0,"z":0}`** в пакете вместе с другими правками трансформа может не сохраниться; пишем `0.0` и ставим `position`/`rotation`/`scale` отдельными вызовами.
- **Свойство скрипта на корне инстанса** (`attack_interval` у манекена в уровне) однажды не сохранилось. Если не сохраняется — отдельный префаб с нужным значением на своём корне (так сделана `quintain.tscn`).

- **`scene_action connect` дописывает в скрипт цели заглушку** `func _on_…(): pass # Added by MCP`, даже если метод уже есть, и скрипт перестаёт компилироваться. После `connect` ищем `Added by MCP` и удаляем дубли.

### Помощник `tools/mcp_call.py`

Поднимает отдельный headless MCP-сервер, шлёт вызовы с честным JSON и выходит. Нужен для строковых значений, настроек проекта и больших пачек (146 вызовов прошли за 0.4 с).

```bash
python3 tools/mcp_call.py scene_action '{"action":"set_prop","scene_path":"res://main/main.tscn","node_path":"WorldView","property":"script","value":"res://main/pixel_view.gd"}'
python3 tools/mcp_call.py --batch calls.json   # [["scene_action", {...}], ["resource_action", {...}], ...]
python3 tools/mcp_call.py --each calls.json    # то же, каждый вызов в своём сервере (для сцен из main.tscn)
```

- Основной сервер перечитывает сцены и ресурсы с диска на каждый вызов, поэтому правки помощника он не затирает (проверено). Затирает только `project.godot`, см. выше.
- Пакет удобно генерировать маленьким Python-скриптом в scratchpad (так собрана `levels/style_test/style_test.tscn`).

### Скриншот в окне любого размера

`tools/shot.gd` грузит `main.tscn`, ждёт кадры и сохраняет PNG. Нужен, пока нет `DevCli --shot`, и для проверки на 1080p / 1440p (MCP `run` открывает окно только базового размера):

```bash
redot --path . --resolution 1920x1080 --position 0,0 -s /home/wildbober/ForDanikProd/tools/shot.gd -- --scale=1 --out=/путь.png
```

Оконный менеджер ужимает окно 2560×1440 до 2560×1368 (панели), для проверки этого хватает.

### Проверка автозагрузок без сцены

Скрипт `extends SceneTree`, запущенный через `-s`, видит автозагрузки (`root.get_node("Net")`) и настройки проекта. Так проверялся `Net` 2026-12-13: хост и клиент в двух `--headless` экземплярах плюс подключение в пустоту на таймаут. Скрипт кладём в scratchpad, в проект не добавляем:

```bash
redot --headless --path . -s /абсолютный/путь/net_test.gd -- --role=host
```

### Автотест коопа на одной машине

`main/dev_cli.gd` разбирает аргументы после `--`: `--host`, `--join=IP`, `--name=`, `--port=`, `--level=res://…tscn`, `--no-enemies`, `--warp=x,y,z,yaw@сек`, `--press=действие@сек[-сек],…` (в том числе `attack`, `block`), `--shot=сек[,сек…] --shot-path=файл.png`, `--trace=сек-сек` (позиция, скорость, состояние боя, HP, выносливость, клинч каждые 0.1 с), `--dump=сек,…` (игроки и враги с HP), `--quit=сек`. Пример (проверено 2026-12-13):

```bash
redot --path . --resolution 960x540 --position 0,40 -- --host --name=Хост --warp=2,0.05,-10,22@6 --shot=10 --shot-path=/tmp/.../host.png --quit=13 &
sleep 2
redot --path . --resolution 960x540 --position 980,40 -- --join=127.0.0.1 --name=Гость --warp=0,0.05,-13.4,0@4 --press=interact@6 --shot=9 --shot-path=/tmp/.../client.png --quit=11
```

Два окна для ручной игры: `tools/coop_local.sh`.

Ещё опции: `--dump=сек[,…]` печатает всех игроков с позициями и именами (`*` — свой), `--shot` принимает несколько моментов (`файл_1.png`, `файл_2.png`). Нагрузку проверяем хостом с окном и клиентами `--headless`.

- **`kill` и `timeout`:** если запустить игру через `timeout … &`, то `$!` — это PID обёртки `timeout`, и `kill -9` убивает её, а игра продолжает жить. Для теста «клиент упал» игру запускаем без обёртки (выход по `--quit`).
- **Таймауты ENet:** по умолчанию обрыв без прощального пакета замечается до 30 с. `Net` ставит прямым пирам `set_timeout(0, 3000, 8000)` — на деле ~11 с.

### Несколько экземпляров игры

- Флаги движка: `--position X,Y`, `--resolution WxH`, `--headless`, `--quit-after N`. Свои аргументы игры идут после `--` и читаются через `OS.get_cmdline_user_args()`.
- В редакторе: Отладка → «Настроить запуск экземпляров…» — несколько экземпляров с разными аргументами по F5.
- Схема тестов коопа описана в `docs/Plan.md`, раздел «Тест коопа на одной машине».

## Blender

- **Установка:** Steam, `/home/wildbober/.local/share/Steam/steamapps/common/Blender`, версия 5.3.1.
- **Аддон MCP:** `~/.config/blender/5.3/scripts/addons/blender_mcp.py`, версия 1.7, протокол 9 (актуальный). Обновление: `~/.local/bin/mcp-for-blender install-addon --addons-dir ~/.config/blender/5.3/scripts/addons`.
- **Сервер для Claude:** глобальный, `blender`, команда `~/.local/bin/mcp-for-blender`.
- **Работает только при открытом Blender:** панель N в 3D-окне → вкладка аддона → Start MCP Server. Проверка: `get_addon_status`.

### Банки ассетов внутри аддона

Включаются галочками в той же панели. После изменения нужно перезапустить подключение (Stop/Start MCP Server).

| Банк | Состояние на 2026-12-13 | Что там |
|---|---|---|
| Poly Haven | включён | текстуры, HDRI, немного моделей (реализм) |
| Poly Pizza | включён, ключ введён | бесплатный low poly, CC0 и CC-BY |
| Sketchfab | выключен, нужен ключ | что угодно, лицензии разные |
| Hyper3D Rodin, Hunyuan3D | выключены | генерация моделей ИИ |

### Как собрана вьюмодель (руки с мечом)

Сцены `ViewModel` и `Lantern` создавались в Blender отдельно (`bpy.ops.scene.new`), пользовательскую сцену не трогали. Исходник: `assets/originals/viewmodel_source.blend`.
1. Импорт `arms_rig.glb` и `sword_2handed.gltf`. Камера рига — кость `camera` (z 1.743), вперёд −Y, правая рука −X.
2. На предплечья — IK-ограничения (цели `handIK.*`, полюса `elbowIK.*`). Центры кулаков (между `palm.02` и `f_middle.02`) итерациями ставятся на одну ось меча.
3. Меч уменьшен до 1.4 м, низ гарды на 4 см над правым кулаком, родитель — кость `hand.R`.
4. Поза запекается в действие (`pb.matrix` → ключи), IK снимаются.
5. Экспорт: `use_selection=True`, **`use_active_scene=True`** (иначе захватываются выделенные объекты других сцен), `export_animation_mode='ACTIVE_ACTIONS'`.
6. В Godot: `Pivot` вьюмодели сдвинут вправо-вверх и наклонён (0.22, 0.08, −0.05; поворот −15°, −8°; масштаб 0.85), модель под ним — (0, −1.743, 0) и поворот 180°.

### Blender без окна (этап 2)

Blender можно запускать в фоне, MCP и открытый Blender для этого не нужны:

```bash
/home/wildbober/.local/share/Steam/steamapps/common/Blender/blender -b assets/originals/viewmodel_source.blend -S ViewModel --python tools/blender/viewmodel_build.py -- export /tmp/папка
```

- `-S Имя` делает сцену активной (иначе `bpy.context.scene` — первая сцена файла).
- **Вьюмодель** (`tools/blender/viewmodel_build.py`): свой двуручник (bmesh, 1.4 м, рукоять на две ладони), руки PSX перекрашены в латы (кисти — тёмная кожа, остальное — сталь, по весам вершин). Меч висит на пустышке `SwordCtrl`, кисти тянутся к `GripR/GripL` (IK предплечий + копия поворота кисти). Позы задаются в осях камеры (`POSES`: середина хвата, направление клинка, направление ширины), анимации — ключи `SwordCtrl` (`ANIMS`), позы рук запекаются покадрово (`pb.matrix` → `matrix_basis`), меч висит на отдельной кости `weapon` (повторяет `SwordCtrl`), поэтому кисти могут скользить по рукояти (`swap` в `ANIMS`: в блоке левая у гарды, правая ниже). Пальцы левой кисти — зеркало правой. Кулаки садятся на рукоять по кольцу пальцев (`fit_grip`: центр — среднее середин фаланг и ладони, ось — от мизинца к указательному), поворот вокруг рукояти — ближайший к прежнему хвату. Режим `closeup` — крупный план левой кисти в блоке. Режим `blockroll` перебирает поворот меча вокруг клинка и печатает углы сгиба запястий. Режимы: `poses` (рендер поз), `anims` (лист кадров), `export` (glb + `assets/originals/viewmodel_v2.blend`). Экспорт `export_animation_mode="ACTIONS"`, 7 анимаций: idle, swing_a, swing_b, block, block_hit, clinch, guard_broken.
- **Манекен** (`tools/blender/dummy_build.py`, `--factory-startup`): три объекта с началом в точке поворота (Stand, Body, Arm), в Godot меши вытащены в `.res` (`tools/extract_mesh.gd` теперь принимает имя меша третьим аргументом).
- **Python из Blender с numpy:** `/home/wildbober/.local/share/Steam/steamapps/common/Blender/5.3/python/bin/python3.13 -I`. На нём синтезируются звуки-заглушки (`tools/synth_sfx.py` → `assets/sounds/synth/`).
- Превью-листы удобно склеивать PIL (системный `python3`).

### Mixamo для вьюмодели — пробовали, не подошло (2026-12-13)

- `tools/blender/mixamo_extract.py` достаёт из FBX Mixamo траекторию хвата в осях стабилизированной камеры (голова без поворотов): середина кулаков, ось рукояти (от мизинца к указательному обеих рук — кулаки в двуручных анимациях сходятся вплотную), направление кромки, скорость острия. Треки: `assets/originals/mixamo/tracks/`.
- В `viewmodel_build.py` есть `MOCAP` (отрезки кадров, ужатие и сдвиг траектории, разворот клинка «назад» вверх), выключен флагом `USE_MOCAP`. Итог: полнотелый мокап от первого лица на коротких руках PSX уводит предплечья в лицо, а удар — под нижний край кадра. Годится для анимаций тела от третьего лица, не для вьюмодели.
- Оси Mixamo после импорта FBX совпадают с осями вьюмодели (вперёд −Y, вправо −X, вверх +Z), масштаб армутуры 0.01.

### Пайплайн модели

1. Найти или сделать модель в Blender: поиск по банкам или простая low poly геометрия через MCP.
2. Довести до стиля: общая тёмная палитра, плоские материалы, низкое разрешение текстур.
3. Экспортировать `.glb` в `res://assets/models/<источник>/`.
4. Сделать префаб-обёртку (модель + коллизия) в нужной папке, например `res://levels/pieces/`.
5. Записать источник в `res://assets/CREDITS.md`.

По опыту людей в 2026 году ИИ в Blender хорошо справляется с простой low poly геометрией, болванками и модульными кусками уровней. Сложных персонажей лучше брать готовыми паками с анимациями.

## Codex: иконки и UI

- **Установлен:** `codex-cli 0.160.0`, функция `image_generation` включена. Пользователь хочет генерировать через него иконки и элементы интерфейса.
- **Рабочая команда** (проверена, одна картинка заняла около минуты и около 42 тыс. токенов из лимита Codex пользователя):

```bash
codex exec --skip-git-repo-check --ephemeral -s workspace-write -C <папка> -o <папка>/last.txt "<промпт>. Save the final PNG as <имя>.png in the current working directory."
```

- Запускать в отдельной временной папке, а не в корне проекта: с `workspace-write` Codex может писать во всю папку из `-C`. Готовые файлы потом переносим в `res://ui/...`.
- **Результат:** PNG 1254×1254, около 1 МБ, по умолчанию на чёрном фоне. Исходники Codex лежат в `~/.codex/generated_images/`.
- **Под нужный размер** уменьшаем через `python3` + PIL (установлен, 10.2), например иконки до 128×128.
- **Прозрачный фон** нужно прямо попросить в промпте и проверить альфа-канал у результата.
- **Единый стиль.** Пример удачной иконки: `docs/style_refs/codex_goblet_sample.png` (пользователь её пока не утверждал). Её можно прикладывать к промпту флагом `-i`, чтобы иконки выглядели одинаково.
- Пачку картинок запускать в фоне, по одной команде на картинку.
- **Опыт 2026-12-13 (UI этапа 1):** три картинки (фон меню 1920×1080, рамка панели, кнопка) параллельно в фоне, ~1 мин, все с первой попытки. Промпты: ровная однотонная середина «for 9-slice», «fully transparent background (PNG with alpha)», для фона «keep the left third dark and empty». Кнопку обрезаем по порогу альфы (> 160), а не по `getbbox()`: у неё полупрозрачная тень, иначе 9-slice сжимает доску в полоску. Исходники — `assets/originals/codex/`.
- **Шаблон промпта иконки:** `Square game inventory icon: <предмет>. Low-poly dark fantasy style, dark muted palette, dramatic single light, flat black background, no text, no border.`

## Импорт моделей

- **KayKit импортируем с масштабом 0.75** (`nodes/root_scale=0.75` в `.import`, правка текстом, MCP импорт не настраивает). Тогда рыцарь 1.9 м, стена и шаг сетки 3 м, проём 1.5×2.06 м. Новые файлы KayKit после первого импорта правим так же и делаем `--import`.
- Атлас KayKit Dungeon затемнён PIL прямо в `assets/models/kaykit_dungeon/dungeon_texture.png`, оригинал — `assets/originals/` (закрыта `.gdignore`).
- Габариты модели: `redot --headless --path . -s /home/wildbober/ForDanikProd/tools/measure.gd -- res://a.gltf res://b.glb`.

### Анимации и текстуры KayKit

- **Библиотеки анимаций** (`Rig_Medium_*.glb`; так импортированы MovementBasic, General, CombatMelee, Special) импортируем как `AnimationLibrary`: в `.import` меняем `importer="animation_library"` и `type="AnimationLibrary"`, затем `--import`. В префабе тела `AnimationPlayer` с `root_node = ../Model`, библиотеки подключает скрипт в `_ready()` из `@export` полей (MCP не умеет словарь `libraries`). Пути треков `Rig_Medium/Skeleton3D:кость` совпадают у всех персонажей Rig_Medium. Зацикливание (`loop_mode`) ставит скрипт.
- **Оружие в руке** — `BoneAttachment3D` с `use_external_skeleton`, `external_skeleton = ../Model/Rig_Medium/Skeleton3D`, кость `handslot.r`. Оружие KayKit садится в слот без смещений.
- **Встроенные текстуры glb** Godot извлекает рядом с моделью (`Knight_knight_texture.png`) и помечает `generator_parameters` в `.import`. Такой файл Godot не переимпортирует после правки. Чтобы править (затемнять), удаляем блок `generator_parameters` из его `.import`: файл становится «своим», импортируется как обычная текстура и при переимпорте модели не перезаписывается.
- **`.blend` нельзя класть в `res://`**: Godot пытается импортировать его через Blender и сыпет ошибками в headless. Исходники `.blend` — в `assets/originals/` (закрыта `.gdignore`).

## Скачивание с itch.io

Встроенный браузер файлы не сохраняет, а подписанная ссылка живёт 60 с. Бесплатные паки качаем скриптом, он проходит ту же цепочку, что кнопка «No thanks, just take me to the downloads»:

```bash
python3 -I tools/itch_dl.py https://kaylousberg.itch.io/kaykit-dungeon-pack <пустая папка в scratchpad>
```

Архив распаковываем в отдельную пустую папку, проверяем пути (`unzip -Z1`), в `assets/` кладём только glTF и текстуры.

## Где брать ассеты

Можно брать любые, даже с запретом на коммерческое использование: игра приватная. Удобнее всего CC0. Берём то, что подходит под стиль, или доводим до стиля сами. Перед каждым скачиванием спрашиваем пользователя.

- **KayKit** (Kay Lousberg) — low poly паки с ригом и анимациями: подземелье, скелеты, герои. CC0.
- **Quaternius** — монстры, персонажи, средневековый реквизит, анимации. CC0.
- **Kenney** — замок, кладбище, элементы UI. CC0.
- **Poly Pizza, Poly Haven, Sketchfab** — через Blender MCP.
- **Звук:** freesound.org, OpenGameArt.

Точные названия и содержимое паков проверяем при скачивании.

## Сеть для игры по интернету

Игра подключается по обычному IP (ENet, порт 7777 UDP), поэтому подходит любая виртуальная локальная сеть.

- **Выбран Tailscale** (решение пользователя от 2026-12-13): официальные клиенты для Linux и Windows, бесплатный личный план. Radmin VPN отпал, потому что у него нет клиента для Linux, а пользователь на Linux.
- **Как подключиться:** оба ставят Tailscale. Хост приглашает друга в свою сеть (tailnet) или делится с ним своей машиной. Друг подключается в игре по Tailscale-IP хоста (100.x.y.z).
- Если на хосте включён файрвол, открыть UDP 7777.
- **Друг на Windows** (решено 2026-12-13). Сборка сделана 2026-12-13:
  - Шаблоны: `Redot_v26.3-stable_export_templates.tpz` (1212 МБ, SHA-512 сверен с `SHA512-SUMS.txt` релиза). Из архива поставлены только `version.txt` и `windows_*` в `~/.local/share/redot/export_templates/26.3.stable/`. Сам `.tpz` лежит в scratchpad сессии, при следующих обновлениях Redot качаем заново.
  - Пресет «Windows Desktop» — `export_presets.cfg` (текстом, MCP его не умеет): x86_64, данные встроены в exe (`embed_pck`), плюс `SuperDungeon.console.exe` для диагностики, без rcedit и подписи.
  - Экспорт (3 с): `redot --headless --path . --export-release "Windows Desktop" build/windows/SuperDungeon.exe`.
  - Дымовой тест на Linux без Wine: `redot --main-pack build/windows/SuperDungeon.exe -- --host --shot=5 --shot-path=… --quit=7` — запускает игру из данных внутри exe.
  - Архив другу: `build/SuperDungeon_win64.zip` (~48 МБ) — exe, console.exe и «КАК ИГРАТЬ.txt» (источник — `tools/windows_readme.txt`).
- **Хосту (Linux)** перед игрой: поставить Tailscale (`curl -fsSL https://tailscale.com/install.sh | sh`, затем `sudo tailscale up`), пригласить друга в свою сеть или поделиться машиной, назвать ему свой 100.x-адрес (виден внизу главного меню). Если на машине включён файрвол — открыть UDP 7777. Если мешает другой VPN (на машине есть интерфейс `amn0`), на время игры выключить его.
