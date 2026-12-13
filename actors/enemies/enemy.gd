class_name Enemy
extends CharacterBody3D
## Враг ближнего боя (зомби, потом скелет-воин). ИИ считает хост: ищет игрока, идёт по навмешу,
## замахивается, бьёт, держит в клинче. Остальные пиры видят синхронизированные позицию,
## поворот и анимацию (enemy_sync.tres). Числа — в EnemyData, правила — в CombatRules.
## Перед модели — −Z (модель KayKit в префабе повёрнута на 180°).

enum State { SPAWNING, IDLE, CHASE, WINDUP, RECOVER, CLINCH, STUNNED, DEAD }

## Скорость отброса при проигранном клинче гаснет до нуля за это время, с.
const KNOCKBACK_TIME: float = 0.35

@export var data: EnemyData
@export var rules: CombatRules
@export var interpolation_speed: float = 12.0

@export_group("Анимации")
@export var general_library: AnimationLibrary
@export var combat_library: AnimationLibrary
@export var special_library: AnimationLibrary
@export var spawn_animation: StringName = &"special/Skeletons_Spawn_Ground"
@export var idle_animation: StringName = &"special/Skeletons_Idle"
@export var walk_animation: StringName = &"special/Skeletons_Walking"
## Скорость ходьбы, при которой анимация не скользит, м/с.
@export var walk_animation_speed: float = 1.3
@export var attack_animation: StringName = &"combat/Melee_2H_Attack_Chop"
## Момент удара в анимации атаки, с: под него подгоняется замах data.windup.
@export var attack_impact_time: float = 0.8
@export var grab_animation: StringName = &"combat/Melee_Unarmed_Attack_Punch_A"
## Кадр хватки (руки вытянуты), с.
@export var grab_pose_time: float = 0.52
@export var stun_animation: StringName = &"general/Hit_B"
@export var death_animation: StringName = &"special/Skeletons_Death"

@export_group("Внешний вид")
## Материал на все меши модели (перекраска KayKit). Пусто — родной.
@export var skin_material: Material
## Меши модели, которые прячем (часть имени).
@export var hidden_meshes: PackedStringArray = []

# Синхронизируются хостом (enemy_sync.tres).
var sync_position: Vector3
var sync_yaw: float
var anim_state: int = State.SPAWNING:
	set(value):
		if anim_state != value or not _anim_started:
			anim_state = value
			if is_node_ready():
				_apply_animation()

var _state: State = State.SPAWNING
var _timer: float = 0.0
var _stun_time: float = 0.0
var _think_timer: float = 0.0
var _target: Player
var _knockback := Vector3.ZERO
var _knockback_decel: float = 0.0
var _anim_started: bool = false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _flinch: float = 0.0

@onready var _model: Node3D = %Model
@onready var _anim: AnimationPlayer = %AnimationPlayer
@onready var _agent: NavigationAgent3D = %Agent
@onready var _health: HealthComponent = %Health
@onready var _hurtbox: Hurtbox = %Hurtbox
@onready var _voice_sound: AudioStreamPlayer3D = %VoiceSound
@onready var _attack_sound: AudioStreamPlayer3D = %AttackSound
@onready var _hit_sound: AudioStreamPlayer3D = %HitSound
@onready var _pain_sound: AudioStreamPlayer3D = %PainSound
@onready var _death_sound: AudioStreamPlayer3D = %DeathSound

## Пауза между стонами, с (случайная в этих пределах).
@export var groan_interval := Vector2(4.0, 9.0)
var _groan_timer: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	_anim.add_animation_library("general", general_library)
	_anim.add_animation_library("combat", combat_library)
	_anim.add_animation_library("special", special_library)
	for anim_name in [idle_animation, walk_animation]:
		_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_anim.animation_finished.connect(_on_animation_finished)
	_dress_model()
	_health.setup(data.max_hp)
	_health.damaged.connect(_on_damaged)
	if multiplayer.is_server():
		sync_position = global_position
		sync_yaw = rotation.y
	else:
		global_position = sync_position
		rotation.y = sync_yaw
	_agent.max_speed = data.move_speed
	_apply_animation()


func _dress_model() -> void:
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for part in hidden_meshes:
			if part in String(mesh.name):
				mesh.visible = false
		if skin_material:
			mesh.material_override = skin_material


func is_dead() -> bool:
	return _state == State.DEAD


