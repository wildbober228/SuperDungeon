class_name ItemSlot
extends PanelContainer
## Слот предмета: иконка и подпись. Пустой слот — просто рамка.


func show_item(item: ItemData) -> void:
	(%Icon as TextureRect).texture = item.icon if item else null
	(%Name as Label).text = item.display_name if item else ""
	tooltip_text = "%s — %d" % [item.display_name, item.price] if item else ""
