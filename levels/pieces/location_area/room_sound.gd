extends AudioStreamPlayer3D
## Тихие звуки окружения только в комнате слушателя. Не влияют на тревогу.
@export var interval := Vector2(6.0, 14.0)
@export var beats := 1
@export var base_pitch := 1.0

var _rng := RandomNumberGenerator.new()
var _left := 0.0
var _remaining := 0
var _inside := false
@onready var _room := get_parent() as LocationArea


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	var camera := get_viewport().get_camera_3d()
	# Поверхностные зоны локаций захватывают также крыши.
	if camera == null or absf(camera.global_position.y - global_position.y) > 3.0 \
			or not is_finite(_room.volume_at(camera.global_position)):
		_inside = false
		_remaining = 0
		_left = 0.45
		return
	if not _inside:
		_inside = true
		_left = _rng.randf_range(0.7, 2.4)
		return
	if _remaining == 0:
		_remaining = beats
	pitch_scale = base_pitch * _rng.randf_range(0.88, 1.09)
	play()
	_remaining -= 1
	_left = _rng.randf_range(0.48, 0.68) if _remaining > 0 else _rng.randf_range(interval.x, interval.y)
