class_name PlayerLantern
extends Node3D
## Фонарь на поясе: свет зависит от масла. Ниже low_fraction тускнеет и мерцает,
## без масла гаснет. Дальность и яркость — от уровня фонаря (LanternData).

@export var low_fraction: float = 0.15
## Самая тусклая доля яркости перед тем, как погаснуть.
@export var min_dim: float = 0.3
@export var flicker_amplitude: float = 1.0
@export var flicker_speed: float = 11.0

var _energy: float = 3.0
var _fraction: float = 1.0
var _time: float = 0.0
var _noise := FastNoiseLite.new()

@onready var _light: OmniLight3D = %Light


func _ready() -> void:
	_energy = _light.light_energy
	_noise.frequency = 1.0
	_time = randf() * 100.0


func setup(data: LanternData) -> void:
	if data == null:
		return
	_energy = data.light_energy
	_light.omni_range = data.light_range


func set_oil(fraction: float) -> void:
	_fraction = fraction


func _process(delta: float) -> void:
	_light.visible = _fraction > 0.0
	if _fraction <= 0.0:
		return
	if _fraction >= low_fraction:
		_light.light_energy = _energy
		return
	_time += delta * flicker_speed
	var dim := _fraction / low_fraction
	var flicker := 1.0 + _noise.get_noise_1d(_time) * flicker_amplitude * (1.0 - dim)
	_light.light_energy = _energy * lerpf(min_dim, 1.0, dim) * maxf(flicker, 0.1)
