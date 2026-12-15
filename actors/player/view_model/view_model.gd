class_name ViewModel
extends Node3D
## Руки с мечом от первого лица. Анимации боя — из glb (tools/blender/viewmodel_build.py):
## idle, swing_a, swing_b, block, block_hit, clinch, guard_broken.
## Сверху скрипт добавляет отставание от мыши, покачивание в такт шагам и инерцию.

const VIEWMODEL_LAYER: int = 1 << 2

## Отставание меча от мыши: тяжёлый клинок догоняет взгляд.
@export var sway_amount: float = 0.0016
@export var sway_max: float = 0.07
@export var sway_return: float = 5.0
## Покачивание рук в такт шагам (камера качается сама, это добавка сверху), м.
@export var bob_amount: float = 0.012
## Насколько меч отстаёт при разгоне и торможении, м на м/с.
@export var inertia_amount: float = 0.014
@export var inertia_max: float = 0.05
## Наклон меча при движении вбок, градусы на м/с.
@export var strafe_tilt_degrees: float = 2.5
## Длина анимации удара в glb, с (скорость подгоняется под WeaponData.attack_duration).
@export var swing_animation_length: float = 0.8
## Пауза анимации при попадании: меч «вязнет» в цели.
@export var hit_stop_time: float = 0.07
@export var hit_stop_speed: float = 0.08
## Шейдер «поверх стен» (виден только владельцу, поэтому подмена материалов — здесь).
@export var viewmodel_shader: Shader

@export_group("Крупный лут в руках")
## Где держим предмет: расстояние перед камерой и насколько верх предмета ниже взгляда, м.
@export var held_distance: float = 0.72
@export var held_top_drop: float = 0.24
## Наклон предмета к камере, градусы.
@export var held_tilt_degrees: float = 12.0

@export_group("След клинка")
## Сколько живёт отрезок следа, с.
@export var trail_lifetime: float = 0.14
## От какой до какой точки клинка тянется след (вдоль клинка, м от гарды).
@export var trail_from: float = 0.25
@export var trail_to: float = 0.98
@export var trail_alpha: float = 0.45

var _rest_position: Vector3
var _rest_rotation: Vector3
var _sway := Vector2.ZERO
var _bob_weight: float = 0.0
var _smooth_velocity := Vector3.ZERO
var _attack_speed: float = 1.0
var _state: int = 0
var _kick_time := 0.0
var _kick_strength := 0.0
var _hit_stop_left: float = 0.0
var _attack_time: float = -1.0
var _hit_start: float = 0.26
var _hit_end: float = 0.42
## Отрезки следа: [время, база, острие] в осях вьюмодели.
var _trail: Array = []
var _blade: MeshInstance3D
var _held_rest := Vector3.ZERO

@onready var _pivot: Node3D = %Pivot
@onready var _anim: AnimationPlayer = find_children("*", "AnimationPlayer", true, false)[0]
@onready var _trail_mesh: ImmediateMesh = (%Trail as MeshInstance3D).mesh as ImmediateMesh
@onready var _held: Node3D = %HeldItem


func _ready() -> void:
	_rest_position = _pivot.position
	_rest_rotation = _pivot.rotation
	# Руки и меч не отбрасывают и не принимают тени: иначе на них ложится тень своего тела.
	# Слой viewmodel: луна его не освещает (иначе меч светится в комнатах без окон),
	# подсвечивает только свой FillLight. Материалы из glb (плоские цвета) переносим
	# в шейдер, который рисует руки поверх стен.
	for mesh: MeshInstance3D in _pivot.find_children("*", "MeshInstance3D", true, false):
		if String(mesh.name).contains("longsword"):
			_blade = mesh
		mesh.layers = VIEWMODEL_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			var material := ShaderMaterial.new()
			material.shader = viewmodel_shader
			material.set_shader_parameter("albedo", source.albedo_color)
			material.set_shader_parameter("metallic", source.metallic)
			material.set_shader_parameter("roughness", source.roughness)
			mesh.set_surface_override_material(i, material)
	for anim_name in [&"idle", &"clinch"]:
		_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_anim.animation_finished.connect(_on_animation_finished)
	_anim.play(&"idle")


func set_attack_timing(duration: float, hit_start: float, hit_end: float) -> void:
	_attack_speed = swing_animation_length / maxf(duration, 0.05)
	_hit_start = hit_start
	_hit_end = hit_end


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventMouseMotion:
		_sway -= (event as InputEventMouseMotion).screen_relative * sway_amount


## Крупный лут в руках: меч убираем, предмет держим внизу кадра. null — снова меч.
func set_held_item(item: ItemData) -> void:
	for child in _held.get_children():
		child.queue_free()
	_pivot.visible = item == null
	_held.visible = item != null
	if item == null:
		return
	var model := item.model_scene.instantiate() as Node3D
	_held.add_child(model)
	# Как меч: без теней, на слое viewmodel — его подсвечивает FillLight, луна не трогает.
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = VIEWMODEL_LAYER
	# Модель стоит низом на нуле: опускаем её так, чтобы верх был чуть ниже взгляда.
	var height := (item.shape as BoxShape3D).size.y if item.shape is BoxShape3D else 0.3
	_held_rest = Vector3(0.0, -held_top_drop - height + item.hold_lift, -held_distance)
	_held.position = _held_rest
	_held.rotation = Vector3(deg_to_rad(held_tilt_degrees), 0.0, 0.0)


# --- Бой: вызывает игрок по сигналам PlayerCombat ---

