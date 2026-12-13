extends OmniLight3D
## Мерцание факела: энергия света гуляет по шуму вокруг базовой.

@export var amplitude: float = 0.18
@export var speed: float = 6.0

var _base_energy: float
var _time: float
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_base_energy = light_energy
	_time = randf() * 1000.0
	_noise.frequency = 1.0


func _process(delta: float) -> void:
	_time += delta * speed
	light_energy = _base_energy * (1.0 + amplitude * _noise.get_noise_1d(_time))
