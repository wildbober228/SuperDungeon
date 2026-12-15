class_name FadingDecal
extends Decal
## Декаль удара (рана, пятно): случайный поворот и размер, через life секунд гаснет и пропадает.
## group — группа для общего предела (HitFx.SPLATTER_GROUP у пятен на полу).

@export var life: float = 40.0
@export var fade: float = 4.0
@export var size_range := Vector2(0.8, 1.25)
@export var group: StringName = &""

var _age: float = 0.0
var _alpha: float = 1.0


func _ready() -> void:
	if not group.is_empty():
		add_to_group(group)
	rotate_object_local(Vector3.UP, randf() * TAU)
	var k := randf_range(size_range.x, size_range.y)
	size = Vector3(size.x * k, size.y, size.z * k)
	_alpha = modulate.a


func _process(delta: float) -> void:
	_age += delta
	if _age > life:
		modulate.a = _alpha * clampf(1.0 - (_age - life) / fade, 0.0, 1.0)
		if _age > life + fade:
			queue_free()
