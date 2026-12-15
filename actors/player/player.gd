class_name Player
extends CharacterBody3D
## Игрок от первого лица. Владелец (multiplayer authority, имя ноды = peer_id) двигает
## себя сам и пишет состояние в sync_*; остальные пиры плавно догоняют его.

const LOOK_LIMIT: float = 1.45
## Звуки боя, которые владелец рассылает всем (RPC _play_combat_sound).
enum CombatSound { BLOCK, PARRY, GUARD_BREAK, CLINCH, HURT }

@export var stats: PlayerStats
@export var interpolation_speed: float = 15.0
## В хвате хоррор-моба камера поворачивается к его лицу: высота лица над полом, м, и резкость поворота.
@export var grabber_face_height: float = 1.35
@export var grab_turn_speed: float = 7.0
## Тряска камеры от своего попадания мечом.
@export var hit_shake: float = 0.2

# Имя и место спавна приходят в spawn_function (main.gd), остальное — через player_sync.tres.
@export var player_name: String = "":
	set(value):
		player_name = value
		if is_node_ready():
			_name_label.text = value
@export var sync_position: Vector3
@export var sync_yaw: float
@export var sync_pitch: float
@export var move_speed: float
@export var grounded: bool = true

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _level_ready: bool = false
var _jump_timer: float = 0.0
var _sprint_active: bool = false
var _last_swing: int = 0
var _step_distance: float = 0.0
## Что игрок сейчас держит на E (ворот флагштока); пока держит, драться нельзя.
var _holding: Interactable = null
## Множитель скорости от навыка «Лёгкий шаг».
var _speed_multiplier: float = 1.0

@onready var _head: Node3D = %Head
@onready var _camera: CameraMotion = %Camera
@onready var _body: PlayerBody = %Body
@onready var _view_model: ViewModel = %ViewModel
@onready var _interact_ray: RayCast3D = %InteractRay
@onready var _name_label: Label3D = %NameLabel
@onready var _combat: PlayerCombat = %Combat
@onready var _stamina: StaminaComponent = %Stamina
@onready var _sword_sound: AudioStreamPlayer3D = %SwordSound
@onready var _footstep_sound: AudioStreamPlayer3D = %FootstepSound
@onready var _armor_sound: AudioStreamPlayer3D = %ArmorSound
@onready var _pickup_sound: AudioStreamPlayer3D = %PickupSound
@onready var _inventory: InventoryComponent = %Inventory
@onready var _loadout: LoadoutComponent = %Loadout
@onready var _lantern: PlayerLantern = %Lantern
@onready var _voice_speaker: VoiceSpeaker = %VoiceSpeaker
@onready var _combat_sounds: Dictionary[int, AudioStreamPlayer3D] = {
	CombatSound.BLOCK: %BlockSound, CombatSound.PARRY: %ParrySound,
	CombatSound.GUARD_BREAK: %GuardBreakSound, CombatSound.CLINCH: %ClinchSound, CombatSound.HURT: %HurtSound}


func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())


func _ready() -> void:
	add_to_group("players")
	_name_label.text = player_name
	var local := is_multiplayer_authority()
	_camera.current = local
	_view_model.visible = local
	_name_label.visible = not local
	_body.set_first_person(local)
	_inventory.changed.connect(_on_inventory_changed)
	_inventory.item_added.connect(func(_item: ItemData) -> void: _pickup_sound.play())
	_on_inventory_changed()
	_loadout.changed.connect(_on_loadout_changed)
	GameState.skills_changed.connect(_on_loadout_changed)
	_loadout.oil_changed.connect(_lantern.set_oil)
	_on_loadout_changed()
	_lantern.set_oil(_loadout.get_oil_fraction())
	# Место спавна уже записано в sync_* из данных хоста (main.gd, spawn_function).
	global_position = sync_position
	rotation.y = sync_yaw
	if local:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_connect_feedback()
		_combat.died.connect(_loadout.report_death)
	else:
		set_physics_process(false)
		# Голос чужого игрока: тембр зависит от его HP.
		_voice_speaker.start(name.to_int())
		var health := get_health()
		health.changed.connect(func(hp: float, max_hp: float) -> void:
			_voice_speaker.set_hp_fraction(hp / max_hp))
		_voice_speaker.set_hp_fraction(health.hp / health.max_hp)
	Events.player_spawned.emit(name.to_int())


