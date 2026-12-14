class_name Projectile
extends Node3D
## Снаряд врага (стрела, сгусток магии). Появляется у всех пиров из одинаковых данных
## (ProjectileSpawner) и летит у каждого сам. В стены попадает у каждого сам,
## в игроков решает хост: шлёт удар владельцу игрока (PlayerCombat.incoming_attack),
## а всем — чем кончилось (_impact): отскок от меча или вспышка.
## Модель смотрит вдоль −Z.

@export var gravity_scale: float = 0.0
## Без попаданий исчезает через столько секунд.
@export var max_lifetime: float = 4.0
## Сколько торчит в стене или лежит после отскока, с. 0 — исчезает сразу.
@export var stick_time: float = 6.0
## Отскакивает от поднятого меча (стрела). false — гаснет вспышкой (магия).
@export var deflects: bool = true
## Разовый эффект в месте попадания (частицы). Можно пусто.
@export var impact_effect: PackedScene

var velocity: Vector3
var damage: float
var kind: int
var shooter_path: NodePath

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _age: float = 0.0
var _flying: bool = true
var _deflected: bool = false
var _done_at: float = -1.0

## Стук о стену (стрела). Можно без него.
@onready var _impact_sound: AudioStreamPlayer3D = get_node_or_null("%ImpactSound")


## Скорость, чтобы попасть из from в to (с поправкой на падение).
func aim_velocity(from: Vector3, to: Vector3, speed: float) -> Vector3:
	var flight := from.distance_to(to) / maxf(speed, 0.1)
	return (to - from).normalized() * speed + Vector3.UP * (0.5 * _gravity * gravity_scale * flight)


func _ready() -> void:
	_orient()


func _physics_process(delta: float) -> void:
	_age += delta
	if multiplayer.is_server() and ((_flying and _age > max_lifetime) or (_done_at >= 0.0 and _age >= _done_at)):
		queue_free()
		return
	if not _flying:
		return
	velocity += Vector3.DOWN * _gravity * (1.0 if _deflected else gravity_scale) * delta
	var from := global_position
	var to := from + velocity * delta
	# Игроков снаряд задевает, пока не отбит. Клиент только прячет его до ответа хоста.
	var mask := 1 if _deflected else 1 | 2
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = to
		_orient()
		return
	var player := hit.collider as Player
	if player == null:
		_stop(hit.position, true)
		return
	if not player.is_alive():
		global_position = to
		return
	_flying = false
	if not multiplayer.is_server():
		visible = false
		return
	EnemyCombat.projectile_hit(shooter_path, player, damage, kind)
	var bounce := Vector3.ZERO
	if deflects and _hits_raised_guard(player):
		bounce = (-velocity * 0.25).rotated(Vector3.UP, randf_range(-0.8, 0.8)) + Vector3.UP * 2.5
	_impact.rpc(hit.position, bounce)


## Хост: снаряд прилетел спереди в поднятый меч (догадка для картинки; урон решает владелец).
func _hits_raised_guard(player: Player) -> bool:
	if player.get_combat().state != PlayerCombat.State.BLOCK:
		return false
	var from_dir := -velocity
	from_dir.y = 0.0
	var forward := -player.global_basis.z
	return rad_to_deg(forward.angle_to(from_dir.normalized())) <= player.get_combat().rules.block_angle * 0.5


## Хост → все: попадание в игрока. bounce ≠ 0 — отскок от меча, иначе снаряд гаснет.
@rpc("authority", "call_local", "reliable")
func _impact(point: Vector3, bounce: Vector3) -> void:
	global_position = point
	if bounce != Vector3.ZERO:
		visible = true
		_flying = true
		_deflected = true
		velocity = bounce
		_done_at = _age + maxf(stick_time, 1.5)
		return
	# Вспышку от попадания в игрока отодвигаем от его лица, иначе она во весь экран.
	_stop(point - velocity.normalized() * 0.6, false)


func _stop(point: Vector3, stick: bool) -> void:
	_flying = false
	global_position = point
	_spawn_effect(point)
	# След гаснет, когда снаряд остановился (воткнутая стрела не дымит).
	for trail: GPUParticles3D in find_children("*", "GPUParticles3D", false, false):
		trail.emitting = false
	if _impact_sound:
		_impact_sound.play()
	if not stick or stick_time <= 0.0:
		visible = false
		# Чуть подождать: пусть вспышка и звук успеют у всех.
		_done_at = _age + 0.5
	else:
		_done_at = _age + stick_time


func _spawn_effect(point: Vector3) -> void:
	if impact_effect == null:
		return
	var effect := impact_effect.instantiate() as Node3D
	# Не в контейнер спавнера: эффект у каждого пира свой.
	get_parent().get_parent().add_child(effect)
	effect.global_position = point


func _orient() -> void:
	if velocity.length_squared() < 0.0001:
		return
	var up := Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.FORWARD
	look_at(global_position + velocity, up)
