class_name Horror
extends CharacterBody3D
## Хоррор-моб. Вылезает из норы (HorrorHole), крадётся к жертве, замирает под взглядом в свете
## фонаря и пятится; если смотреть долго — кричит и бросается. Дошёл — хватает: жертва стоит
## и теряет HP, пока напарник не ударит моба мечом. Убить его нельзя. ИИ считает хост,
## остальные видят sync_position, sync_yaw и anim_state. Появляется и исчезает по воле
## HorrorDirector. Числа — в HorrorData. Перед модели — −Z.

## Хост: моб ушёл в нору (или пропал).
signal left(reason: Leave)

## Новые состояния — только в конец: anim_state уходит по сети числом.
enum State { EMERGE, STALK, FREEZE, RETREAT, SCREAM, CHARGE, GRAB, FLEE, DRAG, ENTER, LISTEN }
enum Leave { RETREATED, FLED, DRAGGED, LOST }

const GROUP := &"horrors"

@export var data: HorrorData
@export var interpolation_speed: float = 12.0

@export_group("Анимации")
@export var general_library: AnimationLibrary
@export var combat_library: AnimationLibrary
@export var special_library: AnimationLibrary
@export var movement_library: AnimationLibrary
@export var advanced_library: AnimationLibrary
@export var crawl_animation: StringName = &"advanced/Crawling"
@export var stalk_animation: StringName = &"advanced/Sneaking"
## Скорость, при которой крадущаяся походка не скользит, м/с.
@export var stalk_animation_speed: float = 1.2
@export var back_animation: StringName = &"advanced/Walking_Backwards"
@export var back_animation_speed: float = 1.3
@export var run_animation: StringName = &"movement/Running_B"
@export var run_animation_speed: float = 4.2
@export var scream_animation: StringName = &"special/Skeletons_Taunt"
@export var grab_animation: StringName = &"combat/Melee_Unarmed_Attack_Punch_A"
## Кадр хватки (руки вытянуты), с.
@export var grab_pose_time: float = 0.52

@export_group("Внешний вид")
## Тёмный материал на всё тело.
@export var dark_material: Material
## Бледный материал на лицо.
@export var face_material: Material
@export var face_meshes: PackedStringArray = ["Head", "Jaw"]
@export var hidden_meshes: PackedStringArray = ["Eyes"]
## Пропорции: у рига KayKit большая голова и короткие ноги, моб — наоборот.
## Кости рук, ног и головы увеличены во столько раз.
@export var arm_scale: float = 1.6
@export var leg_scale: float = 1.8
@export var head_scale: float = 0.62
## Ступни и кисти растут вместе с ногами и руками; этим множителем возвращаем им размер.
@export var foot_scale: float = 0.62
@export var hand_scale: float = 0.8
## Добавка к подъёму модели, м: подошвы после перемасштабирования чуть тонут в полу.
@export var extra_lift: float = 0.08
## Вылезая из норы, модель начинает отсюда (выше и позади точки выхода), м.
@export var hole_offset := Vector3(0.0, 0.85, 1.45)
## Шаг слышен раз в столько метров пути.
@export var step_length: float = 0.9
## Жертва вышла из охотничьих локаций дольше этого, с, — моб её теряет (проём, лестница — не повод).
@export var target_grace: float = 1.0

# Синхронизируются хостом (horror_sync.tres).
var sync_position: Vector3
var sync_yaw: float
var anim_state: int = State.EMERGE:
	set(value):
		if anim_state != value or not _anim_started:
			anim_state = value
			if is_node_ready():
				_apply_animation()

## Хост: жертву и логово задаёт режиссёр до добавления в дерево.
var target: Player
var lair_position: Vector3

var _state: State = State.EMERGE
var _timer: float = 0.0
var _anger: float = 0.0
var _seen_time: float = 0.0
var _unseen_time: float = 0.0
var _think_timer: float = 0.0
var _hole: HorrorHole
var _leave_reason: Leave = Leave.RETREATED
var _victim: Player
## Сколько секунд жертва подряд вне охотничьих локаций.
var _target_away: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _anim_started: bool = false
var _anim_time: float = 0.0
var _flinch: float = 0.0
var _last_position: Vector3
var _listened := false
var _step_left: float = 0.0
var _model_lift: float = 0.0
var _skeleton: Skeleton3D
## Кость → масштаб позы (пропорции моба).
var _bone_scales: Dictionary[int, Vector3] = {}