func is_winding_up_at(player: Player) -> bool:
	return _target == player and (_state == State.WINDUP or _state == State.CLINCH)


# --- Хост: удары и клинч ---

## Хост: попадание мечом игрока.
func receive_hit(damage: float, attacker: Node3D) -> void:
	if _state == State.DEAD:
		return
	_health.apply_damage(damage)
	if _health.is_dead():
		_die()
		return
	# Напарник сбил моба с игрока в клинче.
	if _state == State.CLINCH and attacker != _target:
		EnemyCombat.release_clinch(self, _target)
		_stun(rules.guard_break_stun)
	elif _target == null and attacker is Player:
		_target = attacker as Player
		if _state == State.IDLE:
			_set_state(State.CHASE)


## Хост: чем кончился наш удар по игроку.
func on_attack_result(player: Player, result: int) -> void:
	if player == _target and result == PlayerCombat.AttackResult.CLINCH and _state == State.RECOVER:
		_set_state(State.CLINCH)


## Хост: клинч закончился (won — игрок отбросил моба).
func on_clinch_end(player: Player, won: bool) -> void:
	if _state != State.CLINCH or player != _target:
		return
	if won:
		knock_back(player.global_position, rules.clinch_knockback, rules.clinch_stun)
	else:
		_set_state(State.RECOVER)


## Хост: отбросить от точки на distance метров и оглушить на stun секунд.
func knock_back(from: Vector3, distance: float, stun: float) -> void:
	if _state == State.DEAD or _state == State.SPAWNING:
		return
	if _state == State.CLINCH:
		EnemyCombat.release_clinch(self, _target)
	var away := global_position - from
	away.y = 0.0
	var speed := 2.0 * distance / KNOCKBACK_TIME
	_knockback = (away.normalized() if away.length_squared() > 0.001 else global_basis.z) * speed
	_knockback_decel = speed / KNOCKBACK_TIME
	_stun(stun)


# --- Хост: ИИ ---

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_timer += delta
	var move := Vector3.ZERO
	match _state:
		State.SPAWNING:
			if _timer >= _anim_length(spawn_animation):
				_set_state(State.IDLE)
		State.IDLE:
			_think_timer -= delta
			if _think_timer <= 0.0:
				_think_timer = 0.4
				_target = EnemyCombat.find_target(self, data.aggro_range)
				if _target:
					_set_state(State.CHASE)
		State.CHASE:
			move = _chase(delta)
		State.WINDUP:
			if _target_valid():
				_turn_towards(_target.global_position, delta * 0.4)
			if _timer >= data.windup:
				# Фаза до удара: ответ игрока (клинч) может прийти сразу же, в этом вызове.
				_set_state(State.RECOVER)
				# Игрока в клинче с другим мобом не добиваем: замах уходит в пустоту.
				if _target_valid() and _target.get_combat().state != PlayerCombat.State.CLINCH \
						and EnemyCombat.can_hit(self, _target, data.hit_range, data.hit_angle, -global_basis.z):
					EnemyCombat.attack(self, _target, data)
		State.RECOVER:
			if _timer >= data.recovery:
				_set_state(State.CHASE if _target_valid() else State.IDLE)
		State.CLINCH:
			move = _hold_clinch(delta)
		State.STUNNED:
			if _timer >= _stun_time:
				_set_state(State.CHASE if _target_valid() else State.IDLE)
		State.DEAD:
			if _timer >= data.corpse_time:
				queue_free()
	if _knockback.length_squared() > 0.0001:
		move += _knockback
		_knockback = _knockback.move_toward(Vector3.ZERO, _knockback_decel * delta)
	velocity.x = move.x
	velocity.z = move.z
	velocity.y = velocity.y - _gravity * delta if not is_on_floor() else -0.5
	move_and_slide()
	sync_position = global_position
	sync_yaw = rotation.y


