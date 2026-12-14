class_name Merchant
extends Node3D
## Торговец на опушке. E → хост открывает окно торговли тому, кто подошёл.
## Продажа и покупка — RPC хосту: он проверяет дистанцию и деньги общего кошелька
## (GameState). Покупка улучшения — следующий уровень надетой вещи (GearData.next).

@export var general_library: AnimationLibrary
@export var idle_animation: StringName = &"general/Idle_B"
## Дальше этого от торговца продавать нельзя (окно закрывается), м.
@export var max_distance: float = 4.0
## Расходники на продажу (фляги масла).
@export var stock: MerchantStock

@onready var _anim: AnimationPlayer = %AnimationPlayer
@onready var _interactable: Interactable = %Interactable


func _ready() -> void:
	add_to_group("merchants")
	_anim.add_animation_library("general", general_library)
	_anim.get_animation(idle_animation).loop_mode = Animation.LOOP_LINEAR
	_anim.play(idle_animation)
	_interactable.interacted.connect(_on_interacted)


func is_in_reach(player: Node3D) -> bool:
	return player.global_position.distance_to(global_position) <= max_distance


func _on_interacted(peer_id: int) -> void:
	_open.rpc_id(peer_id)


@rpc("authority", "call_local", "reliable")
func _open() -> void:
	Events.merchant_opened.emit(self)


## Продать предмет из слота (−1 — из рук).
func request_sell(index: int) -> void:
	if multiplayer.is_server():
		_sell(multiplayer.get_unique_id(), [index])
	else:
		_server_sell.rpc_id(1, [index])


## Продать всё: рюкзак и предмет в руках.
func request_sell_all() -> void:
	if multiplayer.is_server():
		_sell(multiplayer.get_unique_id(), [])
	else:
		_server_sell.rpc_id(1, [])


## Купить следующий уровень вещи в слоте (GearData.Slot).
func request_buy_gear(slot: int) -> void:
	if multiplayer.is_server():
		_buy_gear(multiplayer.get_unique_id(), slot)
	else:
		_server_buy_gear.rpc_id(1, slot)


## Купить расходник из stock.
func request_buy_item(item_id: StringName) -> void:
	if multiplayer.is_server():
		_buy_item(multiplayer.get_unique_id(), item_id)
	else:
		_server_buy_item.rpc_id(1, item_id)


@rpc("any_peer", "call_remote", "reliable")
func _server_buy_gear(slot: int) -> void:
	_buy_gear(multiplayer.get_remote_sender_id(), slot)


@rpc("any_peer", "call_remote", "reliable")
func _server_buy_item(item_id: StringName) -> void:
	_buy_item(multiplayer.get_remote_sender_id(), item_id)


func _buy_gear(peer_id: int, slot: int) -> void:
	var loadout := LoadoutComponent.of_peer(get_tree(), peer_id)
	if loadout == null or not is_in_reach(loadout.owner as Node3D):
		return
	var current := loadout.get_gear(slot)
	var upgrade := current.next if current else null
	if upgrade and GameState.spend_money(upgrade.price):
		loadout.equip(upgrade)


func _buy_item(peer_id: int, item_id: StringName) -> void:
	var inventory := InventoryComponent.of_peer(get_tree(), peer_id)
	var item := ItemData.find(item_id)
	if inventory == null or item == null or not is_in_reach(inventory.owner as Node3D):
		return
	if stock == null or not stock.items.has(item) or GameState.money < item.buy_price:
		return
	if inventory.try_take(item):
		GameState.spend_money(item.buy_price)


## indexes пустой — всё.
@rpc("any_peer", "call_remote", "reliable")
func _server_sell(indexes: Array) -> void:
	_sell(multiplayer.get_remote_sender_id(), indexes)


func _sell(peer_id: int, indexes: Array) -> void:
	var inventory := InventoryComponent.of_peer(get_tree(), peer_id)
	if inventory == null or not is_in_reach(inventory.owner as Node3D):
		return
	if indexes.is_empty():
		indexes = range(-1, inventory.slots.size())
	var total := 0
	for index: int in indexes:
		var item := inventory.remove(index)
		if item:
			total += item.price
			Events.loot_sold.emit(peer_id, item.id)
	GameState.add_money(total)
