extends Node3D
## Языки пламени костра: каждый дочерний меш колышется по своему шуму (выше — уже).

@export var amplitude: float = 0.3
@export var speed: float = 5.0

var _time: float
var _bases: Array[Vector3] = []
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_time = randf() * 1000.0
	_noise.frequency = 1.0
	for child: Node3D in get_children():
		_bases.append(child.scale)


func _process(delta: float) -> void:
	_time += delta * speed
	for i in _bases.size():
		var n := _noise.get_noise_2d(_time, i * 37.0)
		var flame := get_child(i) as Node3D
		flame.scale = _bases[i] * Vector3(1.0 - n * amplitude * 0.5, 1.0 + n * amplitude, 1.0 - n * amplitude * 0.5)