func _exit_tree() -> void:
	Events.player_despawned.emit(name.to_int())


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var sensitivity := stats.mouse_sensitivity * GameSettings.mouse_sensitivity
		rotate_y(-motion.screen_relative.x * sensitivity)
		_head.rotation.x = clampf(_head.rotation.x - motion.screen_relative.y * sensitivity, -LOOK_LIMIT, LOOK_LIMIT)
	elif event.is_action_pressed("interact") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var target := get_interact_target()
		if target and target.hold:
			_start_hold(target)
		elif target:
			target.request_interact()
	elif event.is_action_pressed("use_oil") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_loadout.request_use_flask()
	elif event.is_action_pressed("drop_item") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var aim := -_camera.global_basis.z
		_inventory.request_throw(_camera.global_position + aim * 0.5 + Vector3.DOWN * 0.35, aim)


func get_combat() -> PlayerCombat:
	return _combat


func get_health() -> HealthComponent:
	return %Health


func get_stamina() -> StaminaComponent:
	return _stamina


func get_inventory() -> InventoryComponent:
	return _inventory


func get_loadout() -> LoadoutComponent:
	return _loadout


func get_voice_speaker() -> VoiceSpeaker:
	return _voice_speaker


func is_alive() -> bool:
	return _combat.state != PlayerCombat.State.DEAD


## То, на что игрок сейчас смотрит (для подсказки в HUD).
func get_interact_target() -> Interactable:
	if is_alive() and _interact_ray.is_colliding():
		return _interact_ray.get_collider() as Interactable
	return null


func _physics_process(delta: float) -> void:
	# Пока уровень не загружен, стоим: иначе клиент провалится сквозь пол.
	if not _level_ready:
		_level_ready = get_tree().get_first_node_in_group("level") != null
		if not _level_ready:
			return
	# Пока открыто меню или пауза (мышь свободна), ввод не управляет игроком.
	var controls := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_update_hold(controls)
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if controls else Vector2.ZERO
	var sprinting := _update_sprint(controls and Input.is_action_pressed("sprint") and input.y < -0.3, delta)
	_jump_timer = maxf(_jump_timer - delta, 0.0)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif controls and Input.is_action_just_pressed("jump") and _can_jump():
		velocity.y = stats.jump_velocity
		_stamina.spend(stats.jump_stamina_cost)
	if _combat.state == PlayerCombat.State.GRABBED:
		_look_at_grabber(delta)
	var carry := stats.carry_multiplier if _inventory.is_carrying() else 1.0
	_apply_walk(input * _combat.get_move_multiplier() * carry, sprinting, delta)
	var fall_speed := -velocity.y
	var was_on_floor := is_on_floor()
	move_and_slide()
	if is_on_floor() and not was_on_floor:
		_on_landed(fall_speed)
	var local_velocity := velocity * transform.basis
	_camera.update_motion(local_velocity, is_on_floor(), stats.walk_speed, delta)
	sync_position = global_position
	sync_yaw = rotation.y
	sync_pitch = _head.rotation.x
	move_speed = Vector2(velocity.x, velocity.z).length()
	grounded = is_on_floor()


## В хвате хоррор-моба голову силой поворачивает к его лицу: схватили со спины — всё равно увидишь.
func _look_at_grabber(delta: float) -> void:
	var grabber := _combat.get_grabber()
	if grabber == null:
		return
	var to := grabber.global_position + Vector3.UP * grabber_face_height - _head.global_position
	var weight := 1.0 - exp(-grab_turn_speed * delta)
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), weight)
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -LOOK_LIMIT, LOOK_LIMIT)
	_head.rotation.x = lerpf(_head.rotation.x, pitch, weight)


## Бег тратит выносливость; начать его можно только с запасом sprint_min_stamina.
func _update_sprint(wants: bool, delta: float) -> bool:
	var sprinting := wants and _combat.can_sprint() and _stamina.stamina > 0.0
	if sprinting and not _sprint_active and _stamina.stamina < stats.sprint_min_stamina:
		sprinting = false
	_sprint_active = sprinting
	if sprinting and is_on_floor() and Vector2(velocity.x, velocity.z).length() > stats.walk_speed * 0.5:
		_stamina.spend(stats.sprint_stamina_per_second * delta)
	return sprinting


func _can_jump() -> bool:
	return _jump_timer <= 0.0 and _combat.can_jump() and _stamina.stamina >= stats.jump_stamina_cost


