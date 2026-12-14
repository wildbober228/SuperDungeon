class_name InventoryComponent
extends Node
## Рюкзак и крупный предмет в руках. Хранит и меняет хост, Sync раздаёт всем:
## authority компонента — хост, хотя самим игроком владеет клиент.
## Мелкий лут и расходники лежат в слотах рюкзака, крупный — в руках, по одному.
## Предметы ходят по сети как id (ItemData.find).

signal changed
## У всех пиров: предмет появился в рюкзаке или в руках (звук подбора).
signal item_added(item: ItemData)
## Только у владельца: короткое сообщение для HUD («Рюкзак полон»).
signal notice(text: String)

@export var capacity: int = 6
## Бросок крупного предмета: скорость вперёд и вверх, м/с.
@export var throw_speed: float = 3.0
@export var throw_lift: float = 1.2
## Насколько далеко от игрока клиент может указать точку броска, м.
@export var max_throw_offset: float = 2.5

## Синхронизируются (inventory_sync.tres), меняет только хост.
var slots: PackedStringArray = []:
	set(value):
		var old := slots
		slots = value
		for i in slots.size():
			if slots[i] != "" and (i >= old.size() or old[i] != slots[i]):
				_announce(slots[i])
		changed.emit()
var held: StringName = &"":
	set(value):
		var old := held
		held = value
		if held != &"" and held != old:
			_announce(held)
		changed.emit()


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	if multiplayer.is_server():
		clear()


static func of_peer(tree: SceneTree, peer_id: int) -> InventoryComponent:
	for node in tree.get_nodes_in_group("players"):
		if node.name == str(peer_id):
			return (node as Player).get_inventory()
	return null


func is_carrying() -> bool:
	return held != &""


func get_held_item() -> ItemData:
	return ItemData.find(held)


## null — слот пуст.
func get_slot_item(index: int) -> ItemData:
	return ItemData.find(StringName(slots[index])) if index >= 0 and index < slots.size() else null


func is_empty() -> bool:
	return not is_carrying() and slots.count("") == slots.size()


## Первый слот с этим предметом, −1 — нет.
func find_item(item: ItemData) -> int:
	return slots.find(String(item.id)) if item else -1


## Хост: пустой рюкзак на capacity слотов и пустые руки.
func clear() -> void:
	if not multiplayer.is_server():
		return
	var empty := PackedStringArray()
	empty.resize(capacity)
	slots = empty
	held = &""


## Хост: число слотов (рюкзак другого уровня). Лишние слоты отрезаются только пустые.
func set_capacity(count: int) -> void:
	if not multiplayer.is_server() or count == slots.size():
		return
	capacity = count
	var new_slots := slots.duplicate()
	if count > new_slots.size():
		var old_size := new_slots.size()
		new_slots.resize(count)
		for i in range(old_size, count):
			new_slots[i] = ""
	else:
		while new_slots.size() > count and new_slots[new_slots.size() - 1] == "":
			new_slots.resize(new_slots.size() - 1)
	slots = new_slots


## Хост: вынуть всё (рюкзак и руки) — для трупа.
func take_all() -> Array[ItemData]:
	var items: Array[ItemData] = []
	if is_carrying():
		items.append(remove(-1))
	for i in slots.size():
		var item := remove(i)
		if item:
			items.append(item)
	return items


## Хост: положить предмет. false — некуда (владелец увидит почему).
func try_take(item: ItemData) -> bool:
	if not multiplayer.is_server() or not (owner as Player).is_alive():
		return false
	if item.kind == ItemData.Kind.LARGE:
		if is_carrying():
			_tell("Руки заняты")
			return false
		held = item.id
		return true
	var index := slots.find("")
	if index < 0:
		_tell("Рюкзак полон")
		return false
	var new_slots := slots.duplicate()
	new_slots[index] = String(item.id)
	slots = new_slots
	return true


## Хост: вынуть предмет из слота (index −1 — из рук). null — там пусто.
func remove(index: int) -> ItemData:
	if not multiplayer.is_server():
		return null
	if index < 0:
		var item := get_held_item()
		held = &""
		return item
	var item := get_slot_item(index)
	if item:
		var new_slots := slots.duplicate()
		new_slots[index] = ""
		slots = new_slots
	return item


## Владелец: бросить крупный предмет из рук туда, куда смотрит камера.
func request_throw(origin: Vector3, direction: Vector3) -> void:
	if not is_carrying():
		return
	if multiplayer.is_server():
		_throw(origin, direction)
	else:
		_server_throw.rpc_id(1, origin, direction)


@rpc("any_peer", "call_remote", "reliable")
func _server_throw(origin: Vector3, direction: Vector3) -> void:
	if multiplayer.get_remote_sender_id() == _owner_peer():
		_throw(origin, direction)


func _throw(origin: Vector3, direction: Vector3) -> void:
	var player := owner as Node3D
	if not is_carrying() or origin.distance_to(player.global_position) > max_throw_offset:
		return
	var spawner := ItemSpawner.of(get_tree())
	if spawner == null:
		return
	var item := remove(-1)
	direction = direction.normalized()
	var yaw := Basis(Vector3.UP, player.global_rotation.y)
	spawner.spawn_item(item, Transform3D(yaw, origin), direction * throw_speed + Vector3.UP * throw_lift)


func _tell(text: String) -> void:
	var peer := _owner_peer()
	if peer == multiplayer.get_unique_id():
		notice.emit(text)
	else:
		_notify.rpc_id(peer, text)


@rpc("authority", "call_remote", "reliable")
func _notify(text: String) -> void:
	notice.emit(text)


func _owner_peer() -> int:
	return owner.name.to_int()


func _announce(item_id: StringName) -> void:
	# Начальное состояние при спавне игрока (до _ready) — не подбор.
	if is_node_ready():
		var item := ItemData.find(item_id)
		if item:
			item_added.emit(item)
