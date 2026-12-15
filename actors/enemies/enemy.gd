class_name Enemy
extends CharacterBody3D
## Враг ближнего боя (зомби, скелет-воин); стрелки (лучник, маг) — RangedEnemy поверх него.
## ИИ считает хост: ищет игрока, идёт по навмешу, замахивается, бьёт, держит в клинче,
## воин иногда поднимает щит. Остальные пиры видят синхронизированные позицию,
## поворот и анимацию (enemy_sync.tres). Числа — в EnemyData, правила — в CombatRules.
## Перед модели — −Z (модель KayKit в префабе повёрнута на 180°).

## Удар игрока пришёлся в щит (у всех пиров).
signal hit_blocked

## Новые состояния — только в конец: anim_state уходит по сети числом.
enum State { SPAWNING, IDLE, CHASE, WINDUP, RECOVER, CLINCH, STUNNED, DEAD, BLOCK, RETREAT, HOLD }

## Скорость отброса при проигранном клинче гаснет до нуля за это время, с.
const KNOCKBACK_TIME: float = 0.35

@export var data: EnemyData
@export var rules: CombatRules
@export var interpolation_speed: float = 12.0

@export_group("Анимации")
@export var general_library: AnimationLibrary
@export var combat_library: AnimationLibrary
@export var special_library: AnimationLibrary
## Бег (Rig_Medium_MovementBasic) — для быстрых скелетов. Можно пусто.
@export var movement_library: AnimationLibrary
## Лук и магия (Rig_Medium_CombatRanged). Можно пусто.
@export var ranged_library: AnimationLibrary
@export var spawn_animation: StringName = &"special/Skeletons_Spawn_Ground"
@export var idle_animation: StringName = &"special/Skeletons_Idle"
@export var walk_animation: StringName = &"special/Skeletons_Walking"
## Скорость ходьбы, при которой анимация не скользит, м/с.
@export var walk_animation_speed: float = 1.3
@export var attack_animation: StringName = &"combat/Melee_2H_Attack_Chop"
## Момент удара в анимации атаки, с: под него подгоняется замах data.windup.
@export var attack_impact_time: float = 0.8
## Анимация сразу после удара (выстрел, бросок заклинания). Пусто — доигрывается атака.
@export var release_animation: StringName = &""
@export var grab_animation: StringName = &"combat/Melee_Unarmed_Attack_Punch_A"
## Кадр хватки (руки вытянуты), с.
@export var grab_pose_time: float = 0.52
@export var stun_animation: StringName = &"general/Hit_B"
@export var death_animation: StringName = &"special/Skeletons_Death"
@export var block_animation: StringName = &"combat/Melee_Blocking"
@export var block_hit_animation: StringName = &"combat/Melee_Block_Hit"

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
var _flinch_left := 0.0
var _flinch_strength := 0.0
## Время в текущей анимации-состоянии у каждого пира (для свечения мага и т. п.).
var _anim_time: float = 0.0
var _block_ready_in: float = 0.0
var _seen_swing: int = -1
## Сколько секунд назад цель начала текущий удар (как увидел хост) и решал ли моб уже, блокировать ли его.
var _swing_age: float = 0.0
var _swing_rolled: bool = true

@onready var _model: Node3D = %Model
## Кровь, раны, пятна от ударов (компонент HitFx; у манекена его нет).
@onready var _hit_fx: HitFx = get_node_or_null("HitFx")
@onready var _anim: AnimationPlayer = %AnimationPlayer
@onready var _agent: NavigationAgent3D = %Agent
@onready var _health: HealthComponent = %Health
@onready var _hurtbox: Hurtbox = %Hurtbox
@onready var _voice_sound: AudioStreamPlayer3D = %VoiceSound
@onready var _attack_sound: AudioStreamPlayer3D = %AttackSound
@onready var _hit_sound: AudioStreamPlayer3D = %HitSound
@onready var _pain_sound: AudioStreamPlayer3D = %PainSound
@onready var _death_sound: AudioStreamPlayer3D = %DeathSound
## Звон щита — только у тех, кто блокирует.
@onready var _block_sound: AudioStreamPlayer3D = get_node_or_null("%BlockSound")

