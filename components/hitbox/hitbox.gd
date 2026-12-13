class_name Hitbox
extends Area3D
## Зона удара. Пока active, каждый физический кадр ищет новые Hurtbox в зоне (ближние первыми);
## каждого получателя бьёт один раз за включение. Форма — дочерняя CollisionShape3D в префабе.

signal hit(hurtbox: Hurtbox)

## Получатель, по которому эта зона не бьёт (сам владелец).
@export var ignore: Node

var active: bool = false:
	set(value):
		if value and not active:
			_already_hit.clear()
		active = value

var _already_hit: Array[Node] = []


func _physics_process(_delta: float) -> void:
	if not active:
		return
	var fresh: Array[Hurtbox] = []
	for area in get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox.receiver == null or hurtbox.receiver == ignore:
			continue
		if hurtbox.receiver in _already_hit:
			continue
		fresh.append(hurtbox)
	var origin := global_position
	fresh.sort_custom(func(a: Hurtbox, b: Hurtbox) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	for hurtbox in fresh:
		_already_hit.append(hurtbox.receiver)
		hit.emit(hurtbox)
