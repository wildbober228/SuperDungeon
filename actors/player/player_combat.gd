class_name PlayerCombat
extends Node
## Бой игрока: удар, блок, клинч, оглушение, временная смерть.
## Состояние, HP и выносливость своего игрока считает его владелец: блок и клинч
## срабатывают без задержки сети. Врагов считает хост. Обмен — RPC на этой ноде
## (путь одинаков у всех пиров):
##   владелец → хост: report_hit, report_attack_result, report_clinch_end;
##   хост → владелец: incoming_attack, release_clinch.

enum State { IDLE, ATTACK, BLOCK, CLINCH, STUNNED, DEAD }
## Чем закончился удар по игроку (уходит хосту, тот передаёт атакующему).
enum AttackResult { HIT, BLOCKED, PARRIED, CLINCH, GUARD_BROKEN, IGNORED }

signal state_changed(state: State)
signal attack_started(swing: int)
signal hit_landed
signal blocked_hit(stamina_cost: float)
signal parried
signal guard_broken
signal took_damage(amount: float)
signal clinch_progress_changed(progress: float)
signal clinch_ended(won: bool)
signal died
signal respawned

@export var weapon: WeaponData
@export var rules: CombatRules

## Синхронизируются владельцем (player_sync.tres): по ним чужие видят анимации.
@export var state: State = State.IDLE
@export var swing_count: int = 0

var clinch_progress: float = 0.0
## false — руки заняты крупным лутом: бить и блокировать нельзя.
var armed: bool = true

var _timer: float = 0.0
var _stun_time: float = 0.0
var _attack_queued: bool = false
var _swing_hits: int = 0
var _clinch_attacker: NodePath
var _clinch_strength: float = 1.0
var _clinch_damage: float = 0.0
## Хост: последний засчитанный удар по каждой цели (instance_id → swing), против двойных попаданий.
var _host_hits: Dictionary = {}

@onready var _player: Player = owner
@onready var _health: HealthComponent = %Health
@onready var _stamina: StaminaComponent = %Stamina
@onready var _hitbox: Hitbox = %SwordHitbox
@onready var _head: Node3D = %Head


func _ready() -> void:
	_hitbox.hit.connect(_on_sword_hit)
	_hitbox.ignore = _player
	_health.setup(_player.stats.max_hp)
	_stamina.setup(_player.stats.max_stamina, _player.stats.stamina_regen, _player.stats.stamina_regen_delay)


func is_busy() -> bool:
	return state != State.IDLE


## Множитель скорости ходьбы от состояния боя.
func get_move_multiplier() -> float:
	match state:
		State.ATTACK:
			return rules.attack_move_multiplier
		State.BLOCK:
			return rules.block_move_multiplier
		State.STUNNED:
			return rules.stunned_move_multiplier
		State.CLINCH, State.DEAD:
			return 0.0
	return 1.0


func can_sprint() -> bool:
	return state == State.IDLE


func can_jump() -> bool:
	return state == State.IDLE or state == State.BLOCK


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority() or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed("attack") and armed:
		match state:
			State.CLINCH:
				_clinch_click()
			State.IDLE:
				_start_attack()
			State.ATTACK:
				if _timer >= weapon.attack_duration - weapon.queue_window:
					_attack_queued = true


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	_timer += delta
	var controls := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var wants_block := controls and armed and Input.is_action_pressed("block")
	match state:
		State.IDLE:
			if wants_block:
				_set_state(State.BLOCK)
		State.ATTACK:
			# Блок прерывает удар в любой момент: меч сразу встаёт в защиту.
			if wants_block:
				_attack_queued = false
				_set_state(State.BLOCK)
				_stamina.regen_blocked = true
				return
			_hitbox.active = _timer >= weapon.hit_start and _timer <= weapon.hit_end
			if _timer >= weapon.attack_duration:
				_hitbox.active = false
				if _attack_queued:
					_set_state(State.IDLE)
					_start_attack()
				else:
					_set_state(State.BLOCK if wants_block else State.IDLE)
		State.BLOCK:
			if not wants_block:
				_set_state(State.IDLE)
		State.CLINCH:
			_stamina.spend(rules.clinch_drain * _clinch_strength * delta)
			clinch_progress = maxf(clinch_progress - rules.clinch_decay * delta, 0.0)
			clinch_progress_changed.emit(clinch_progress)
			if clinch_progress >= 1.0:
				_end_clinch(true)
			elif _stamina.stamina <= 0.0 or not wants_block:
				_end_clinch(false)
		State.STUNNED:
			if _timer >= _stun_time:
				_set_state(State.BLOCK if wants_block else State.IDLE)
	_stamina.regen_blocked = state == State.BLOCK or state == State.CLINCH


