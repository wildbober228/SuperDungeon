class_name LoadoutComponent
extends Node
## Снаряжение игрока (меч, броня, амулет, фонарь, рюкзак) и масло в фонаре.
## Хранит и меняет хост, Sync раздаёт всем: authority компонента — хост, как у инвентаря.
## Снаряжение ходит по сети путями к .tres (GearData.find). Масло считает хост:
## горит, пока игрок жив и не на опушке; на клиенты уходит шагами по oil_sync_step.

signal changed
## Масло изменилось (у всех пиров): доля от ёмкости фонаря 0..1.
signal oil_changed(fraction: float)
## Только у владельца: короткое сообщение для HUD.
signal notice(text: String)

@export var starter: LoadoutData
## Фляга масла из рюкзака и сколько она доливает, с горения.
@export var oil_flask: ItemData
@export var flask_oil: float = 150.0
## На опушке (HubArea) масло не горит: там костёр.
@export var burn_in_hub: bool = false
## Шаг, с которым масло уходит клиентам, с горения.
@export var oil_sync_step: float = 1.0

## Синхронизируются (loadout_sync.tres), меняет только хост.
var gear: PackedStringArray = []:
	set(value):
		gear = value
		changed.emit()
		oil_changed.emit(get_oil_fraction())
var oil: float = 0.0:
	set(value):
		oil = value
		oil_changed.emit(get_oil_fraction())

## Хост: точное масло (oil — округлённое для сети).
var _oil_exact: float = 0.0


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	if multiplayer.is_server():
		reset_to_starter()


static func of_peer(tree: SceneTree, peer_id: int) -> LoadoutComponent:
	for node in tree.get_nodes_in_group("players"):
		if node.name == str(peer_id):
			return (node as Player).get_loadout()
	return null


func get_gear(slot: GearData.Slot) -> GearData:
	return GearData.find(gear[slot]) if slot < gear.size() else null


func get_weapon() -> WeaponData:
	return get_gear(GearData.Slot.WEAPON) as WeaponData


func get_armor() -> ArmorData:
	return get_gear(GearData.Slot.ARMOR) as ArmorData


func get_amulet() -> AmuletData:
	return get_gear(GearData.Slot.AMULET) as AmuletData


func get_lantern() -> LanternData:
	return get_gear(GearData.Slot.LANTERN) as LanternData


func get_backpack() -> BackpackData:
	return get_gear(GearData.Slot.BACKPACK) as BackpackData


func get_oil_fraction() -> float:
	var lantern := get_lantern()
	return clampf(oil / lantern.capacity, 0.0, 1.0) if lantern and lantern.capacity > 0.0 else 0.0


## Хост: стартовый набор и полный фонарь (новая игра, возрождение).
func reset_to_starter() -> void:
	if not multiplayer.is_server():
		return
	var paths := PackedStringArray()
	for data in starter.to_list():
		paths.append(data.resource_path)
	gear = paths
	_set_oil(get_lantern().capacity)
	_inventory().set_capacity(get_backpack().slots)


## Хост: надеть вещь в её слот. Возвращает то, что было в слоте.
func equip(data: GearData) -> GearData:
	if not multiplayer.is_server():
		return null
	var previous := get_gear(data.slot)
	var paths := gear.duplicate()
	paths[data.slot] = data.resource_path
	gear = paths
	if data is LanternData:
		_set_oil(minf(_oil_exact, (data as LanternData).capacity))
	elif data is BackpackData:
		_inventory().set_capacity((data as BackpackData).slots)
	return previous


## Хост: долить масло (не больше ёмкости фонаря).
func add_oil(amount: float) -> void:
	var lantern := get_lantern()
	if lantern:
		_set_oil(minf(_oil_exact + amount, lantern.capacity))


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or _oil_exact <= 0.0:
		return
	var player := owner as Player
	if not player.is_alive() or (not burn_in_hub and HubArea.contains(get_tree(), player)):
		return
	# Навык «Бережливость»: масло горит медленнее.
	var thrift := clampf(player.get_skill_bonus(SkillData.Stat.OIL_SAVING), 0.0, 0.8)
	_oil_exact = maxf(_oil_exact - get_lantern().burn_per_second * (1.0 - thrift) * delta, 0.0)
	if absf(_oil_exact - oil) >= oil_sync_step or _oil_exact <= 0.0:
		oil = _oil_exact


func _set_oil(value: float) -> void:
	_oil_exact = value
	oil = value


## Владелец: долить масло флягой из рюкзака.
func request_use_flask() -> void:
	if multiplayer.is_server():
		_use_flask()
	else:
		_server_use_flask.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _server_use_flask() -> void:
	if multiplayer.get_remote_sender_id() == _owner_peer():
		_use_flask()


func _use_flask() -> void:
	var lantern := get_lantern()
	var inventory := _inventory()
	if lantern == null or not (owner as Player).is_alive():
		return
	if _oil_exact >= lantern.capacity - 1.0:
		_tell("Фонарь полон")
		return
	var index := inventory.find_item(oil_flask)
	if index < 0:
		_tell("Нет фляги с маслом")
		return
	inventory.remove(index)
	add_oil(flask_oil)
	_tell("Фонарь заправлен")


## Владелец: я умер. Хост кладёт всё добро в останки и выдаёт стартовый набор.
func report_death() -> void:
	if multiplayer.is_server():
		_drop_everything()
	else:
		_server_report_death.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _server_report_death() -> void:
	if multiplayer.get_remote_sender_id() == _owner_peer():
		_drop_everything()


func _drop_everything() -> void:
	var player := owner as Player
	var spawner := CorpseSpawner.of(get_tree())
	if spawner == null:
		return
	# Убитого хоррор-мобом он утаскивает: останки ложатся в его логове.
	var corpse := spawner.spawn_corpse(Horror.remains_spot(player), player.global_rotation.y, player.player_name)
	var bag := corpse.get_bag()
	for item in _inventory().take_all():
		bag.add_item(item)
	for slot in gear.size():
		var data := get_gear(slot)
		if data and data.level > 1:
			bag.add_gear(data)
	reset_to_starter()
	if bag.is_empty():
		corpse.queue_free()


func _inventory() -> InventoryComponent:
	return owner.get_node("%Inventory") as InventoryComponent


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
