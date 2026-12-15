class_name ObjectiveList
extends Resource
## Список глобальных целей по порядку и строка «всё выполнено».

@export var objectives: Array[ObjectiveData] = []
## Главная цель игры одной строкой: «Отбить замок».
@export var goal: String = "Отбить замок у нежити"
## Что писать, когда все цели выполнены.
@export var finished: String = "Замок отбит!"
## Постоянная подсказка внизу панели.
@export_multiline var side_hint: String = ""


## Текущая цель или null, если всё выполнено.
func current() -> ObjectiveData:
	for objective in objectives:
		if not objective.is_done():
			return objective
	return null


func done_count() -> int:
	return objectives.filter(func(o: ObjectiveData) -> bool: return o.is_done()).size()
