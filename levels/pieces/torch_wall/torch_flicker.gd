extends OmniLight3D
## Мерцание факела: энергия света гуляет по шуму вокруг базовой.

@export var amplitude: float = 0.18
@export var speed: float = 6.0

## Только у настенных факелов. Костёр анимируется отдельно.
@export var flame: MeshInstance3D
var _rest: Transform3D
var _height: float
var _base_energy: float
var _time: float
var _check_in := 0.0
var _distant := false
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_base_energy = light_energy
	if flame:
		_rest = flame.transform
		_height = flame.get_aabb().size.y
	_time = randf() * 1000.0
	_check_in = fmod(_time, 0.35)
	_noise.frequency = 1.0


func _process(delta: float) -> void:
	_time += delta * speed
	if flame and distance_fade_enabled:
		_check_in -= delta
		if _check_in <= 0.0:
			_check_in = 0.35
			var camera := get_viewport().get_camera_3d()
			var radius := distance_fade_begin + distance_fade_length + 2.0
			_distant = camera != null and global_position.distance_squared_to(camera.global_position) > radius * radius
		if _distant:
			return
	var pulse := _noise.get_noise_1d(_time)
	light_energy = _base_energy * (1.0 + amplitude * pulse)
	if flame and flame.is_visible_in_tree():
		# Меняем высоту и наклон, оставляя основание на чаше.
		var tip := Vector3(_noise.get_noise_1d(_time * 0.57 + 31.0) * 0.28, pulse * 0.38, 0.0)
		var pose := _rest
		pose.basis.y += _rest.basis * tip
		pose.origin += _rest.basis * tip * (_height * 0.5)
		flame.transform = pose