func _set_state(new_state: State) -> void:
	if state == State.ATTACK and new_state != State.ATTACK:
		_hitbox.active = false
	state = new_state
	_timer = 0.0
	state_changed.emit(new_state)


# --- Удар ---

func _start_attack() -> void:
	if _stamina.stamina < 1.0:
		return
	_attack_queued = false
	_stamina.spend(weapon.stamina_cost)
	swing_count += 1
	_swing_hits = 0
	_set_state(State.ATTACK)
	attack_started.emit(swing_count)


func _on_sword_hit(hurtbox: Hurtbox) -> void:
	if _swing_hits >= weapon.max_targets:
		return
	var target := hurtbox.receiver
	# Сквозь стены не бьём.
	var query := PhysicsRayQueryParameters3D.create(_head.global_position, hurtbox.get_aim_point(), 1)
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	if not _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	_swing_hits += 1
	hit_landed.emit()
	report_hit.rpc_id(1, target.get_path(), swing_count)


## Владелец → хост: меч попал в цель.
@rpc("any_peer", "call_local", "reliable")
func report_hit(target_path: NodePath, swing: int) -> void:
	if not multiplayer.is_server() or _sender_id() != get_multiplayer_authority():
		return
	var target := get_node_or_null(target_path) as Node3D
	if target == null or not target.has_method("receive_hit"):
		return
	if _player.global_position.distance_to(target.global_position) > weapon.reach + rules.hit_tolerance:
		return
	var key := target.get_instance_id()
	if _host_hits.get(key, -1) == swing:
		return
	_host_hits[key] = swing
	target.receive_hit(weapon.damage, _player)


# --- Удары по игроку ---

## Хост → владелец: по игроку бьют. kind — CombatRules.AttackKind.
@rpc("any_peer", "call_local", "reliable")
func incoming_attack(attacker_path: NodePath, damage: float, clinch_strength: float, kind: int) -> void:
	if not is_multiplayer_authority() or _sender_id() != 1:
		return
	var result := _resolve_attack(attacker_path, damage, clinch_strength, kind)
	report_attack_result.rpc_id(1, attacker_path, result)


func _resolve_attack(attacker_path: NodePath, damage: float, clinch_strength: float, kind: int) -> AttackResult:
	if state == State.DEAD:
		return AttackResult.IGNORED
	var attacker := get_node_or_null(attacker_path) as Node3D
	var in_front := attacker == null or _is_in_front(attacker.global_position)
	if state != State.BLOCK or not in_front or kind == CombatRules.AttackKind.TRAP:
		_take_damage(damage)
		return AttackResult.HIT
	if kind == CombatRules.AttackKind.ARROW and _timer <= rules.parry_window:
		parried.emit()
		return AttackResult.PARRIED
	var multiplier := rules.magic_block_multiplier if kind == CombatRules.AttackKind.MAGIC else rules.block_stamina_multiplier
	var cost := damage * multiplier
	_stamina.spend(cost)
	if _stamina.stamina <= 0.0:
		_break_guard()
		_take_damage(damage)
		return AttackResult.GUARD_BROKEN
	blocked_hit.emit(cost)
	if kind == CombatRules.AttackKind.MELEE and clinch_strength > 0.0:
		_start_clinch(attacker_path, clinch_strength, damage)
		return AttackResult.CLINCH
	return AttackResult.BLOCKED


