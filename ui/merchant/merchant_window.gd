class_name MerchantWindow
extends PanelContainer
## Окно торговца в две колонки. «Продать» — что есть у игрока (рюкзак и руки),
## «Купить» — следующий уровень каждой надетой вещи и расходники торговца.
## Пока окно открыто, мышь свободна; закрывается кнопкой, Esc, E, Tab или если
## игрок отошёл. Строки — инстансы sell_row.tscn и entry_row.tscn.

@export var sell_row_scene: PackedScene
@export var buy_row_scene: PackedScene

var _merchant: Merchant
var _player: Player

## Кадр, в котором окно открылось. У хоста окно открывается тем же нажатием E,
## и это нажатие может прийти сюда следом (порядок зависит от фокуса поля игры
## после кликов мышью) — его не считаем командой «закрыть».
var _opened_frame: int = -1

@onready var _sell_rows: VBoxContainer = %SellRows
@onready var _buy_rows: VBoxContainer = %BuyRows
@onready var _empty: Label = %Empty
@onready var _money: Label = %Money
@onready var _sell_all: Button = %SellAll
@onready var _coin_sound: AudioStreamPlayer = %CoinSound


func _ready() -> void:
	visible = false
	Events.merchant_opened.connect(_on_merchant_opened)
	GameState.money_changed.connect(_on_money_changed)
	_on_money_changed(GameState.money)


func _on_merchant_opened(merchant: Node3D) -> void:
	var player := _local_player()
	if player == null:
		return
	_merchant = merchant as Merchant
	if _player != player:
		_player = player
		player.get_inventory().changed.connect(_refresh)
		player.get_loadout().changed.connect(_refresh)
	_refresh()
	visible = true
	_opened_frame = Engine.get_process_frames()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not visible:
		return
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if visible and Engine.get_process_frames() != _opened_frame and (event.is_action_pressed("pause") \
			or event.is_action_pressed("interact") or event.is_action_pressed("inventory")):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible:
		return
	if not is_instance_valid(_player) or not _player.is_alive() or not is_instance_valid(_merchant) \
			or not _merchant.is_in_reach(_player):
		close()


func _refresh() -> void:
	if not is_instance_valid(_player):
		return
	_refresh_sell()
	_refresh_buy()


func _refresh_sell() -> void:
	_clear(_sell_rows)
	var inventory := _player.get_inventory()
	var entries: Array = []
	if inventory.is_carrying():
		entries.append([-1, inventory.get_held_item()])
	for i in inventory.slots.size():
		var item := inventory.get_slot_item(i)
		if item:
			entries.append([i, item])
	var total := 0
	for entry: Array in entries:
		var row := sell_row_scene.instantiate() as SellRow
		_sell_rows.add_child(row)
		row.setup(entry[1], entry[0])
		row.sell_pressed.connect(_on_sell_pressed)
		total += (entry[1] as ItemData).price
	_empty.visible = entries.is_empty()
	_sell_all.disabled = entries.is_empty()
	_sell_all.text = "Продать всё · %d" % total if total > 0 else "Продать всё"


func _refresh_buy() -> void:
	_clear(_buy_rows)
	var loadout := _player.get_loadout()
	for slot in GearData.Slot.values():
		var current := loadout.get_gear(slot)
		if current == null or current.next == null:
			continue
		var upgrade := current.next
		var row := buy_row_scene.instantiate() as EntryRow
		_buy_rows.add_child(row)
		row.setup(slot, upgrade.icon, "%s (ур. %d)" % [upgrade.display_name, upgrade.level],
			"%s · сейчас: %s" % [upgrade.summary, current.summary], upgrade.price, "Купить")
		row.set_enabled(GameState.money >= upgrade.price)
		row.action_pressed.connect(_on_buy_gear_pressed)
	if _merchant.stock:
		for item in _merchant.stock.items:
			var row := buy_row_scene.instantiate() as EntryRow
			_buy_rows.add_child(row)
			row.setup(item.id, item.icon, item.display_name, "", item.buy_price, "Купить")
			row.set_enabled(GameState.money >= item.buy_price)
			row.action_pressed.connect(_on_buy_item_pressed)


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _on_sell_pressed(index: int) -> void:
	_merchant.request_sell(index)
	_coin_sound.play()


func _on_sell_all_pressed() -> void:
	_merchant.request_sell_all()
	_coin_sound.play()


func _on_buy_gear_pressed(slot: Variant) -> void:
	_merchant.request_buy_gear(slot)
	_coin_sound.play()


func _on_buy_item_pressed(item_id: Variant) -> void:
	_merchant.request_buy_item(item_id)
	_coin_sound.play()


func _on_close_pressed() -> void:
	close()


func _on_money_changed(money: int) -> void:
	_money.text = str(money)
	if visible:
		_refresh_buy()


func _local_player() -> Player:
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority():
			return node as Player
	return null
