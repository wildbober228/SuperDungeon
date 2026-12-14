class_name CastlePart
extends Node3D
## Часть замка. Точки спавна врагов и лута внутри неё знают свою часть (part_of).
## Хост не заселяет врагами освобождённую часть, лута там почти нет (GameState.liberated_parts).

@export var part_id: StringName = &"part_1"
@export var display_name: String = ""
## Шанс лута в освобождённой части — такая доля от обычного.
@export_range(0.0, 1.0) var liberated_loot_factor: float = 0.15


func _ready() -> void:
	add_to_group("castle_parts")


func is_liberated() -> bool:
	return GameState.liberated_parts.has(String(part_id))


## Часть замка, внутри которой лежит узел (ближайший CastlePart выше по дереву), или null.
static func part_of(node: Node) -> CastlePart:
	var current := node.get_parent()
	while current:
		if current is CastlePart:
			return current
		current = current.get_parent()
	return null
