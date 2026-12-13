class_name Hurtbox
extends Area3D
## Куда можно попасть. receiver — нода с методом receive_hit(damage: float, attacker: Node3D),
## его вызывает хост. Пусто — получатель родитель. Форма — дочерняя CollisionShape3D в префабе.

@export var receiver: Node3D


func _ready() -> void:
	if receiver == null:
		receiver = get_parent() as Node3D


## Центр формы попадания — туда целятся проверки видимости.
func get_aim_point() -> Vector3:
	for child in get_children():
		if child is CollisionShape3D:
			return (child as Node3D).global_position
	return global_position