@onready var _model: Node3D = %Model
@onready var _hit_fx: HitFx = get_node_or_null("HitFx")
@onready var _anim: AnimationPlayer = %AnimationPlayer
@onready var _agent: NavigationAgent3D = %Agent
@onready var _step_sound: AudioStreamPlayer3D = %StepSound
@onready var _scream_sound: AudioStreamPlayer3D = %ScreamSound
@onready var _grab_sound: AudioStreamPlayer3D = %GrabSound
@onready var _hit_sound: AudioStreamPlayer3D = %HitSound
@onready var _crawl_sound: AudioStreamPlayer3D = %CrawlSound


func _ready() -> void:
	add_to_group(GROUP)
	for pair in [["general", general_library], ["combat", combat_library], ["special", special_library],
			["movement", movement_library], ["advanced", advanced_library]]:
		if pair[1] != null:
			_anim.add_animation_library(pair[0], pair[1])
	for anim_name in [crawl_animation, stalk_animation, back_animation, run_animation]:
		if _anim.has_animation(anim_name):
			_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_dress_model()
	if multiplayer.is_server():
		sync_position = global_position
		sync_yaw = rotation.y
	else:
		global_position = sync_position
		rotation.y = sync_yaw
	_last_position = global_position
	_agent.max_speed = data.flee_speed
	_apply_animation()


## Тёмное тело, бледное лицо, пустые глазницы, длинные руки.
func _dress_model() -> void:
	for mesh: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mesh.layers |= HitFx.BODY_LAYER
		var mesh_name := String(mesh.name)
		if Array(hidden_meshes).any(func(part: String) -> bool: return part in mesh_name):
			mesh.visible = false
		elif Array(face_meshes).any(func(part: String) -> bool: return part in mesh_name):
			mesh.material_override = face_material
		else:
			mesh.material_override = dark_material
	_skeleton = _model.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return
	for pair in [["upperarm.l", arm_scale], ["upperarm.r", arm_scale], ["upperleg.l", leg_scale],
			["upperleg.r", leg_scale], ["head", head_scale], ["foot.l", foot_scale], ["foot.r", foot_scale],
			["wrist.l", hand_scale], ["wrist.r", hand_scale]]:
		var bone := _skeleton.find_bone(pair[0])
		if bone >= 0:
			_bone_scales[bone] = Vector3.ONE * float(pair[1])
	# Ноги стали длиннее — поднимаем модель, чтобы ступни остались на полу.
	var hip := _skeleton.find_bone("upperleg.l")
	if hip >= 0:
		_model_lift = _skeleton.get_bone_global_rest(hip).origin.y * (leg_scale - 1.0) \
			* _skeleton.global_basis.get_scale().y + extra_lift
	_model.position.y = _model_lift
	# Анимация каждый кадр сбрасывает масштаб костей в 1 — возвращаем его сразу после неё.
	_anim.mixer_applied.connect(_apply_proportions)
	_apply_proportions()


func _apply_proportions() -> void:
	for bone: int in _bone_scales:
		_skeleton.set_bone_pose_scale(bone, _bone_scales[bone])


## Держит ли моб этого игрока (или уже тащит его тело).
func holds(player: Player) -> bool:
	return _victim == player and (_state == State.GRAB or _state == State.DRAG)


func is_grabbing() -> bool:
	return _state == State.GRAB or _state == State.DRAG


## Хост: где положить останки игрока — в логове, если его убил моб, иначе на месте.
static func remains_spot(player: Player) -> Vector3:
	for node in player.get_tree().get_nodes_in_group(GROUP):
		var horror := node as Horror
		if horror and horror.holds(player):
			var angle := randf() * TAU
			return horror.lair_position + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.4, 1.6)
	return player.global_position


## Расстояние от точки до ближайшего моба (у любого пира); INF — моба нет.
static func nearest_distance(tree: SceneTree, point: Vector3) -> float:
	var best := INF
	for node in tree.get_nodes_in_group(GROUP):
		best = minf(best, (node as Node3D).global_position.distance_to(point))
	return best