## Владелец → хост: чем кончился удар (хост передаёт атакующему).
@rpc("any_peer", "call_local", "reliable")
func report_attack_result(attacker_path: NodePath, result: int) -> void:
	if not multiplayer.is_server() or _sender_id() != get_multiplayer_authority():
		return
	var attacker := get_node_or_null(attacker_path)
	if attacker and attacker.has_method("on_attack_result"):
		attacker.on_attack_result(_player, result)


func _is_in_front(point: Vector3) -> bool:
	var to_point := point - _player.global_position
	to_point.y = 0.0
	if to_point.length_squared() < 0.0001:
		return true
	var forward := -_player.global_basis.z
	return rad_to_deg(forward.angle_to(to_point.normalized())) <= rules.block_angle * 0.5


## Владелец: урон от падения. Блоком не закрыть.
func take_fall_damage(amount: float) -> void:
	if state == State.DEAD or amount <= 0.0:
		return
	print("Падение: −%d HP" % roundi(amount))
	_take_damage(amount)


func _take_damage(amount: float) -> void:
	_health.apply_damage(amount)
	took_damage.emit(amount)
	if _health.is_dead():
		_die()


func _break_guard() -> void:
	_stun_time = rules.guard_break_stun
	_set_state(State.STUNNED)
	guard_broken.emit()


# --- Клинч ---

func _start_clinch(attacker_path: NodePath, strength: float, damage: float) -> void:
	_clinch_attacker = attacker_path
	_clinch_strength = strength
	_clinch_damage = damage
	clinch_progress = 0.0
	_set_state(State.CLINCH)
	clinch_progress_changed.emit(clinch_progress)


func _clinch_click() -> void:
	if not Input.is_action_pressed("block"):
		return
	clinch_progress = minf(clinch_progress + rules.clinch_click_fill, 1.0)
	_stamina.restore(rules.clinch_click_stamina)
	clinch_progress_changed.emit(clinch_progress)
	if clinch_progress >= 1.0:
		_end_clinch(true)


func _end_clinch(won: bool) -> void:
	clinch_progress = 0.0
	clinch_ended.emit(won)
	if won:
		_set_state(State.BLOCK)
	else:
		_break_guard()
	# Отчёт после смены состояния: у хоста он выполняется сразу, и release_clinch
	# от отброшенного моба уже не застанет нас в клинче (иначе клинч кончался дважды).
	report_clinch_end.rpc_id(1, _clinch_attacker, won)
	if not won:
		_take_damage(_clinch_damage)


## Владелец → хост: клинч закончился.
@rpc("any_peer", "call_local", "reliable")
func report_clinch_end(attacker_path: NodePath, won: bool) -> void:
	if not multiplayer.is_server() or _sender_id() != get_multiplayer_authority():
		return
	var attacker := get_node_or_null(attacker_path)
	if attacker and attacker.has_method("on_clinch_end"):
		attacker.on_clinch_end(_player, won)
	if won:
		EnemyCombat.push_away_around(_player, rules, attacker)


## Хост → владелец: клинч прерван снаружи (моб умер или его сбил напарник).
@rpc("any_peer", "call_local", "reliable")
func release_clinch(attacker_path: NodePath) -> void:
	if not is_multiplayer_authority() or _sender_id() != 1:
		return
	if state == State.CLINCH and attacker_path == _clinch_attacker:
		clinch_progress = 0.0
		clinch_ended.emit(true)
		_set_state(State.BLOCK)


# --- Временная смерть (настоящая — этап 4) ---

func _die() -> void:
	_set_state(State.DEAD)
	died.emit()
	await get_tree().create_timer(rules.respawn_delay).timeout
	if not is_inside_tree() or state != State.DEAD:
		return
	_player.respawn()
	_health.reset()
	_stamina.reset()
	_set_state(State.IDLE)
	respawned.emit()


func _sender_id() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else multiplayer.get_unique_id()
