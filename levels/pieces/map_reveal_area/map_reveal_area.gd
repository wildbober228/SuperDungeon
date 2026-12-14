class_name MapRevealArea
extends Area3D
## Обзорная точка (верх башни): игрок вошёл — хост открывает на карте прямоугольник
## reveal_size с центром в reveal_center (смещение от узла по x, z).

@export var reveal_size := Vector2(60.0, 60.0)
@export var reveal_center := Vector2.ZERO


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if multiplayer.is_server() and body is Player:
		var center := Vector2(global_position.x, global_position.z) + reveal_center
		MapState.reveal_rect(Rect2(center - reveal_size * 0.5, reveal_size))