## Хост: охота кончилась — уйти в нору и не возвращаться (если никого не держит).
func give_up() -> void:
	if _state in [State.STALK, State.LISTEN, State.FREEZE, State.RETREAT]:
		_go_home(Leave.LOST)


# --- Хост: удары ---

## Хост: попадание мечом. Урона нет; удар напарника отрывает моба от жертвы.
func receive_hit(_damage: float, attacker: Node3D) -> void:
	_play_hit.rpc()
	if _state == State.GRAB and attacker != _victim:
		_release_victim()
		_anger = 0.0
		_go_home(Leave.FLED)


func _release_victim() -> void:
	if is_instance_valid(_victim):
		_victim.get_combat().horror_release.rpc_id(_victim.get_multiplayer_authority(), get_path())
	_victim = null


# --- Хост: ИИ ---

func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_timer += delta
	_target_away = 0.0 if is_instance_valid(target) and HorrorDirector.is_huntable(target) else _target_away + delta
	var seen := _is_observed()
	if seen:
		_seen_time += delta
		_unseen_time = 0.0
	else:
		_unseen_time += delta
		_seen_time = 0.0
	var move := Vector3.ZERO
	match _state:
		State.EMERGE:
			if _timer >= data.emerge_time:
				_set_state(State.STALK)
		State.STALK:
			_update_anger(seen, delta)
			if not _target_ok():
				_go_home(Leave.LOST)
			elif seen:
				_set_state(State.FREEZE)
			elif _distance_to_target() <= data.grab_range:
				_grab()
			elif not _listened and _distance_to_target() <= 5.5 and absf(target.global_position.y - global_position.y) < 1.5:
				# Один раз за охоту шаги обрываются и слышен вдох за спиной.
				_listened = true
				_set_state(State.LISTEN)
			else:
				move = _navigate(target.global_position, data.stalk_speed, delta)
		State.LISTEN:
			if not _target_ok():
				_go_home(Leave.LOST)
			elif seen:
				_set_state(State.FREEZE)
			elif _timer >= 0.65:
				_set_state(State.STALK)
			else:
				_turn_towards(target.global_position, delta)
		State.FREEZE:
			_update_anger(seen, delta)
			if not _target_ok():
				_go_home(Leave.LOST)
			elif _anger >= data.stare_limit:
				_set_state(State.SCREAM)
			elif _seen_time >= data.freeze_time:
				_go_home(Leave.RETREATED)
			elif _unseen_time >= data.freeze_release:
				_set_state(State.STALK)
			else:
				_turn_towards(target.global_position, delta)
		State.RETREAT:
			_update_anger(seen, delta)
			if _target_ok() and _anger >= data.stare_limit:
				_set_state(State.SCREAM)
			elif _target_ok() and _leave_reason == Leave.RETREATED and _unseen_time >= data.retreat_resume:
				_set_state(State.STALK)
			else:
				# Пятится лицом к жертве; если жертвы нет — просто уходит.
				move = _walk_home(data.retreat_speed, delta, _target_ok())
		State.SCREAM:
			if _target_ok():
				_turn_towards(target.global_position, delta)
			if _timer >= data.charge_windup:
				_set_state(State.CHARGE)
		State.CHARGE:
			if not _target_ok() or _timer >= data.charge_time:
				_anger = 0.0
				_go_home(Leave.LOST)
			elif _distance_to_target() <= data.grab_range:
				_grab()
			else:
				move = _navigate(target.global_position, data.charge_speed, delta)
		State.GRAB:
			_hold_victim(delta)
		State.FLEE:
			move = _walk_home(data.flee_speed, delta, false)
		State.DRAG:
			move = _walk_home(data.drag_speed, delta, false)
		State.ENTER:
			if _timer >= data.enter_time:
				left.emit(_leave_reason)
				queue_free()
				return
	velocity.x = move.x
	velocity.z = move.z
	velocity.y = velocity.y - _gravity * delta if not is_on_floor() else -0.5
	move_and_slide()
	sync_position = global_position
	sync_yaw = rotation.y


func _update_anger(seen: bool, delta: float) -> void:
	_anger = _anger + delta if seen else maxf(_anger - data.anger_decay * delta, 0.0)


