extends Node
## Корень игры. По сигналам Net хост спавнит уровень и игроков; MultiplayerSpawner
## раздаёт их клиентам. При выходе из сессии мир очищается и открывается меню.
## Игроков создаёт spawn_function из данных хоста (id, имя, место): свойства
## синхронизатора игрока при спавне не приходят, ведь его authority — клиент.
## Вылазка (хост): когда все живые вернулись на опушку (HubArea) и кто-то снова прошёл
## ворота (SortieGate), лут в замке расставляется заново. Враги — один раз за игру: убитые
## не возвращаются (restock_enemies). Освобождённые части (поднят флаг,
## GameState.liberated_parts) враги не заселяют, лута там почти нет.

## FRESH — замок только что заселён; IN_CASTLE — вылазка идёт; ARMED — все на опушке.
enum Sortie { FRESH, IN_CASTLE, ARMED }

@export var player_scene: PackedScene
@export var start_level: PackedScene
## Хост расставляет врагов по EnemySpawnPoint уровня (DevCli --no-enemies выключает).
@export var spawn_enemies: bool = true
## Только точки, чей враг содержит в пути одно из этих слов (DevCli --enemies). Пусто — все.
var enemy_filter: PackedStringArray = []
## Как часто хост проверяет, все ли на опушке, с.
@export var sortie_check_interval: float = 0.5
## Новая вылазка заново расставляет врагов. Выключено (решение 2026-12-14): убитые мобы
## не возвращаются, живые остаются, где были.
@export var restock_enemies: bool = false

var _sortie: Sortie = Sortie.FRESH
var _sortie_timer: float = 0.0
var _quitting := false
var _campaign := preload("res://systems/game_state/campaign.gd").new()
var _save_in := 20.0

@onready var _level_root: Node3D = %Level
@onready var _players: Node3D = %Players
@onready var _enemies: Node3D = %Enemies
@onready var _items: Node3D = %Items
@onready var _corpses: Node3D = %Corpses
@onready var _projectiles: Node3D = %Projectiles
@onready var _item_spawner: ItemSpawner = %ItemSpawner
@onready var _player_spawner: MultiplayerSpawner = %PlayerSpawner
@onready var _main_menu: CanvasLayer = %MainMenu
@onready var _pause_menu: CanvasLayer = %PauseMenu
@onready var _hud: CanvasLayer = %Hud


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		request_quit()


func request_quit() -> void:
	if _quitting:
		return
	_quitting = true
	_finish_quit.call_deferred()


func _finish_quit() -> void:
	# Убираем источники звука до остановки микшера, включая сетевые голоса.
	_close_campaign()
	_hud.visible = false
	for sound in _hud.find_children("*", "AudioStreamPlayer", true, false):
		sound.stop()
	# Снимаем пробы с очереди рендера до удаления их 3D-сценария.
	for probe in _level_root.find_children("*", "ReflectionProbe", true, false):
		probe.visible = false
	await get_tree().process_frame
	Net.leave()
	_clear_world()
	await get_tree().create_timer(0.25, true, false, true).timeout
	get_tree().quit()


func _ready() -> void:
	get_tree().auto_accept_quit = false
	_pause_menu.quit_requested.connect(request_quit)
	GameSettings.load_and_apply()
	_enemies.add_to_group("enemies_root")
	_player_spawner.spawn_function = _create_player
	Net.hosted.connect(_on_hosted)
	GameState.liberated_changed.connect(_save_after_flag)
	Net.joined.connect(_on_joined)
	Net.player_registered.connect(_spawn_player)
	Net.player_left.connect(_despawn_player)
	Net.session_ended.connect(_return_to_menu)
	Events.sortie_gate_entered.connect(_on_sortie_gate_entered)
	_pause_menu.disconnect_requested.connect(_return_to_menu.bind(""))
	_hud.visible = false


func _on_hosted() -> void:
	_clear_world()
	GameState.reset()
	MapState.reset()
	GameState.sortie = 1
	# Автотесты --host не должны перезаписывать реальную кампанию.
	var args := OS.get_cmdline_user_args()
	if start_level.resource_path == "res://levels/world/world.tscn" and (not args.has("--host") or args.has("--campaign")):
		_campaign.start(_main_menu.pending_campaign)
		_main_menu.pending_campaign = {}
		_save_in = 20.0
	_sortie = Sortie.FRESH
	var level := start_level.instantiate() as Level
	_level_root.add_child(level, true)
	_spawn_player(1)
	_hud.visible = true
	# Лут ждёт кадр: точки лута регистрируются в группе в своём _ready.
	_spawn_loot.call_deferred()
	if spawn_enemies:
		# Враги ходят по навмешу: ждём, пока хост его испечёт.
		if level.get_node_or_null("%Nav") and not level.navigation_baked:
			level.navigation_ready.connect(_spawn_enemies, CONNECT_ONE_SHOT)
		else:
			_spawn_enemies()


