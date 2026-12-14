class_name ItemSpawner
extends MultiplayerSpawner
## Спавнер предметов в мире. Хост вызывает spawn_item, спавнер создаёт WorldItem
## у всех пиров из одинаковых данных (id предмета, место, поворот, скорость).

@export var item_scene: PackedScene


func _ready() -> void:
	spawn_function = _create_item
	add_to_group("item_spawner")


static func of(tree: SceneTree) -> ItemSpawner:
	return tree.get_first_node_in_group("item_spawner") as ItemSpawner


## Хост: положить предмет в мир.
func spawn_item(item: ItemData, xform: Transform3D, velocity: Vector3 = Vector3.ZERO) -> WorldItem:
	if not multiplayer.is_server() or item == null:
		return null
	return spawn({"id": item.id, "position": xform.origin,
		"rotation": xform.basis.get_rotation_quaternion(), "velocity": velocity}) as WorldItem


func _create_item(spawn_data: Dictionary) -> Node:
	var item := item_scene.instantiate() as WorldItem
	item.data = ItemData.find(spawn_data["id"])
	item.position = spawn_data["position"]
	item.quaternion = spawn_data["rotation"]
	item.sync_position = item.position
	item.sync_rotation = item.quaternion
	item.linear_velocity = spawn_data["velocity"]
	return item
