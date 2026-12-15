extends Trap
## Маятник с топором вдоль прохода (качается вокруг оси X узла). Качается всегда: у каждого пира сам, хост раз в пару
## секунд присылает своё время качания. Ранит игроков и мобов на лезвии, пока оно быстро
## идёт через низ (каждого — раз за проход).

## Лезвие опасно, пока скорость качания выше этой доли от максимальной.
@export var lethal_speed: float = 0.6
@export var sync_interval: float = 2.0
## Сдвиг фазы: соседние маятники не в такт.
@export var phase_offset: float = 0.0

var _time: float = 0.0
var _sync_timer: float = 0.0
var _last_hit: Dictionary[Node, float] = {}
var _last_side: float = 0.0

@onready var _pivot: Node3D = %Pivot
@onready var _blade: Area3D = %Blade
@onready var _swing_sound: AudioStreamPlayer3D = %SwingSound


func _ready() -> void:
	_time = phase_offset * data.period


func _physics_process(delta: float) -> void:
	_time += delta
	var phase := TAU * _time / data.period
	var side := sin(phase)
	_pivot.rotation.x = deg_to_rad(data.amplitude) * side
	# Свист — когда лезвие проходит низ.
	if signf(side) != signf(_last_side):
		var camera := get_viewport().get_camera_3d()
		if camera and camera.global_position.distance_to(_swing_sound.global_position) < _swing_sound.max_distance:
			_swing_sound.play()
	_last_side = side
	if not multiplayer.is_server():
		return
	_sync_timer -= delta
	if _sync_timer <= 0.0:
		_sync_timer = sync_interval
		_sync_time.rpc(_time)
	if absf(cos(phase)) < lethal_speed:
		return
	for body in _blade.get_overlapping_bodies():
		if _time - _last_hit.get(body, -10.0) > data.period * 0.4:
			_last_hit[body] = _time
			hurt(body)


@rpc("authority", "call_remote", "unreliable")
func _sync_time(host_time: float) -> void:
	_time = host_time + Net.get_ping_ms() * 0.0005