## Пауза между стонами, с (случайная в этих пределах).
@export var groan_interval := Vector2(4.0, 9.0)
var _groan_timer: float = 0.0
## Хост не думает за моба, если ни одного игрока ближе этого, м (экономия на большом мире).
@export var sleep_range: float = 45.0
var _asleep: bool = false
var _sleep_check: float = 0.0
## Дальше этого от своей камеры моба не рисуем и не анимируем, м: в тумане его всё равно не видно.
## Каждый пир решает сам. Логика хоста от этого не зависит (смерть и сон — по таймерам).
@export var draw_distance: float = 50.0
var _far_check: float = 0.0
## Моб из волны захвата флага: сразу идёт на ближайшего игрока не дальше этого (стены не мешают).
## 0 — обычный поиск цели по виду и aggro_range.
var hunt_range: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	for pair in [["general", general_library], ["combat", combat_library], ["special", special_library],
			["movement", movement_library], ["ranged", ranged_library]]:
		if pair[1] != null:
			_anim.add_animation_library(pair[0], pair[1])
	for anim_name in [idle_animation, walk_animation, block_animation]:
		if _anim.has_animation(anim_name):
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
		# Слой тел: на него ложатся раны от ударов (HitFx).
		mesh.layers |= HitFx.BODY_LAYER
		for part in hidden_meshes:
			if part in String(mesh.name):
				mesh.visible = false
		if skin_material:
			mesh.material_override = skin_material


## Закрывается ли щитом от удара с этой стороны (у всех пиров, по anim_state): тогда крови нет.
func is_shielding_from(point: Vector3) -> bool:
	return anim_state == State.BLOCK and _angle_to(point) <= data.block_angle * 0.5


func is_dead() -> bool:
	return _state == State.DEAD


## Занимает ли этот моб место в очереди ударов по игроку (EnemyCombat.can_engage).
func is_winding_up_at(player: Player) -> bool:
	return _target == player and (_state == State.WINDUP or _state == State.CLINCH)


# --- Хост: удары и клинч ---

## Хост: попадание мечом игрока.
func receive_hit(damage: float, attacker: Node3D) -> void:
	if _state == State.DEAD:
		return
	# Щит спереди гасит удар целиком; сбоку и сзади — проходит.
	if _state == State.BLOCK and attacker != null and _angle_to(attacker.global_position) <= data.block_angle * 0.5:
		_play_block_hit.rpc()
		return
	_health.apply_damage(damage)
	if _health.is_dead():
		_die()
		if attacker is Player:
			GameState.add_xp(data.xp_reward)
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
	_sleep_check -= delta
	if _sleep_check <= 0.0:
		_sleep_check = 0.5
		_asleep = _state != State.DEAD and _state != State.SPAWNING and not _player_within(sleep_range)
	if _asleep:
		return
	_timer += delta
	_block_ready_in -= delta
	_watch_swing(delta)
	var move := Vector3.ZERO
	match _state:
		State.SPAWNING:
			if _timer >= _anim_length(spawn_animation):
				_set_state(State.IDLE)
		State.IDLE:
			_think_timer -= delta
			if _think_timer <= 0.0:
				_think_timer = 0.4
				_target = EnemyCombat.find_target(self, hunt_range, false) if hunt_range > 0.0 \
					else EnemyCombat.find_target(self, data.aggro_range)
				if _target:
					_set_state(State.CHASE)
		State.CHASE, State.RETREAT, State.HOLD:
			move = _chase(delta)
			if _state == State.CHASE:
				_consider_block()
		State.WINDUP:
			_update_windup(delta)
		State.RECOVER:
			if _timer >= data.recovery:
				_set_state(State.CHASE if _target_valid() else State.IDLE)
			else:
				_consider_block()
		State.CLINCH:
			move = _hold_clinch(delta)
		State.STUNNED:
			if _timer >= _stun_time:
				_set_state(State.CHASE if _target_valid() else State.IDLE)
		State.BLOCK:
			if _target_valid():
				_turn_towards(_target.global_position, delta * 2.0)
			if _timer >= data.block_time:
				_block_ready_in = data.block_cooldown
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


