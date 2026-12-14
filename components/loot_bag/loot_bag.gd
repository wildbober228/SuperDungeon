class_name LootBag
extends Node
## Содержимое трупа (позже и сундука): предметы и снаряжение. Хранит хост, Sync
## раздаёт всем. Запись — «item:<id предмета>» или «gear:<путь к .tres снаряжения>».

signal changed

## Синхронизируется (loot_bag_sync.tres), меняет только хост.
var entries: PackedStringArray = []:
	set(value):
		entries = value
		changed.emit()


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func is_empty() -> bool:
	return entries.is_empty()


## ItemData или GearData.
func get_entry(index: int) -> Resource:
	if index < 0 or index >= entries.size():
		return null
	var parts := entries[index].split(":", true, 1)
	return ItemData.find(StringName(parts[1])) if parts[0] == "item" else GearData.find(parts[1])


func add_item(item: ItemData) -> void:
	_append("item:%s" % item.id)


func add_gear(data: GearData) -> void:
	_append("gear:%s" % data.resource_path)


## Хост: отдать запись игроку. Предмет — в рюкзак или в руки, снаряжение — надеть
## (то, что было надето, кроме стартового, ложится обратно в мешок). true — взял.
func give(index: int, peer_id: int, only_upgrades: bool = false) -> bool:
	var entry := get_entry(index)
	if entry is ItemData:
		var inventory := InventoryComponent.of_peer(get_tree(), peer_id)
		if inventory == null or not inventory.try_take(entry):
			return false
	elif entry is GearData:
		var loadout := LoadoutComponent.of_peer(get_tree(), peer_id)
		var data := entry as GearData
		if loadout == null or not (loadout.owner as Player).is_alive():
			return false
		var current := loadout.get_gear(data.slot)
		if only_upgrades and current and current.level >= data.level:
			return false
		var previous := loadout.equip(data)
		_remove(index)
		if previous and previous.level > 1:
			add_gear(previous)
		return true
	else:
		return false
	_remove(index)
	return true


func _append(entry: String) -> void:
	if multiplayer.is_server():
		var list := entries.duplicate()
		list.append(entry)
		entries = list


func _remove(index: int) -> void:
	var list := entries.duplicate()
	list.remove_at(index)
	entries = list
