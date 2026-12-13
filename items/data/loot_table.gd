class_name LootTable
extends Resource
## Что может выпасть в точке лута: предметы и их веса (вес по умолчанию 1).

@export var items: Array[ItemData] = []
@export var weights: PackedFloat32Array = []


func roll() -> ItemData:
	if items.is_empty():
		return null
	var total := 0.0
	for i in items.size():
		total += _weight(i)
	var pick := randf() * total
	for i in items.size():
		pick -= _weight(i)
		if pick <= 0.0:
			return items[i]
	return items.back()


func _weight(index: int) -> float:
	return weights[index] if index < weights.size() else 1.0
