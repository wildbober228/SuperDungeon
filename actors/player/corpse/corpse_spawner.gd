class_name CorpseSpawner
extends MultiplayerSpawner
## Спавнер останков игроков. Хост вызывает spawn_corpse, у всех пиров появляется
## Corpse из одинаковых данных (место, поворот, имя); содержимое приходит через LootBag.

@export var corpse_scene: PackedScene


func _ready() -> void:
	spawn_function = _create_corpse
	add_to_group("corpse_spawner")


static func of(tree: SceneTree) -> CorpseSpawner:
	return tree.get_first_node_in_group("corpse_spawner") as CorpseSpawner


## Хост: положить останки.
func spawn_corpse(at: Vector3, yaw: float, player_name: String) -> Corpse:
	if not multiplayer.is_server():
		return null
	return spawn({"position": at, "yaw": yaw, "name": player_name}) as Corpse


func _create_corpse(data: Dictionary) -> Node:
	var corpse := corpse_scene.instantiate() as Corpse
	corpse.position = data["position"]
	corpse.rotation.y = data["yaw"]
	corpse.player_name = data["name"]
	return corpse
