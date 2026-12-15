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
var _base_color: Color
var _noise := FastNoiseLite.new()
var _horror_near: float = 0.0
var _horror_check: float = 0.0

@onready var _light: OmniLight3D = %Light


func _ready() -> void:
	_energy = _light.light_energy
	_base_color = _light.light_color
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
	# Один ход времени: нехватка масла не ускоряет сигнал опасности.
	_time += delta
	var low := 1.0 - clampf(_fraction / maxf(low_fraction, 0.001), 0.0, 1.0)
	var flutter := _noise.get_noise_1d(_time * 1.8) * 0.035
	if low > 0.0:
		flutter += _noise.get_noise_1d(_time * flicker_speed) * flicker_amplitude * low
	var danger := _horror_dim(delta)
	# Догорающий фитиль краснеет, близость существа обесцвечивает свет.
	var fire := _base_color.lerp(Color(1.0, 0.39, 0.13), low)
	_light.light_color = fire.lerp(Color(0.65, 0.78, 1.0), (1.0 - danger) * 0.55)
	_light.light_energy = _energy * lerpf(1.0, min_dim, low) * maxf(1.0 + flutter, 0.1) * danger


## Множитель яркости от близости хоррор-моба: пламя вздрагивает и проседает.
func _horror_dim(delta: float) -> float:
	_horror_check -= delta
	if _horror_check <= 0.0:
		_horror_check = 0.2
		var distance := Horror.nearest_distance(get_tree(), global_position)
		_horror_near = clampf(1.0 - distance / horror_range, 0.0, 1.0)
	if _horror_near <= 0.0:
		return 1.0
	var dip := maxf(_noise.get_noise_1d(_time * horror_flicker_speed * 1.7 + 50.0), 0.0) * 2.0
	return 1.0 - clampf(dip, 0.0, 1.0) * horror_flicker * sqrt(_horror_near)
