class_name Interactable
extends Area3D
## Точка взаимодействия (слой interactables). Клиент вызывает request_interact(),
## хост проверяет дистанцию до игрока и сообщает владельцу сигналом interacted.
## С hold = true клавишу держат: request_hold(true/false), хост шлёт hold_changed.
## Форму кладём дочерней CollisionShape3D в префабе-владельце.

signal interacted(peer_id: int)
## Хост: игрок начал или перестал держать (только для hold).
signal hold_changed(peer_id: int, holding: bool)

@export var prompt: String = "Взаимодействовать"
@export var max_distance: float = 3.0
## Держать клавишу, а не нажать (ворот флагштока).
@export var hold: bool = false


func request_interact() -> void:
	if multiplayer.is_server():
		_try_interact(multiplayer.get_unique_id())
	else:
		_server_interact.rpc_id(1)


func request_hold(active: bool) -> void:
	if multiplayer.is_server():
		_try_hold(multiplayer.get_unique_id(), active)
	else:
		_server_hold.rpc_id(1, active)


@rpc("any_peer", "call_remote", "reliable")
func _server_interact() -> void:
	_try_interact(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _server_hold(active: bool) -> void:
	_try_hold(multiplayer.get_remote_sender_id(), active)


func _try_interact(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	var player := find_player(peer_id)
	if player == null or player.global_position.distance_to(global_position) > max_distance:
		return
	interacted.emit(peer_id)


func _try_hold(peer_id: int, active: bool) -> void:
	if not multiplayer.is_server():
		return
	if active and not is_in_reach(peer_id):
		return
	hold_changed.emit(peer_id, active)


## Хост: игрок жив и рядом (держащих проверяют каждый кадр).
func is_in_reach(peer_id: int) -> bool:
	var player := find_player(peer_id) as Player
	return player != null and player.is_alive() \
		and player.global_position.distance_to(global_position) <= max_distance


func find_player(peer_id: int) -> Node3D:
	for node in get_tree().get_nodes_in_group("players"):
		if node.name == str(peer_id):
			return node as Node3D
	return null
