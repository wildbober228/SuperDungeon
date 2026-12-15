class_name ObjectiveData
extends Resource
## Глобальная цель партии в HUD. Цели идут по порядку: текущая — первая невыполненная.
## Выполнена, когда освобождена часть part_id (поднят флаг). Тексты предложены Claude (2026-12-14).

@export var title: String = ""
## Подсказка, где искать и что делать.
@export_multiline var hint: String = ""
@export var part_id: StringName


func is_done() -> bool:
	return GameState.liberated_parts.has(String(part_id))