func play_attack(swing: int) -> void:
	_play(&"swing_a" if swing % 2 == 1 else &"swing_b", 0.06, _attack_speed)
	_attack_time = 0.0


func set_combat_state(state: int) -> void:
	var previous := _state
	_state = state
	if state != PlayerCombat.State.ATTACK:
		_kick_time = 0.0
		_hit_stop_left = 0.0
		_anim.speed_scale = 1.0
		_attack_time = -1.0
	match state:
		PlayerCombat.State.IDLE:
			_play(&"idle", 0.3)
		PlayerCombat.State.BLOCK:
			if previous != PlayerCombat.State.CLINCH:
				_play(&"block", 0.08)
			else:
				_play(&"block_hit", 0.1)
		PlayerCombat.State.CLINCH:
			_play(&"clinch", 0.1)
		PlayerCombat.State.STUNNED:
			_play(&"guard_broken", 0.05)
		PlayerCombat.State.DEAD:
			_play(&"guard_broken", 0.1)


func play_block_hit() -> void:
	if _state == PlayerCombat.State.BLOCK:
		_play(&"block_hit", 0.03)


func hit_stop(shielded: bool) -> void:
	_hit_stop_left = hit_stop_time
	_kick_strength = 1.0 if shielded else 0.45
	_kick_time = 0.18


func _play(anim_name: StringName, blend: float, speed: float = 1.0) -> void:
	_anim.play(anim_name, blend, speed)
	if _anim.current_animation == anim_name:
		_anim.seek(0.0, true)


func _on_animation_finished(anim_name: StringName) -> void:
	# Сбитый блок и удар без продолжения возвращаются в покой сами.
	if anim_name == &"guard_broken" and _state == PlayerCombat.State.IDLE:
		_play(&"idle", 0.3)


# --- Движение: вызывает игрок каждый кадр ---

## local_velocity — скорость в осях игрока, step_phase — фаза шагов камеры.
func update_motion(local_velocity: Vector3, on_floor: bool, step_phase: float, delta: float) -> void:
	_update_trail(delta)
	if _hit_stop_left > 0.0:
		_hit_stop_left -= delta
		_anim.speed_scale = hit_stop_speed if _hit_stop_left > 0.0 else 1.0
	_sway = _sway.limit_length(sway_max).lerp(Vector2.ZERO, 1.0 - exp(-sway_return * delta))
	var speed := Vector2(local_velocity.x, local_velocity.z).length()
	_bob_weight = lerpf(_bob_weight, clampf(speed / 3.2, 0.0, 1.6) if on_floor and speed > 0.3 else 0.0, 1.0 - exp(-8.0 * delta))
	# Руки чуть запаздывают за шагом камеры: фаза со сдвигом.
	var lag_phase := step_phase - 0.5
	var bob := Vector3(cos(lag_phase) * bob_amount * 0.6, -(1.0 - absf(sin(lag_phase))) * bob_amount, 0.0) * _bob_weight
	# Инерция: меч отстаёт от изменения скорости.
	_smooth_velocity = _smooth_velocity.lerp(local_velocity, 1.0 - exp(-5.0 * delta))
	var inertia := ((_smooth_velocity - local_velocity) * inertia_amount).limit_length(inertia_max)
	_pivot.position = _rest_position + Vector3(_sway.x, -_sway.y, 0.0) + bob + Vector3(inertia.x, inertia.y * 0.5, inertia.z)
	var tilt := deg_to_rad(strafe_tilt_degrees) * clampf(-local_velocity.x, -3.0, 3.0)
	_pivot.rotation = _rest_rotation + Vector3(0.0, 0.0, tilt)
	# Визуальный отскок не двигает камеру и область попадания.
	if _kick_time > 0.0:
		_kick_time = maxf(0.0, _kick_time - delta)
		var t := 1.0 - _kick_time / 0.18
		var kick := _kick_strength * sin(PI * t) * (1.0 - t) * 1.7
		_pivot.position.z += 0.065 * kick
		_pivot.rotation.x += deg_to_rad(6.0) * kick
	if _held.visible:
		_held.position = _held_rest + Vector3(_sway.x, -_sway.y, 0.0) * 0.6 + bob * 1.5 + Vector3(inertia.x, inertia.y * 0.5, inertia.z)


# --- След клинка: полоса за клинком в окне удара (в осях вьюмодели, поэтому не мажется от поворота камеры) ---

func _update_trail(delta: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _attack_time >= 0.0:
		_attack_time += delta * (_anim.speed_scale if _hit_stop_left > 0.0 else 1.0)
		if _attack_time > _hit_end + 0.08:
			_attack_time = -1.0
		elif _attack_time >= _hit_start - 0.06 and _blade:
			var to_local := global_transform.affine_inverse() * _blade.global_transform
			_trail.append([now, to_local * Vector3(0.0, trail_from, 0.0), to_local * Vector3(0.0, trail_to, 0.0)])
	while not _trail.is_empty() and now - float(_trail[0][0]) > trail_lifetime:
		_trail.pop_front()
	_trail_mesh.clear_surfaces()
	if _trail.size() < 2:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for sample: Array in _trail:
		var fade := 1.0 - (now - float(sample[0])) / trail_lifetime
		_trail_mesh.surface_set_color(Color(1.0, 1.0, 1.0, 0.0))
		_trail_mesh.surface_add_vertex(sample[1])
		_trail_mesh.surface_set_color(Color(1.0, 1.0, 1.0, trail_alpha * fade))
		_trail_mesh.surface_add_vertex(sample[2])
	_trail_mesh.surface_end()