## Горизонтальная скорость рыцаря: разгон медленный, торможение и гашение заноса быстрые.
func _apply_walk(input: Vector2, sprinting: bool, delta: float) -> void:
	var walk := stats.walk_speed * _speed_multiplier
	var forward_speed := stats.sprint_speed * _speed_multiplier if sprinting else walk
	var back_speed := walk * stats.back_multiplier
	var local_target := Vector3(
		input.x * walk * stats.strafe_multiplier,
		0.0,
		input.y * (forward_speed if input.y < 0.0 else back_speed))
	var target := transform.basis * local_target
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if not is_on_floor():
		horizontal = horizontal.move_toward(target, stats.acceleration * stats.air_control * delta)
	elif target.length_squared() < 0.0001:
		horizontal = horizontal.move_toward(Vector3.ZERO, stats.deceleration * delta)
	else:
		var direction := target.normalized()
		var along := horizontal.dot(direction)
		var side := (horizontal - direction * along).move_toward(Vector3.ZERO, stats.turn_friction * delta)
		var target_speed := target.length()
		var rate := stats.deceleration
		if along >= 0.0 and along < target_speed:
			rate = stats.acceleration if along < walk else stats.sprint_acceleration
		along = move_toward(along, target_speed, rate * delta)
		horizontal = direction * along + side
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _on_landed(fall_speed: float) -> void:
	velocity.x *= stats.landing_speed_keep
	velocity.z *= stats.landing_speed_keep
	_jump_timer = stats.jump_cooldown
	_camera.land(fall_speed)
	# Высота падения по скорости удара о пол: h = v² / 2g.
	var height := fall_speed * fall_speed / (2.0 * _gravity)
	if height > stats.fall_safe_height:
		_combat.take_fall_damage((height - stats.fall_safe_height) * stats.fall_damage_per_meter)


## Отклик боя у владельца: анимации вьюмодели и тряска камеры.
func _connect_feedback() -> void:
	var weapon := _combat.weapon
	_view_model.set_attack_timing(weapon.attack_duration, weapon.hit_start, weapon.hit_end)
	# Оружие меняют снаряжение и навыки — берём текущее на каждом ударе.
	_combat.attack_started.connect(func(swing: int) -> void:
		_camera.play_swing(1.0 if swing % 2 == 1 else -1.0, _combat.weapon.hit_start, _combat.weapon.hit_end))
	_combat.attack_started.connect(_view_model.play_attack)
	_combat.state_changed.connect(_view_model.set_combat_state)
	_combat.state_changed.connect(func(state: PlayerCombat.State) -> void:
		if state != PlayerCombat.State.ATTACK:
			_camera.cancel_swing())
	_combat.hit_landed.connect(_view_model.hit_stop)
	_combat.hit_landed.connect(_camera.shake.bind(hit_shake).unbind(1))
	_combat.blocked_hit.connect(func(_cost: float) -> void:
		_view_model.play_block_hit()
		_camera.shake(0.35))
	_combat.parried.connect(_view_model.play_block_hit)
	_combat.guard_broken.connect(_camera.shake.bind(0.7))
	_combat.took_damage.connect(func(amount: float) -> void: _camera.shake(clampf(amount / 30.0, 0.25, 0.8)))
	_combat.blocked_hit.connect(func(_cost: float) -> void: _play_combat_sound.rpc(CombatSound.BLOCK))
	_combat.parried.connect(func() -> void: _play_combat_sound.rpc(CombatSound.PARRY))
	_combat.guard_broken.connect(func() -> void: _play_combat_sound.rpc(CombatSound.GUARD_BREAK))
	_combat.clinch_progress_changed.connect(_on_clinch_progress)
	_camera.footstep.connect(_play_footstep)
	_combat.took_damage.connect(func(_amount: float) -> void: _play_combat_sound.rpc(CombatSound.HURT))
	_combat.died.connect(_camera.set_dead.bind(true))
	_combat.respawned.connect(_camera.set_dead.bind(false))


var _last_clinch_progress: float = 0.0


func _on_clinch_progress(progress: float) -> void:
	# Скрежет — только на кликах (полоска растёт), не на её убывании.
	if progress > _last_clinch_progress + 0.01:
		_play_combat_sound.rpc(CombatSound.CLINCH)
	_last_clinch_progress = progress


## Шаг: удар подошвы и через раз звон доспеха.
func _play_footstep() -> void:
	_footstep_sound.play()
	if randf() < 0.6:
		_armor_sound.play()


@rpc("authority", "call_local", "unreliable")
func _play_combat_sound(sound: int) -> void:
	if _combat_sounds.has(sound):
		_combat_sounds[sound].play()


func is_holding() -> bool:
	return _holding != null


func _start_hold(target: Interactable) -> void:
	_holding = target
	_combat.armed = false
	target.request_hold(true)