func _chase(delta: float) -> Vector3:
	if not _target_valid() or global_position.distance_to(_target.global_position) > data.lose_range:
		_target = null
		_set_state(State.IDLE)
		return Vector3.ZERO
	var dist := global_position.distance_to(_target.global_position)
	if dist <= data.attack_range:
		# Вплотную: ждём очереди на удар, топчась у цели.
		_turn_towards(_target.global_position, delta)
		if _angle_to(_target.global_position) < 40.0 and EnemyCombat.can_engage(self, _target):
			_set_state(State.WINDUP)
		return Vector3.ZERO
	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = 0.3
		_agent.target_position = _target.global_position
	var next := _agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001 or _agent.is_navigation_finished():
		dir = _target.global_position - global_position
		dir.y = 0.0
	dir = dir.normalized()
	_turn_towards(global_position + dir, delta)
	# Идёт туда, куда смотрит: разворачивается, а не скользит боком.
	var facing := -global_basis.z
	return facing * data.move_speed * clampf(facing.dot(dir), 0.0, 1.0)


func _hold_clinch(delta: float) -> Vector3:
	if not _target_valid() or _timer >= data.clinch_timeout:
		EnemyCombat.release_clinch(self, _target)
		_set_state(State.RECOVER)
		return Vector3.ZERO
	_turn_towards(_target.global_position, delta * 3.0)
	var to := _target.global_position - global_position
	to.y = 0.0
	# Держится вплотную к игроку.
	return to.normalized() * clampf((to.length() - 1.15) * 4.0, -2.0, 2.0)


func _stun(seconds: float) -> void:
	_stun_time = seconds
	_set_state(State.STUNNED)


func _die() -> void:
	if _state == State.CLINCH:
		EnemyCombat.release_clinch(self, _target)
	_set_state(State.DEAD)


func _set_state(state: State) -> void:
	_state = state
	_timer = 0.0
	anim_state = state


func _target_valid() -> bool:
	return is_instance_valid(_target) and _target.is_alive()


func _turn_towards(point: Vector3, delta: float) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length_squared() < 0.0001:
		return
	var yaw := atan2(-to.x, -to.z)
	rotation.y = rotate_toward(rotation.y, yaw, data.turn_speed * delta)


func _angle_to(point: Vector3) -> float:
	var to := point - global_position
	to.y = 0.0
	return rad_to_deg((-global_basis.z).angle_to(to.normalized()))


# --- Все пиры: картинка ---

func _process(delta: float) -> void:
	if not multiplayer.is_server():
		var weight := 1.0 - exp(-interpolation_speed * delta)
		global_position = global_position.lerp(sync_position, weight)
		rotation.y = lerp_angle(rotation.y, sync_yaw, weight)
	# Вздрагивание от удара и дрожь в клинче.
	_flinch = move_toward(_flinch, 0.0, delta * 2.5)
	var shake := sin(Time.get_ticks_msec() * 0.05) * 0.03 if anim_state == State.CLINCH else 0.0
	_model.rotation.x = -_flinch * 0.35
	_model.rotation.z = shake
	# Стоны — у каждого пира свои, синхронизировать их незачем.
	if anim_state != State.DEAD and anim_state != State.SPAWNING:
		_groan_timer -= delta
		if _groan_timer <= 0.0:
			_groan_timer = randf_range(groan_interval.x, groan_interval.y)
			if not _attack_sound.playing:
				_voice_sound.play()


func _on_damaged(_amount: float) -> void:
	_flinch = 1.0
	_hit_sound.play()
	if _health.hp > 0.0 and randf() < 0.5:
		_voice_sound.stop()
		_pain_sound.play()


func _apply_animation() -> void:
	_anim_started = true
	match anim_state:
		State.SPAWNING:
			_anim.play(spawn_animation)
		State.IDLE:
			_anim.play(idle_animation, 0.3)
		State.CHASE:
			_anim.play(walk_animation, 0.3, data.move_speed / walk_animation_speed)
		State.WINDUP:
			_anim.play(attack_animation, 0.15, attack_impact_time / data.windup)
			_voice_sound.stop()
			_attack_sound.play()
		State.CLINCH:
			_anim.play(grab_animation, 0.1)
			_anim.seek(grab_pose_time, true)
			_anim.pause()
		State.STUNNED:
			_anim.play(stun_animation, 0.1)
		State.DEAD:
			_anim.play(death_animation, 0.15)
			_voice_sound.stop()
			_death_sound.play()
			collision_layer = 0
			_hurtbox.monitorable = false


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == attack_animation or anim_name == stun_animation:
		if anim_state != State.CLINCH and anim_state != State.DEAD:
			_anim.play(idle_animation, 0.3)


func _anim_length(anim_name: StringName) -> float:
	return _anim.get_animation(anim_name).length if _anim.has_animation(anim_name) else 0.0
