extends Trap
## Плита с шипами: игрок наступил — щелчок, через warn_time шипы выскакивают и ранят всех
## на плите (и мобов), держатся active_time и уходят. Мобы плиту не нажимают.

enum Phase { IDLE, ARMED, UP, COOLDOWN }

## Высота шипов внизу (спрятаны под плитой) и наверху, м.
@export var lowered_y: float = -1.48
@export var raised_y: float = -0.35

@export var armed: bool = false:
	set(value):
		armed = value
		if value and is_node_ready():
			_click_sound.play()
@export var raised: bool = false:
	set(value):
		raised = value
		if is_node_ready():
			_animate()

var _phase: Phase = Phase.IDLE
var _timer: float = 0.0
var _tween: Tween

@onready var _spikes: Node3D = %Spikes
@onready var _trigger: Area3D = %Trigger
@onready var _click_sound: AudioStreamPlayer3D = %ClickSound
@onready var _spike_sound: AudioStreamPlayer3D = %SpikeSound


func _ready() -> void:
	_spikes.position.y = raised_y if raised else lowered_y


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_timer -= delta
	match _phase:
		Phase.IDLE:
			if Trap.has_player(_trigger):
				_phase = Phase.ARMED
				_timer = data.warn_time
				armed = true
		Phase.ARMED:
			if _timer <= 0.0:
				_phase = Phase.UP
				_timer = data.active_time
				raised = true
				for body in _trigger.get_overlapping_bodies():
					hurt(body)
		Phase.UP:
			if _timer <= 0.0:
				_phase = Phase.COOLDOWN
				_timer = data.cooldown
				raised = false
				armed = false
		Phase.COOLDOWN:
			if _timer <= 0.0:
				_phase = Phase.IDLE


func _animate() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if raised:
		_spike_sound.play()
		_tween.tween_property(_spikes, "position:y", raised_y, 0.08)
	else:
		_tween.tween_property(_spikes, "position:y", lowered_y, 0.6).set_trans(Tween.TRANS_SINE)
