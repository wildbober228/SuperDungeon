class_name CameraMotion
extends Camera3D
## Тяжёлая походка от первого лица: на каждом шаге камера резко проседает (нога бьёт в пол),
## качается с ноги на ногу и пружинит вниз при приземлении. Работает только у владельца.

signal footstep

## Длина шага, м: частота шагов = скорость / длина шага.
@export var step_length: float = 1.05
## Просадка камеры в момент шага на скорости шага, м.
@export var bob_height: float = 0.05
## Насколько сильнее трясёт на бегу (предел множителя от скорости).
@export var bob_max_scale: float = 1.7
## Смещение с ноги на ногу, м.
@export var sway_width: float = 0.018
## Крен с ноги на ногу, градусы.
@export var roll_degrees: float = 0.8
## Крен при движении вбок, градусы на скорость шага.
@export var strafe_roll_degrees: float = 1.2

@export_group("Приземление")
## Скорость просадки на 1 м/с скорости падения.
@export var land_impulse: float = 0.3
@export var land_max_impulse: float = 2.0
## Пружина возврата после приземления.
@export var land_stiffness: float = 110.0
@export var land_damping: float = 15.0
## Кивок вниз на 1 м просадки, рад.
@export var land_pitch: float = 0.6

@export_group("Тряска")
## Как быстро гаснет тряска, доля в секунду.
@export var shake_decay: float = 2.2
@export var shake_max_degrees: float = 2.5
@export var shake_max_offset: float = 0.025

@export_group("Удар")
## Поворот камеры на замахе (в сторону замаха и вверх) и на проходе клинка (за клинком и вниз), градусы.
@export var swing_windup_degrees := Vector3(1.0, 1.5, 0.0)
@export var swing_strike_degrees := Vector3(-2.2, 2.6, 1.8)

@export_group("Смерть")
## Камера падает к полу на столько метров и заваливается набок.
@export var dead_drop: float = 1.35
@export var dead_roll_degrees: float = 75.0

## Фаза шагов: один шаг — PI. Её же берёт вьюмодель.
var step_phase: float = 0.0

var _weight: float = 0.0
var _strafe_roll: float = 0.0
var _land_offset: float = 0.0
var _land_velocity: float = 0.0
var _trauma: float = 0.0
var _shake_time: float = 0.0
var _dead: bool = false
var _dead_weight: float = 0.0
var _swing_rot := Vector3.ZERO
var _swing_time: float = -1.0
var _swing_side: float = 1.0
var _swing_hit_start: float = 0.26
var _swing_hit_end: float = 0.42


## Вызывает игрок каждый физический кадр. local_velocity — скорость в осях игрока.
func update_motion(local_velocity: Vector3, on_floor: bool, walk_speed: float, delta: float) -> void:
	var speed := Vector2(local_velocity.x, local_velocity.z).length()
	var moving := on_floor and speed > 0.3
	var target_weight := clampf(speed / walk_speed, 0.0, bob_max_scale) if moving else 0.0
	_weight = lerpf(_weight, target_weight, 1.0 - exp(-8.0 * delta))
	if moving:
		var previous := step_phase
		step_phase += speed / step_length * PI * delta
		if floorf(step_phase / PI) != floorf(previous / PI):
			footstep.emit()
	# |sin| даёт острый низ в момент касания: шаг «бьёт», а не плывёт.
	var dip := -bob_height * (1.0 - absf(sin(step_phase))) * _weight
	var side := sway_width * cos(step_phase) * _weight
	var roll := deg_to_rad(roll_degrees) * cos(step_phase) * _weight
	var target_strafe := -deg_to_rad(strafe_roll_degrees) * clampf(local_velocity.x / walk_speed, -1.5, 1.5)
	_strafe_roll = lerpf(_strafe_roll, target_strafe if on_floor else 0.0, 1.0 - exp(-6.0 * delta))
	# Пружина приземления.
	_land_velocity += (-land_stiffness * _land_offset - land_damping * _land_velocity) * delta
	_land_offset += _land_velocity * delta
	# Тряска: квадрат «травмы», чтобы слабые удары почти не трясли.
	_trauma = maxf(_trauma - shake_decay * delta, 0.0)
	_shake_time += delta * 30.0
	var s := _trauma * _trauma
	var shake_rot := Vector3(sin(_shake_time * 1.13), sin(_shake_time * 0.87 + 1.7), sin(_shake_time * 1.31 + 3.1)) * deg_to_rad(shake_max_degrees) * s
	var shake_pos := Vector3(sin(_shake_time * 0.97 + 0.5), sin(_shake_time * 1.21 + 2.3), 0.0) * shake_max_offset * s
	_dead_weight = lerpf(_dead_weight, 1.0 if _dead else 0.0, 1.0 - exp(-(4.0 if _dead else 12.0) * delta))
	var dead_pos := Vector3(0.0, -dead_drop * _dead_weight, 0.0)
	var dead_rot := Vector3(0.0, 0.0, deg_to_rad(dead_roll_degrees) * _dead_weight)
	_update_swing(delta)
	position = Vector3(side, dip + _land_offset, 0.0) + shake_pos + dead_pos
	rotation = Vector3(_land_offset * land_pitch, 0.0, roll + _strafe_roll) + shake_rot + dead_rot + _swing_rot


## Удар о землю: fall_speed — скорость падения в момент касания, м/с.
func land(fall_speed: float) -> void:
	_land_velocity -= minf(fall_speed * land_impulse, land_max_impulse)
	footstep.emit()


## Тряска от удара: amount 0…1 добавляется к текущей.
func shake(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


func set_dead(dead: bool) -> void:
	_dead = dead


## Удар: side = 1 — замах справа (рубит налево), −1 — замах слева. Только картинка, прицел не двигается.
func play_swing(side: float, hit_start: float, hit_end: float) -> void:
	_swing_side = side
	_swing_hit_start = hit_start
	_swing_hit_end = hit_end
	_swing_time = 0.0


## Удар прерван (блок): камера возвращается.
func cancel_swing() -> void:
	_swing_time = -1.0


func _update_swing(delta: float) -> void:
	var target := Vector3.ZERO
	var speed := 8.0
	if _swing_time >= 0.0:
		_swing_time += delta
		var deg := Vector3.ZERO
		if _swing_time < _swing_hit_start:
			deg = Vector3(swing_windup_degrees.x, -swing_windup_degrees.y * _swing_side, 0.0)
			speed = 6.0
		elif _swing_time < _swing_hit_end + 0.05:
			deg = Vector3(swing_strike_degrees.x, swing_strike_degrees.y * _swing_side, swing_strike_degrees.z * _swing_side)
			speed = 18.0
		else:
			_swing_time = -1.0
		target = deg * (PI / 180.0)
	_swing_rot = _swing_rot.lerp(target, 1.0 - exp(-speed * delta))