## Держим, пока зажата E, игрок жив и смотрит на то же самое.
func _update_hold(controls: bool) -> void:
	if _holding == null:
		return
	if is_instance_valid(_holding) and controls and Input.is_action_pressed("interact") \
			and get_interact_target() == _holding:
		return
	if is_instance_valid(_holding):
		_holding.request_hold(false)
	_holding = null
	_on_inventory_changed()


## Временная смерть (до этапа 4): перенос на точку спавна уровня.
func respawn() -> void:
	var level := get_tree().get_first_node_in_group("level") as Level
	var spawn := level.get_spawn_transform(randi() % 4) if level else Transform3D.IDENTITY
	global_position = spawn.origin
	rotation.y = spawn.basis.get_euler().y
	velocity = Vector3.ZERO
	sync_position = global_position
	sync_yaw = rotation.y


func _process(delta: float) -> void:
	if not is_multiplayer_authority():
		var weight := 1.0 - exp(-interpolation_speed * delta)
		global_position = global_position.lerp(sync_position, weight)
		rotation.y = lerp_angle(rotation.y, sync_yaw, weight)
		_head.rotation.x = lerpf(_head.rotation.x, sync_pitch, weight)
	# Мёртвого вместо тела показывают останки (Corpse), пока он ждёт возрождения.
	_body.visible = _combat.state != PlayerCombat.State.DEAD
	_body.update_animation(move_speed, grounded, _combat.state, _combat.swing_count, delta)
	# Свист меча — у всех пиров по новому номеру удара.
	if _combat.swing_count != _last_swing:
		_last_swing = _combat.swing_count
		if _combat.state == PlayerCombat.State.ATTACK:
			_sword_sound.play()
	# Шаги чужих — по пройденному пути (у владельца их задаёт камера).
	if not is_multiplayer_authority() and grounded:
		_step_distance += move_speed * delta
		if _step_distance >= _camera.step_length:
			_step_distance = 0.0
			_play_footstep()
	if _view_model.visible:
		_view_model.update_motion(velocity * transform.basis, grounded, _camera.step_phase, delta)


## Крупный лут в руках: меч убран (бить и блокировать нельзя), предмет виден в руках.
func _on_inventory_changed() -> void:
	var held := _inventory.get_held_item()
	_combat.armed = held == null and _holding == null
	_view_model.set_held_item(held)
	_body.set_held_item(held)


## Снаряжение и навыки у всех пиров: оружие (урон считает хост, удар — владелец), запас HP
## и выносливости (их считает владелец), фонарь. Рюкзак меняет LoadoutComponent на хосте.
func _on_loadout_changed() -> void:
	var weapon := _loadout.get_weapon()
	if weapon:
		_combat.weapon = _skilled_weapon(weapon)
		if is_multiplayer_authority():
			_view_model.set_attack_timing(_combat.weapon.attack_duration, _combat.weapon.hit_start, _combat.weapon.hit_end)
	var armor := _loadout.get_armor()
	if armor:
		get_health().set_max_hp(armor.max_hp + get_skill_bonus(SkillData.Stat.MAX_HP))
	var amulet := _loadout.get_amulet()
	if amulet:
		_stamina.configure(amulet.max_stamina + get_skill_bonus(SkillData.Stat.MAX_STAMINA),
			amulet.stamina_regen * (1.0 + get_skill_bonus(SkillData.Stat.STAMINA_REGEN)))
	_speed_multiplier = 1.0 + get_skill_bonus(SkillData.Stat.MOVE_SPEED)
	_lantern.setup(_loadout.get_lantern())


## Прибавка от навыков этого игрока (GameState, у всех пиров одинаковая).
func get_skill_bonus(stat: SkillData.Stat) -> float:
	return GameState.get_bonus(player_name, stat)


## Копия оружия с навыками: урон выше, удар быстрее (вся раскладка удара сжимается).
func _skilled_weapon(weapon: WeaponData) -> WeaponData:
	var damage := get_skill_bonus(SkillData.Stat.DAMAGE)
	var haste := clampf(get_skill_bonus(SkillData.Stat.ATTACK_SPEED), 0.0, 0.5)
	if damage <= 0.0 and haste <= 0.0:
		return weapon
	var skilled := weapon.duplicate() as WeaponData
	skilled.damage = weapon.damage * (1.0 + damage)
	var time := 1.0 - haste
	skilled.attack_duration = weapon.attack_duration * time
	skilled.hit_start = weapon.hit_start * time
	skilled.hit_end = weapon.hit_end * time
	skilled.queue_window = weapon.queue_window * time
	return skilled
