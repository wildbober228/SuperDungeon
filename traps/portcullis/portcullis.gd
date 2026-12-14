extends Trap
## Падающая решётка: игрок вошёл в зону за ней — решётка обрушивается, ранит стоящих под ней,
## держит проход закрытым active_time и медленно поднимается. Отрезает отставших от группы.

enum Phase { OPEN, ARMED, CLOSED, COOLDOWN }

## Высота решётки поднятой и опущенной, м.
@export var open_y: float = 2.35
@export var closed_y: float = 0.0
@export var fall_time: float = 0.3
@export var rise_time: float = 2.5

@export var closed: bool = false:
	set(value):
		closed = value
		if is_node_ready():
			_animate()

var _phase: Phase = Phase.OPEN
var _timer: float = 0.0
var _tween: Tween

@onready var _gate: Node3D = %Gate
@onready var _trigger: Area3D = %Trigger
@onready var _crush: Area3D = %Crush
@onready var _fall_sound: AudioStreamPlayer3D = %FallSound
@onready var _slam_sound: AudioStreamPlayer3D = %SlamSound
@onready var _rise_sound: AudioStreamPlayer3D = %RiseSound


func _ready() -> void:
	_gate.position.y = closed_y if closed else open_y


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_timer -= delta
	match _phase:
		Phase.OPEN:
			if Trap.has_player(_trigger):
				_phase = Phase.ARMED
				_timer = data.warn_time
		Phase.ARMED:
			if _timer <= 0.0:
				_phase = Phase.CLOSED
				_timer = data.active_time + fall_time
				closed = true
				_crush_after_fall.call_deferred()
		Phase.CLOSED:
			if _timer <= 0.0:
				_phase = Phase.COOLDOWN
				_timer = data.cooldown + rise_time
				closed = false
		Phase.COOLDOWN:
			if _timer <= 0.0:
				_phase = Phase.OPEN


func _crush_after_fall() -> void:
	await get_tree().create_timer(fall_time * 0.8).timeout
	for body in _crush.get_overlapping_bodies():
		hurt(body)


func _animate() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if closed:
		_fall_sound.play()
		_tween.tween_property(_gate, "position:y", closed_y, fall_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_callback(_slam_sound.play)
	else:
		_rise_sound.play()
		_tween.tween_property(_gate, "position:y", open_y, rise_time).set_trans(Tween.TRANS_SINE)
