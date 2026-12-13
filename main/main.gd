extends Node
## Корень игры. По сигналам Net хост спавнит уровень и игроков; MultiplayerSpawner
## раздаёт их клиентам. При выходе из сессии мир очищается и открывается меню.
## Игроков создаёт spawn_function из данных хоста (id, имя, место): свойства
## синхронизатора игрока при спавне не приходят, ведь его authority — клиент.

@export var player_scene: PackedScene
@export var start_level: PackedScene
## Хост расставляет врагов по EnemySpawnPoint уровня (DevCli --no-enemies выключает).
@export var spawn_enemies: bool = true

@onready var _level_root: Node3D = %Level
@onready var _players: Node3D = %Players
@onready var _enemies: Node3D = %Enemies
@onready var _player_spawner: MultiplayerSpawner = %PlayerSpawner
@onready var _main_menu: CanvasLayer = %MainMenu
@onready var _pause_menu: CanvasLayer = %PauseMenu
@onready var _hud: CanvasLayer = %Hud


func _ready() -> void:
	GameSettings.load_and_apply()
	_player_spawner.spawn_function = _create_player
	Net.hosted.connect(_on_hosted)
	Net.joined.connect(_on_joined)
	Net.player_registered.connect(_spawn_player)
	Net.player_left.connect(_despawn_player)
	Net.session_ended.connect(_return_to_menu)
	_pause_menu.disconnect_requested.connect(_return_to_menu.bind(""))
	_hud.visible = false


func _on_hosted() -> void:
	_clear_world()
	var level := start_level.instantiate() as Level
	_level_root.add_child(level, true)
	_spawn_player(1)
	_hud.visible = true
	if spawn_enemies:
		# Враги ходят по навмешу: ждём, пока хост его испечёт.
		if level.get_node_or_null("%Nav") and not level.navigation_baked:
			level.navigation_ready.connect(_spawn_enemies, CONNECT_ONE_SHOT)
		else:
			_spawn_enemies()


func _spawn_enemies() -> void:
	for point: EnemySpawnPoint in get_tree().get_nodes_in_group("enemy_spawn_points"):
		point.spawn_into(_enemies)


func _on_joined() -> void:
	_clear_world()
	_hud.visible = true


func _spawn_player(peer_id: int) -> void:
	if not multiplayer.is_server() or _players.has_node(str(peer_id)):
		return
	var spawn := _spawn_transform(_players.get_child_count())
	_player_spawner.spawn({"id": peer_id, "name": Net.players.get(peer_id, "Игрок"),
		"position": spawn.origin, "yaw": spawn.basis.get_euler().y})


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
		player.queue_free()


func _spawn_transform(index: int) -> Transform3D:
	var level := get_tree().get_first_node_in_group("level") as Level
	return level.get_spawn_transform(index) if level else Transform3D.IDENTITY


func _return_to_menu(reason: String) -> void:
	_clear_world()
	_hud.visible = false
	_pause_menu.visible = false
	_main_menu.show_menu(reason)


func _clear_world() -> void:
	for container: Node in [_enemies, _players, _level_root]:
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
