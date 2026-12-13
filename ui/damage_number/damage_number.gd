extends Label3D
## Всплывающее число урона: поднимается и тает.

@export var rise: float = 0.7
@export var lifetime: float = 0.9


func _ready() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position:y", position.y + rise, lifetime).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "modulate:a", 0.0, lifetime).set_delay(lifetime * 0.4)
	tween.chain().tween_callback(queue_free)
