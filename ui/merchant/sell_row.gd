class_name SellRow
extends HBoxContainer
## Строка окна торговца: предмет, цена, кнопка «Продать».

signal sell_pressed(index: int)

var _index: int = 0


func setup(item: ItemData, index: int) -> void:
	_index = index
	(%Icon as TextureRect).texture = item.icon
	(%Name as Label).text = item.display_name + (" (в руках)" if index < 0 else "")
	(%Price as Label).text = str(item.price)


func _on_sell_pressed() -> void:
	sell_pressed.emit(_index)
