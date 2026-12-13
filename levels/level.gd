class_name Level
extends Node3D
## Корень уровня: группа "level" (по ней игроки понимают, что уровень загружен),
## точки спавна игроков. Если есть %Nav — хост печёт навмеш для ИИ при загрузке.

signal navigation_ready

var navigation_baked: bool = false

@onready var _spawns: Node3D = %PlayerSpawns


func _ready() -> void:
	add_to_group("level")
	var nav := get_node_or_null("%Nav") as NavigationRegion3D
	if nav and multiplayer.is_server():
		nav.bake_finished.connect(_on_bake_finished, CONNECT_ONE_SHOT)
		nav.bake_navigation_mesh(true)


func _on_bake_finished() -> void:
	navigation_baked = true
	navigation_ready.emit()


func get_spawn_transform(index: int) -> Transform3D:
	var points := _spawns.get_children()
	if points.is_empty():
		return global_transform
	return (points[index % points.size()] as Node3D).global_transform