## Жертва жива и в охотничьей локации; вышла (во двор, в башню, на освобождённую часть)
## дольше target_grace — моб её теряет.
func _target_ok() -> bool:
	return is_instance_valid(target) and target.is_alive() and _target_away < target_grace


func _distance_to_target() -> float:
	return global_position.distance_to(target.global_position)


func _grab() -> void:
	_victim = target
	_set_state(State.GRAB)
	_victim.get_combat().horror_grab.rpc_id(_victim.get_multiplayer_authority(), get_path(),
		data.grab_dps, data.grab_tick)


func _hold_victim(delta: float) -> void:
	if not is_instance_valid(_victim):
		_victim = null
		_go_home(Leave.LOST)
	elif not _victim.is_alive():
		# Убил: тащит тело в нору (останки лягут в логове — remains_spot).
		_leave_reason = Leave.DRAGGED
		_hole = _nearest_hole()
		_set_state(State.DRAG)
	elif _timer > 1.0 and (_victim.get_combat().state != PlayerCombat.State.GRABBED
			or _victim.global_position.distance_to(global_position) > data.grab_range + 2.0):
		# Жертва почему-то свободна или далеко (владелец не принял хват, телепорт) — отпускаем.
		_release_victim()
		_go_home(Leave.LOST)
	else:
		_turn_towards(_victim.global_position, delta * 2.0)


## Смотрит ли на моба хоть один живой игрок: в поле зрения, без стены между ними и в свете
## своего фонаря (без масла — только вплотную).
func _is_observed() -> bool:
	var chest := global_position + Vector3.UP * 1.3
	var space := get_world_3d().direct_space_state
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as Player
		if player == null or not player.is_alive() or player == _victim:
			continue
		var eye := player.global_position + Vector3.UP * 1.6
		var to := chest - eye
		var sight := data.dark_sight_range
		var loadout := player.get_loadout()
		var lantern := loadout.get_lantern()
		if lantern and loadout.get_oil_fraction() > 0.0:
			sight = maxf(sight, lantern.light_range)
		if to.length() > sight:
			continue
		var look := Basis.from_euler(Vector3(player.sync_pitch, player.sync_yaw, 0.0)) * Vector3.FORWARD
		if rad_to_deg(look.angle_to(to.normalized())) > data.view_half_angle:
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, chest, 1)).is_empty():
			return true
	return false


## Уйти в ближайшую нору.
func _go_home(reason: Leave) -> void:
	_leave_reason = reason
	_hole = _nearest_hole()
	_set_state(State.FLEE if reason == Leave.FLED else State.RETREAT)


## Ближайшая нора на своём этаже; подальше от жертвы — лучше.
func _nearest_hole() -> HorrorHole:
	var best: HorrorHole = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group(HorrorHole.GROUP):
		var hole := node as HorrorHole
		var point := hole.exit_position()
		if not hole.is_open() or absf(point.y - global_position.y) > 2.0:
			continue
		var score := global_position.distance_to(point)
		if is_instance_valid(target):
			score -= 0.4 * target.global_position.distance_to(point)
		if score < best_score:
			best_score = score
			best = hole
	return best


## Шаг к своей норе; дошёл — залезает. face_target — пятиться лицом к жертве.
func _walk_home(speed: float, delta: float, face_target: bool) -> Vector3:
	if not is_instance_valid(_hole):
		_hole = _nearest_hole()
		if _hole == null:
			left.emit(_leave_reason)
			queue_free()
			return Vector3.ZERO
	var point := _hole.exit_position()
	var flat := point - global_position
	flat.y = 0.0
	if flat.length() <= 0.6:
		_enter_hole()
		return Vector3.ZERO
	if face_target:
		return _navigate(point, speed, delta, target.global_position)
	return _navigate(point, speed, delta)


func _enter_hole() -> void:
	var facing := _hole.facing()
	var point := _hole.exit_position()
	global_position = Vector3(point.x, global_position.y, point.z)
	# Лицом в стену.
	rotation.y = atan2(facing.x, facing.z)
	_set_state(State.ENTER)


