class_name Interactable
extends Area3D
## Точка взаимодействия (слой interactables). Клиент вызывает request_interact(),
## хост проверяет дистанцию до игрока и сообщает владельцу сигналом interacted.
## Форму кладём дочерней CollisionShape3D в префабе-владельце.

signal interacted(peer_id: int)

@export var prompt: String = "Взаимодействовать"
@export var max_distance: float = 3.0


func request_interact() -> void:
	if multiplayer.is_server():
		_try_interact(multiplayer.get_unique_id())
	else:
		_server_interact.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _server_interact() -> void:
	_try_interact(multiplayer.get_remote_sender_id())


func _try_interact(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var player := _find_player(peer_id)
	if player == null or player.global_position.distance_to(global_position) > max_distance:
		return
	interacted.emit(peer_id)


func _find_player(peer_id: int) -> Node3D:
	for node in get_tree().get_nodes_in_group("players"):
		if node.name == str(peer_id):
			return node as Node3D
	return null
