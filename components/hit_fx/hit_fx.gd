class_name HitFx
extends Node
## Отклик тела на удар мечом: брызги (кровь, осколки кости), рана на теле, пятно на полу.
## Ставится в префаб врага (узел HitFx, родитель — тело). Только картинка у своего пира, по сети не ходит:
## атакующий показывает удар сразу в точке касания (play_predicted), остальные — когда хост
## засчитал урон (play_confirmed: со стороны ближайшего игрока). Подтверждение собственного
## предсказанного удара второй раз не рисуется.

## Слой рендера тел врагов: раны (декали) ложатся только на него, не на пол и не на стены.
const BODY_LAYER: int = 1 << 3
const SPLATTER_GROUP := &"hit_splatters"

## Брызги в точке удара (OneShotEffect), смотрят по нормали наружу.
@export var burst_scene: PackedScene
## Рана на теле (декаль): остаётся на враге, пока он жив.
@export var wound_scene: PackedScene
## Пятно на полу за врагом.
@export var splatter_scene: PackedScene
@export var max_wounds: int = 6
## Пятен на весь мир не больше этого: старые исчезают.
@export var max_splatters: int = 60
## Брызги летят от атакующего: пятно ложится на пол на таком расстоянии за точкой удара, м.
@export var splatter_throw := Vector2(0.4, 1.3)
## Предсказанный удар ждёт подтверждения хоста столько секунд.
@export var predict_window: float = 0.6

var _predicted_at: float = -INF
var _wounds: Array[Node3D] = []

@onready var _body: Node3D = get_parent() as Node3D


static func of(node: Node) -> HitFx:
	return node.get_node_or_null("HitFx") as HitFx if node else null


## Атакующий: меч коснулся тела в point, normal — наружу из тела (к атакующему).
func play_predicted(point: Vector3, normal: Vector3) -> void:
	_predicted_at = Time.get_ticks_msec() / 1000.0
	_play(point, normal)


## Хост засчитал урон (у всех пиров). Свой удар уже нарисован.
func play_confirmed() -> void:
	if Time.get_ticks_msec() / 1000.0 - _predicted_at < predict_window:
		return
	var hurtbox := _body.get_node_or_null("%Hurtbox") as Hurtbox
	var center := hurtbox.get_aim_point() if hurtbox else _body.global_position + Vector3.UP * 1.2
	var normal := -_body.global_basis.z
	var nearest := INF
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as Node3D
		var to := player.global_position + Vector3.UP * 1.4 - center
		if to.length() < nearest:
			nearest = to.length()
			normal = to.normalized()
	_play(center + normal * 0.3, normal)


func _play(point: Vector3, normal: Vector3) -> void:
	if normal.length_squared() < 0.0001:
		normal = Vector3.BACK
	normal = normal.normalized()
	var root := _effects_root()
	if burst_scene:
		var burst := burst_scene.instantiate() as Node3D
		root.add_child(burst)
		burst.global_transform = Transform3D(_basis_along(normal, Vector3.BACK), point)
	if wound_scene:
		_add_wound(point, normal)
	if splatter_scene:
		_add_splatter(point, normal, root)


## Рана: декаль проецируется вдоль −Y, поэтому её Y смотрит наружу из тела.
func _add_wound(point: Vector3, normal: Vector3) -> void:
	var wound := wound_scene.instantiate() as Node3D
	_body.add_child(wound)
	var basis := _basis_along(normal, Vector3.UP).rotated(normal, randf() * TAU)
	# Точка касания — на капсуле попадания, а она толще тела: рану сдвигаем внутрь.
	wound.global_transform = Transform3D(basis, point - normal * 0.15)
	_wounds.append(wound)
	while _wounds.size() > max_wounds:
		var old: Node3D = _wounds.pop_front()
		if is_instance_valid(old):
			old.queue_free()


## Пятно на полу за врагом (по ходу удара).
func _add_splatter(point: Vector3, normal: Vector3, root: Node) -> void:
	var away := -normal
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.FORWARD
	var at := point + away * randf_range(splatter_throw.x, splatter_throw.y)
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 3.0, 1)
	var hit := _body.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var splatter := splatter_scene.instantiate() as Node3D
	root.add_child(splatter)
	splatter.global_position = (hit["position"] as Vector3) + Vector3.UP * 0.05
	var all := get_tree().get_nodes_in_group(SPLATTER_GROUP)
	if all.size() > max_splatters:
		all[0].queue_free()


## Базис, у которого ось Y (wanted_axis = UP) или Z (BACK) смотрит вдоль dir.
static func _basis_along(dir: Vector3, wanted_axis: Vector3) -> Basis:
	return Basis(Quaternion(wanted_axis, dir.normalized()))


func _effects_root() -> Node:
	var enemies := get_tree().get_first_node_in_group("enemies_root")
	return enemies.get_parent() if enemies else _body.get_parent()
