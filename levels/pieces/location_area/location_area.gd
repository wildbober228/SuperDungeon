class_name LocationArea
extends Area3D
## Объём локации с названием: «Погреба» → «Склеп». Формы — дочерние CollisionShape3D с BoxShape3D
## (одна локация может состоять из нескольких коробок). Физика не нужна: HUD сам проверяет,
## в какой коробке точка игрока. Если точка в нескольких локациях — побеждает меньшая коробка
## (этаж башни внутри башни, зал посреди туннеля).

const GROUP := &"location_areas"

## Крупная часть мира: «Опушка», «Погреба», «Казармы и часовня».
@export var region: String = ""
## Комната внутри неё. Пусто — показываем только регион.
@export var display_name: String = ""
## Здесь охотится хоррор-моб: погреба и помещения частей замка (не дворы, не башни, не опушка).
@export var hunting: bool = false
## Часть замка (CastlePart.part_id): поднятый флаг части снимает охоту. Пусто — не освобождается никогда.
@export var part_id: StringName = &""


func _ready() -> void:
	add_to_group(GROUP)


## Охотится ли здесь моб сейчас (часть не освобождена).
func is_hunting_ground() -> bool:
	return hunting and (part_id.is_empty() or not GameState.liberated_parts.has(String(part_id)))


## Объём самой маленькой коробки, в которой лежит точка; INF — точка вне локации.
func volume_at(point: Vector3) -> float:
	var best := INF
	for child in get_children():
		var shape_node := child as CollisionShape3D
		if shape_node == null or not (shape_node.shape is BoxShape3D):
			continue
		var half := (shape_node.shape as BoxShape3D).size * 0.5
		var local := shape_node.global_transform.affine_inverse() * point
		if absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z:
			best = minf(best, half.x * half.y * half.z)
	return best


## Локация, в которой лежит точка, или null.
static func locate(tree: SceneTree, point: Vector3) -> LocationArea:
	var best: LocationArea = null
	var best_volume := INF
	for node in tree.get_nodes_in_group(GROUP):
		var area := node as LocationArea
		var volume := area.volume_at(point)
		if volume < best_volume:
			best_volume = volume
			best = area
	return best
