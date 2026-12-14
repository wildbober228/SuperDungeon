extends Trap
## Проваливающийся пол над погребами: игрок наступил — треск, через warn_time плиты рушатся вниз,
## стоящих на них ранят обломки (и мобов), а сами они падают этажом ниже. Через active_time
## пол снова целый, ещё cooldown не срабатывает. Мобы плиту не нажимают.
## Под плитой — свой кусок потолка погреба: он рушится вместе с ней.

enum Phase { IDLE, CRACKING, OPEN, COOLDOWN }

## Насколько обломки падают вниз и за сколько, м и с.
@export var fall_depth: float = 2.9
@export var fall_time: float = 0.55

@export var cracking: bool = false:
	set(value):
		cracking = value
		if value and is_node_ready():
			_crack_sound.play()
@export var collapsed: bool = false:
	set(value):
		var was := collapsed
		collapsed = value
		if is_node_ready() and was != value:
			_apply()

var _phase: Phase = Phase.IDLE
var _timer: float = 0.0
var _tween: Tween

@onready var _shape: CollisionShape3D = %Shape
@onready var _debris: Node3D = %Debris
@onready var _trigger: Area3D = %Trigger
@onready var _crack_sound: AudioStreamPlayer3D = %CrackSound
@onready var _collapse_sound: AudioStreamPlayer3D = %CollapseSound


func _ready() -> void:
	_shape.disabled = collapsed
	_debris.visible = not collapsed


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_timer -= delta
	match _phase:
		Phase.IDLE:
			if Trap.has_player(_trigger):
				_phase = Phase.CRACKING
				_timer = data.warn_time
				cracking = true
		Phase.CRACKING:
			if _timer <= 0.0:
				_phase = Phase.OPEN
				_timer = data.active_time
				for body in _trigger.get_overlapping_bodies():
					hurt(body)
				collapsed = true
		Phase.OPEN:
			if _timer <= 0.0:
				_phase = Phase.COOLDOWN
				_timer = data.cooldown
				collapsed = false
				cracking = false
		Phase.COOLDOWN:
			if _timer <= 0.0:
				_phase = Phase.IDLE


## У всех пиров: опора исчезает сразу (тела игроков считают их владельцы), обломки летят вниз.
func _apply() -> void:
	if _tween:
		_tween.kill()
	_shape.set_deferred("disabled", collapsed)
	if collapsed:
		_collapse_sound.play()
		_tween = create_tween().set_parallel()
		_tween.tween_property(_debris, "position:y", -fall_depth, fall_time) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(_debris, "rotation", Vector3(0.35, 0.0, -0.25), fall_time)
		_tween.chain().tween_callback(func() -> void: _debris.visible = false)
	else:
		_debris.position = Vector3.ZERO
		_debris.rotation = Vector3.ZERO
		_debris.visible = true