## Шаг по навмешу к точке. Без look_at моб поворачивается и идёт, куда смотрит;
## с look_at — идёт к точке, глядя на look_at (пятится).
func _navigate(point: Vector3, speed: float, delta: float, look_at_point: Variant = null) -> Vector3:
	_think_timer -= delta
	if _think_timer <= 0.0:
		_think_timer = 0.25
		_agent.target_position = point
	var next := _agent.get_next_path_position()
	var dir := next - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.0001 or _agent.is_navigation_finished():
		dir = point - global_position
		dir.y = 0.0
	dir = dir.normalized()
	if look_at_point != null:
		_turn_towards(look_at_point as Vector3, delta)
		return dir * speed
	_turn_towards(global_position + dir, delta)
	var forward := -global_basis.z
	return forward * speed * clampf(forward.dot(dir), 0.0, 1.0)


func _set_state(state: State) -> void:
	_state = state
	_timer = 0.0
	_think_timer = 0.0
	anim_state = state


func _turn_towards(point: Vector3, delta: float) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length_squared() < 0.0001:
		return
	rotation.y = rotate_toward(rotation.y, atan2(-to.x, -to.z), data.turn_speed * delta)


# --- Все пиры: картинка и звук ---

func _process(delta: float) -> void:
	_anim_time += delta
	if not multiplayer.is_server():
		var weight := 1.0 - exp(-interpolation_speed * delta)
		global_position = global_position.lerp(sync_position, weight)
		rotation.y = lerp_angle(rotation.y, sync_yaw, weight)
	# Из норы и в нору: модель едет сквозь пролом (чернота за стеной её прячет).
	var offset := Vector3.ZERO
	if anim_state == State.EMERGE:
		offset = hole_offset * (1.0 - smoothstep(0.0, 1.0, _anim_time / data.emerge_time))
	elif anim_state == State.ENTER:
		offset = Vector3(hole_offset.x, hole_offset.y, -hole_offset.z) \
			* smoothstep(0.0, 1.0, _anim_time / data.enter_time)
	_model.position = offset + Vector3.UP * _model_lift
	_flinch = move_toward(_flinch, 0.0, delta * 2.5)
	var shake := sin(Time.get_ticks_msec() * 0.06) * 0.04 if anim_state == State.GRAB else 0.0
	_model.rotation.x = -_flinch * 0.3
	_model.rotation.z = shake
	_update_steps()


## Шаги — по пройденному пути: замер — затихли.
func _update_steps() -> void:
	var moved := global_position.distance_to(_last_position)
	_last_position = global_position
	if anim_state in [State.EMERGE, State.ENTER, State.LISTEN, State.FREEZE] or moved > 2.0:
		return
	_step_left -= moved
	if _step_left <= 0.0:
		_step_left = step_length
		_step_sound.play()


## Хост → все: по мобу попали.
@rpc("authority", "call_local", "reliable")
func _play_hit() -> void:
	_flinch = 1.0
	_hit_sound.play()
	if _hit_fx:
		_hit_fx.play_confirmed()


func _apply_animation() -> void:
	_anim_started = true
	_anim_time = 0.0
	match anim_state:
		State.EMERGE, State.ENTER:
			_anim.play(crawl_animation, 0.15)
			_crawl_sound.play()
		State.STALK:
			_anim.play(stalk_animation, 0.3, data.stalk_speed / stalk_animation_speed)
		State.LISTEN:
			_anim.pause()
			_step_sound.stop()
			$Breath.play()
		State.FREEZE:
			# Замер посреди шага.
			_anim.pause()
		State.RETREAT:
			_anim.play(back_animation, 0.3, data.retreat_speed / back_animation_speed)
		State.SCREAM:
			_anim.play(scream_animation, 0.1)
			_scream_sound.play()
		State.CHARGE:
			_anim.play(run_animation, 0.1, data.charge_speed / run_animation_speed)
		State.GRAB:
			_anim.play(grab_animation, 0.1)
			_anim.seek(grab_pose_time, true)
			_anim.pause()
			_grab_sound.play()
		State.FLEE:
			_anim.play(run_animation, 0.1, data.flee_speed / run_animation_speed)
			_scream_sound.play()
		State.DRAG:
			_anim.play(stalk_animation, 0.3, data.drag_speed / stalk_animation_speed)