## Ход в погоне. Возвращает скорость по горизонтали.
func _chase(delta: float) -> Vector3:
	if not _keep_target():
		return Vector3.ZERO
	var dist := global_position.distance_to(_target.global_position)
	if dist <= data.attack_range:
		# Вплотную: ждём очереди на удар, топчась у цели.
		_turn_towards(_target.global_position, delta)
		if _angle_to(_target.global_position) < 40.0 and EnemyCombat.can_engage(self, _target):
			_set_state(State.WINDUP)
		return Vector3.ZERO
	return _navigate_to(_target.global_position, delta)


## Цель жива и не убежала; иначе моб забывает её и стоит.
func _keep_target() -> bool:
	if _target_valid() and global_position.distance_to(_target.global_position) <= maxf(data.lose_range, hunt_range):
		return true
	_target = null
	_set_state(State.IDLE)
	return false


## Шаг по навмешу к точке: моб разворачивается и идёт, куда смотрит, а не скользит боком.
func _navigate_to(point: Vector3, delta: float) -> Vector3:
	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = 0.3
		_agent.target_position = point
	var next := _agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001 or _agent.is_navigation_finished():
		dir = point - global_position
		dir.y = 0.0
	dir = dir.normalized()
	_turn_towards(global_position + dir, delta)
	var facing := -global_basis.z
	return facing * data.move_speed * clampf(facing.dot(dir), 0.0, 1.0)


## Замах: по его окончании удар (стрелки переопределяют — выстрел).
func _update_windup(delta: float) -> void:
	if _target_valid():
		_turn_towards(_target.global_position, delta * 0.4)
	if _timer >= data.windup:
		# Фаза до удара: ответ игрока (клинч) может прийти сразу же, в этом вызове.
		_set_state(State.RECOVER)
		# Игрока в клинче с другим мобом не добиваем: замах уходит в пустоту.
		if _target_valid() and _target.get_combat().state != PlayerCombat.State.CLINCH \
				and EnemyCombat.can_hit(self, _target, data.hit_range, data.hit_angle, -global_basis.z):
			EnemyCombat.attack(self, _target, data)


## Следим за ударами цели: новый удар — новый номер swing_count.
func _watch_swing(delta: float) -> void:
	if data.block_chance <= 0.0 or not _target_valid():
		return
	var combat := _target.get_combat()
	if combat.swing_count != _seen_swing:
		_seen_swing = combat.swing_count
		_swing_age = 0.0
		_swing_rolled = combat.state != PlayerCombat.State.ATTACK
	else:
		_swing_age += delta


## Воин видит, что цель рядом только что начала удар, и иногда поднимает щит (раз на удар).
## Решает в погоне и в восстановлении после своего удара; поздно (удар уже идёт) — не решает.
func _consider_block() -> void:
	if _swing_rolled or _swing_age > 0.15 or _block_ready_in > 0.0 or not _target_valid():
		return
	_swing_rolled = true
	if global_position.distance_to(_target.global_position) > data.block_react_range:
		return
	if randf() < data.block_chance:
		_set_state(State.BLOCK)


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


func _player_within(distance: float) -> bool:
	for node in get_tree().get_nodes_in_group("players"):
		if (node as Node3D).global_position.distance_to(global_position) <= distance:
			return true
	return false


func _stun(seconds: float) -> void:
	_stun_time = seconds
	_set_state(State.STUNNED)


