class_name BackpackPanel
extends PanelContainer
## Окно рюкзака (Tab): слоты, предмет в руках, общий кошелёк.
## Слоты — инстансы item_slot.tscn, их столько, сколько у рюкзака мест.

@export var slot_scene: PackedScene

var _inventory: InventoryComponent

@onready var _slots: HBoxContainer = %Slots
@onready var _held: ItemSlot = %Held
@onready var _money: Label = %Money


func _ready() -> void:
	GameState.money_changed.connect(_on_money_changed)
	_on_money_changed(GameState.money)


func bind(inventory: InventoryComponent) -> void:
	if _inventory:
		_inventory.changed.disconnect(_refresh)
	_inventory = inventory
	_inventory.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if not is_instance_valid(_inventory):
		return
	var count := _inventory.slots.size()
	while _slots.get_child_count() < count:
		_slots.add_child(slot_scene.instantiate())
	while _slots.get_child_count() > count:
		var extra := _slots.get_child(_slots.get_child_count() - 1)
		_slots.remove_child(extra)
		extra.queue_free()
	for i in count:
		(_slots.get_child(i) as ItemSlot).show_item(_inventory.get_slot_item(i))
	_held.show_item(_inventory.get_held_item())


func _on_money_changed(money: int) -> void:
	_money.text = str(money)