func _spawn_enemies() -> void:
	for point: EnemySpawnPoint in get_tree().get_nodes_in_group("enemy_spawn_points"):
		var part := CastlePart.part_of(point)
		if part and part.is_liberated():
			continue
		if enemy_filter.is_empty() or Array(enemy_filter).any(
				func(word: String) -> bool: return word in point.enemy_scene.resource_path):
			point.spawn_into(_enemies)


func _spawn_loot() -> void:
	for point: LootSpawnPoint in get_tree().get_nodes_in_group("loot_spawn_points"):
		var part := CastlePart.part_of(point)
		point.spawn_loot(_item_spawner, part.liberated_loot_factor if part and part.is_liberated() else 1.0)


func _save_after_flag() -> void:
	if _campaign.active:
		_save_in = 0.0


func _save_campaign() -> void:
	var err := _campaign.save(_players)
	if err != OK:
		push_error("Сохранение: " + error_string(err))
		_hud.show_notice("Не удалось сохранить кампанию")


func _close_campaign() -> void:
	if _campaign.active:
		_save_campaign()
		_campaign.active = false
		_campaign.party.clear()


func _physics_process(delta: float) -> void:
	if _campaign.active:
		_save_in -= delta
		if _save_in <= 0.0:
			_save_campaign()
			_save_in = 20.0
	if _sortie != Sortie.IN_CASTLE or not multiplayer.is_server():
		return
	_sortie_timer -= delta
	if _sortie_timer > 0.0:
		return
	_sortie_timer = sortie_check_interval
	var players := _players.get_children()
	for player: Player in players:
		if player.is_alive() and not HubArea.contains(get_tree(), player):
			return
	if not players.is_empty():
		_sortie = Sortie.ARMED


func _on_sortie_gate_entered(_peer_id: int) -> void:
	match _sortie:
		Sortie.FRESH:
			_sortie = Sortie.IN_CASTLE
		Sortie.ARMED:
			_restock_castle()
			_sortie = Sortie.IN_CASTLE


## Новая вылазка: убрать лут, оставшийся в замке (вынесенное на опушку остаётся), и расставить
## заново по точкам. Враги остаются как есть, если не включён restock_enemies.
func _restock_castle() -> void:
	for item: Node3D in _items.get_children():
		if not HubArea.contains(get_tree(), item):
			item.queue_free()
	if restock_enemies:
		GameState.defeated.clear()
		for enemy in _enemies.get_children():
			enemy.queue_free()
		if spawn_enemies:
			_spawn_enemies()
	_spawn_loot()
	GameState.sortie += 1
	print("Вылазка %d: лут расставлен заново, врагов в замке %d" % [GameState.sortie, _enemies.get_child_count()])


func _on_joined() -> void:
	_clear_world()
	_hud.visible = true


func _spawn_player(peer_id: int) -> void:
	if not multiplayer.is_server() or _players.has_node(str(peer_id)):
		return
	var spawn := _spawn_transform(_players.get_child_count())
	var spawned := _player_spawner.spawn({"id": peer_id, "name": Net.players.get(peer_id, "Игрок"),
		"position": spawn.origin, "yaw": spawn.basis.get_euler().y}) as Player
	if spawned:
		_campaign.restore(spawned)


## Вызывается у всех пиров с одинаковыми данными от хоста.
func _create_player(data: Dictionary) -> Node:
	var player := player_scene.instantiate() as Player
	player.name = str(data["id"])
	player.player_name = data["name"]
	player.position = data["position"]
	player.rotation.y = data["yaw"]
	player.sync_position = data["position"]
	player.sync_yaw = data["yaw"]
	return player


func _despawn_player(peer_id: int) -> void:
	var player := _players.get_node_or_null(str(peer_id))
	if player:
		_campaign.remember(player)
		player.queue_free()


func _spawn_transform(index: int) -> Transform3D:
	var level := get_tree().get_first_node_in_group("level") as Level
	return level.get_spawn_transform(index) if level else Transform3D.IDENTITY


func _return_to_menu(reason: String) -> void:
	_close_campaign()
	_clear_world()
	_hud.visible = false
	_pause_menu.visible = false
	_main_menu.show_menu(reason)


func _clear_world() -> void:
	for container: Node in [_projectiles, _corpses, _items, _enemies, _players, _level_root]:
		for child in container.get_children():
			if not _quitting:
				container.remove_child(child)
			child.queue_free()
