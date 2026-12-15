class_name PlayerLantern
extends Node3D
## Фонарь на поясе: свет зависит от масла. Ниже low_fraction тускнеет и мерцает,
## без масла гаснет. Дальность и яркость — от уровня фонаря (LanternData).

@export var low_fraction: float = 0.15
## Самая тусклая доля яркости перед тем, как погаснуть.
@export var min_dim: float = 0.3
@export var flicker_amplitude: float = 1.0
@export var flicker_speed: float = 11.0
## Хоррор-моб ближе этого — фонарь мерцает, тем сильнее, чем он ближе, м.
@export var horror_range: float = 11.0
## Самая сильная просадка яркости от моба (доля).
@export var horror_flicker: float = 0.75
@export var horror_flicker_speed: float = 14.0

var _energy: float = 3.0
var _fraction: float = 1.0
var _time: float = 0.0
var _noise := FastNoiseLite.new()
var _horror_near: float = 0.0
var _horror_check: float = 0.0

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
	var energy := _energy
	if _fraction < low_fraction:
		_time += delta * flicker_speed
		var dim := _fraction / low_fraction
		var flicker := 1.0 + _noise.get_noise_1d(_time) * flicker_amplitude * (1.0 - dim)
		energy *= lerpf(min_dim, 1.0, dim) * maxf(flicker, 0.1)
	_light.light_energy = energy * _horror_dim(delta)


## Множитель яркости от близости хоррор-моба: пламя вздрагивает и проседает.
func _horror_dim(delta: float) -> float:
	_horror_check -= delta
	if _horror_check <= 0.0:
		_horror_check = 0.2
		var distance := Horror.nearest_distance(get_tree(), global_position)
		_horror_near = clampf(1.0 - distance / horror_range, 0.0, 1.0)
	if _horror_near <= 0.0:
		return 1.0
	_time += delta * horror_flicker_speed
	var dip := maxf(_noise.get_noise_1d(_time * 1.7 + 50.0), 0.0) * 2.0
	return 1.0 - clampf(dip, 0.0, 1.0) * horror_flicker * sqrt(_horror_near)
