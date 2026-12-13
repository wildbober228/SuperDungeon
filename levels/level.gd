class_name Level
extends Node3D
## Корень уровня: группа "level" (по ней игроки понимают, что уровень загружен)
## и точки спавна игроков.

@onready var _spawns: Node3D = %PlayerSpawns


func _ready() -> void:
	add_to_group("level")


func get_spawn_transform(index: int) -> Transform3D:
	var points := _spawns.get_children()
	if points.is_empty():
		return global_transform
	return (points[index % points.size()] as Node3D).global_transform