func _die() -> void:
	if has_meta("spawn_key"):
		GameState.defeated[get_meta("spawn_key")] = true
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
	_anim_time += delta
	_update_far(delta)
	if not multiplayer.is_server():
		var weight := 1.0 - exp(-interpolation_speed * delta)
		global_position = global_position.lerp(sync_position, weight)
		rotation.y = lerp_angle(rotation.y, sync_yaw, weight)
	# Вздрагивание от удара и дрожь в клинче.
	if _flinch_left > 0.0:
		_flinch_left = maxf(0.0, _flinch_left - delta)
		var t := 1.0 - _flinch_left / 0.32
		var rise := sin(minf(t * 3.0, 0.5) * PI)
		_model.rotation.x = -_flinch_strength * rise * (1.0 - smoothstep(0.17, 1.0, t))
	var shake := sin(Time.get_ticks_msec() * 0.05) * 0.03 if anim_state == State.CLINCH else 0.0
	_model.rotation.z = shake
	# Стоны — у каждого пира свои, синхронизировать их незачем.
	if anim_state != State.DEAD and anim_state != State.SPAWNING:
		_groan_timer -= delta
		if _groan_timer <= 0.0:
			_groan_timer = randf_range(groan_interval.x, groan_interval.y)
			if not _attack_sound.playing:
				_voice_sound.play()


## Далёкий моб: прячем модель и останавливаем анимацию (рисовка и скиннинг — самое дорогое в кадре).
func _update_far(delta: float) -> void:
	_far_check -= delta
	if _far_check > 0.0:
		return
	_far_check = randf_range(0.4, 0.6)
	var camera := get_viewport().get_camera_3d()
	var near := camera == null or camera.global_position.distance_to(global_position) <= draw_distance
	if _model.visible != near:
		_model.visible = near
		_anim.active = near


func _on_damaged(amount: float) -> void:
	_flinch_left = 0.32
	_flinch_strength = deg_to_rad(clampf(6.0 + amount * 0.45, 6.0, 18.0))
	_hit_sound.play()
	if _hit_fx:
		_hit_fx.play_confirmed()
	if _health.hp > 0.0 and randf() < 0.5:
		_voice_sound.stop()
		_pain_sound.play()


## Хост → все: удар пришёлся в щит.
@rpc("authority", "call_local", "reliable")
func _play_block_hit() -> void:
	hit_blocked.emit()
	if _block_sound:
		_block_sound.play()
	if _anim.has_animation(block_hit_animation):
		_anim.play(block_hit_animation, 0.05)


func _apply_animation() -> void:
	_anim_started = true
	_anim_time = 0.0
	match anim_state:
		State.SPAWNING:
			_anim.play(spawn_animation)
		State.IDLE, State.HOLD:
			_anim.play(idle_animation, 0.3)
		State.CHASE:
			_anim.play(walk_animation, 0.3, data.move_speed / walk_animation_speed)
		State.RETREAT:
			var speed := data.move_speed * data.retreat_speed_multiplier / walk_animation_speed
			_anim.play(walk_animation, 0.3, -speed, true)
		State.WINDUP:
			_anim.play(attack_animation, 0.15, attack_impact_time / data.windup)
			_voice_sound.stop()
			_attack_sound.play()
		State.RECOVER:
			if release_animation != &"":
				_anim.play(release_animation, 0.05)
		State.CLINCH:
			_anim.play(grab_animation, 0.1)
			_anim.seek(grab_pose_time, true)
			_anim.pause()
		State.STUNNED:
			_anim.play(stun_animation, 0.1)
		State.BLOCK:
			_anim.play(block_animation, 0.1)
		State.DEAD:
			_anim.play(death_animation, 0.15)
			_voice_sound.stop()
			_death_sound.play()
			collision_layer = 0
			_hurtbox.monitorable = false


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == block_hit_animation and anim_state == State.BLOCK:
		_anim.play(block_animation, 0.1)
	elif anim_name in [attack_animation, stun_animation, release_animation, block_hit_animation]:
		if anim_state != State.CLINCH and anim_state != State.DEAD:
			_anim.play(idle_animation, 0.3)


func _anim_length(anim_name: StringName) -> float:
	return _anim.get_animation(anim_name).length if _anim.has_animation(anim_name) else 0.0
