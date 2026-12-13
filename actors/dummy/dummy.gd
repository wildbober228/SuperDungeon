class_name TrainingDummy
extends StaticBody3D
## Тренировочный манекен. Показывает урон и качается от ударов.
## Если attack_interval > 0 — это квинтана: раз в attack_interval секунд разворачивает брус
## и бьёт ближайшего игрока (на ней проверяем блок и клинч). Решает хост; брус синхронизируется
## через arm_yaw, удары и качание — RPC.

enum Phase { IDLE, WINDUP, STRIKE, RECOVER, CLINCH, STUNNED }

## Урон, сила клинча и тайминги замаха.
@export var data: EnemyData
@export var rules: CombatRules
@export var attack_interval: float = 0.0
@export var damage_number_scene: PackedScene
## Угол бруса, рад (0 — вперёд, по +Z манекена). Пишет хост, синхронизирует DummySync.
@export var arm_yaw: float = 0.0

var _phase: Phase = Phase.IDLE
var _timer: float = 0.0
var _target: Player
var _aim: float = 0.0
var _wobble := Vector2.ZERO
var _wobble_velocity := Vector2.ZERO
var _visual_yaw: float = 0.0

@onready var _body_pivot: Node3D = %BodyPivot
@onready var _arm_pivot: Node3D = %ArmPivot
@onready var _number_point: Node3D = %NumberPoint
@onready var _hit_sound: AudioStreamPlayer3D = %HitSound
@onready var _swing_sound: AudioStreamPlayer3D = %SwingSound


func _ready() -> void:
	_arm_pivot.visible = attack_interval > 0.0


## Хост: попадание мечом.
func receive_hit(damage: float, attacker: Node3D) -> void:
	_show_hit.rpc(damage, attacker.global_position)
	# Напарник сбил квинтану, пока она держит другого игрока в клинче.
	if _phase == Phase.CLINCH and attacker != _target:
		EnemyCombat.release_clinch(self, _target)
		_set_phase(Phase.STUNNED)


@rpc("authority", "call_local", "reliable")
func _show_hit(damage: float, from: Vector3) -> void:
	var away := global_position - from
	away.y = 0.0
	away = (away.normalized() if away.length_squared() > 0.001 else Vector3.FORWARD) * global_basis
	_wobble_velocity += Vector2(away.z, -away.x) * 4.0
	_hit_sound.play()
	if damage_number_scene:
		var number := damage_number_scene.instantiate() as Label3D
		number.text = str(roundi(damage))
		number.position = _number_point.position + Vector3(randf_range(-0.2, 0.2), 0.0, randf_range(-0.2, 0.2))
		add_child(number)


## Хост: чем кончился удар бруса.
func on_attack_result(player: Player, result: int) -> void:
	if player != _target:
		return
	if result == PlayerCombat.AttackResult.CLINCH:
		_set_phase(Phase.CLINCH)


## Хост: клинч закончился (won — игрок отбросил квинтану).
func on_clinch_end(player: Player, won: bool) -> void:
	if player != _target or _phase != Phase.CLINCH:
		return
	_set_phase(Phase.STUNNED if won else Phase.RECOVER)


func _physics_process(delta: float) -> void:
	_update_visuals(delta)
	if attack_interval <= 0.0 or not multiplayer.is_server():
		return
	_timer += delta
	match _phase:
		Phase.IDLE:
			arm_yaw = lerp_angle(arm_yaw, sin(Time.get_ticks_msec() * 0.0007) * 0.3, delta * 2.0)
			if _timer >= attack_interval:
				_target = EnemyCombat.find_target(self, data.hit_range + 1.0)
				if _target:
					_aim = _yaw_to(_target)
					_set_phase(Phase.WINDUP)
				else:
					_timer = 0.0
		Phase.WINDUP:
			# Брус заводится назад — видимый замах.
			arm_yaw = lerp_angle(arm_yaw, _aim + deg_to_rad(110.0), delta * 6.0)
			if _timer >= data.windup:
				_set_phase(Phase.STRIKE)
				_play_swing.rpc()
		Phase.STRIKE:
			arm_yaw = lerp_angle(arm_yaw, _aim - deg_to_rad(25.0), delta * 22.0)
			if _timer >= 0.12:
				# Фаза до удара: ответ игрока (клинч) может прийти сразу же, в этом вызове.
				_set_phase(Phase.RECOVER)
				if is_instance_valid(_target) and _target.is_alive() \
						and global_position.distance_to(_target.global_position) <= data.hit_range:
					EnemyCombat.attack(self, _target, data)
		Phase.RECOVER:
			if _timer >= data.recovery:
				_set_phase(Phase.IDLE)
		Phase.CLINCH:
			# Брус давит на блок и подрагивает.
			arm_yaw = _aim + sin(_timer * 40.0) * 0.04
			if _timer >= data.clinch_timeout or not is_instance_valid(_target):
				EnemyCombat.release_clinch(self, _target)
				_set_phase(Phase.RECOVER)
		Phase.STUNNED:
			arm_yaw += delta * 9.0 * maxf(0.0, 1.0 - _timer / rules.clinch_stun)
			if _timer >= rules.clinch_stun:
				_set_phase(Phase.IDLE)


@rpc("authority", "call_local", "unreliable")
func _play_swing() -> void:
	_swing_sound.play()


func _set_phase(phase: Phase) -> void:
	_phase = phase
	_timer = 0.0


func _yaw_to(player: Node3D) -> float:
	var local := to_local(player.global_position)
	return atan2(local.x, local.z)


func _update_visuals(delta: float) -> void:
	# Пружина качания торса.
	_wobble_velocity += (-_wobble * 60.0 - _wobble_velocity * 5.0) * delta
	_wobble += _wobble_velocity * delta
	_body_pivot.rotation = Vector3(_wobble.x * 0.15, 0.0, _wobble.y * 0.15)
	_visual_yaw = lerp_angle(_visual_yaw, arm_yaw, 1.0 - exp(-25.0 * delta))
	_arm_pivot.rotation.y = _visual_yaw
