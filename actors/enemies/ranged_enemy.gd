class_name RangedEnemy
extends Enemy
## Стрелок (скелет-лучник, скелет-маг). Держит цель на расстоянии data.keep_range: дальше или
## без прямой видимости — подходит по навмешу, ближе — пятится, глядя на цель. Замах
## (натяжение тетивы, заклинание) виден всем, в конце хост выпускает снаряд из Muzzle.
## В клинч не вступает и места в очереди ударов ближнего боя не занимает.

@export var projectile_scene: PackedScene
## Откуда вылетает снаряд (Marker3D в префабе).
@export var muzzle: Marker3D
## Во время замаха следит за целью с такой долей скорости поворота.
@export var aim_turn_multiplier: float = 0.8

var _shot_ready_in: float = 0.0
var _sight: bool = false
var _sight_timer: float = 0.0
var _charge_energy: float = 0.0

# Телеграф замаха (у мага): свет и частицы разгораются за data.windup. Можно без них.
@onready var _charge_light: OmniLight3D = get_node_or_null("%ChargeLight")
@onready var _charge_particles: GPUParticles3D = get_node_or_null("%ChargeParticles")
## Стрела на тетиве, видна во время натяжения (у лучника).
@onready var _nocked: Node3D = get_node_or_null("%Nocked")
@onready var _shoot_sound: AudioStreamPlayer3D = get_node_or_null("%ShootSound")


func _ready() -> void:
	super._ready()
	if muzzle == null:
		muzzle = get_node_or_null("%Muzzle") as Marker3D
	if _charge_light:
		_charge_energy = _charge_light.light_energy
		_charge_light.visible = false
	if _nocked:
		_nocked.visible = false


func is_winding_up_at(_player: Player) -> bool:
	return false


func _physics_process(delta: float) -> void:
	if multiplayer.is_server():
		_shot_ready_in -= delta
		_sight_timer -= delta
	super._physics_process(delta)


func _chase(delta: float) -> Vector3:
	if not _keep_target():
		return Vector3.ZERO
	if _sight_timer <= 0.0:
		_sight_timer = 0.25
		_sight = EnemyCombat.has_sight(self, _target)
	var to := _target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if _sight and dist < data.keep_range.x:
		var back := _retreat_direction(-to.normalized())
		if back != Vector3.ZERO:
			_set_state(State.RETREAT)
			_turn_towards(_target.global_position, delta)
			return back * data.move_speed * data.retreat_speed_multiplier
		# Пятиться некуда (угол, стена) — стреляет в упор.
	if _sight and dist <= data.keep_range.y:
		_set_state(State.HOLD)
		_turn_towards(_target.global_position, delta)
		if _shot_ready_in <= 0.0 and _angle_to(_target.global_position) < 15.0 \
				and _target.get_combat().state != PlayerCombat.State.CLINCH:
			_set_state(State.WINDUP)
		return Vector3.ZERO
	_set_state(State.CHASE)
	return _navigate_to(_target.global_position, delta)


## Куда можно отступить на пару метров (по навмешу): прямо назад или чуть вбок.
func _retreat_direction(away: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	for angle: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var dir := away.rotated(Vector3.UP, angle)
		var probe := global_position + dir * 1.5
		var closest := NavigationServer3D.map_get_closest_point(map, probe)
		if Vector2(closest.x - probe.x, closest.z - probe.z).length() < 0.25:
			return dir
	return Vector3.ZERO


func _update_windup(delta: float) -> void:
	if not _target_valid():
		_set_state(State.IDLE)
		return
	_turn_towards(_target.global_position, delta * aim_turn_multiplier)
	# Игрок в клинче — держит натянутым и ждёт.
	if _timer < data.windup or _target.get_combat().state == PlayerCombat.State.CLINCH:
		return
	_set_state(State.RECOVER)
	_shot_ready_in = data.recovery + data.shot_cooldown
	_shoot()


func _shoot() -> void:
	var spawner := ProjectileSpawner.of(get_tree())
	if spawner == null or projectile_scene == null:
		return
	var origin := muzzle.global_position if muzzle else global_position + Vector3.UP * 1.3
	# Целится в грудь, куда цель стоит сейчас: сбоку от стрелы можно уйти.
	var aim := _target.global_position + Vector3.UP * 1.25
	spawner.launch(projectile_scene, origin, aim, data.projectile_speed, self, data.damage, data.attack_kind)


# --- Все пиры: телеграф ---

func _process(delta: float) -> void:
	super._process(delta)
	var charging := anim_state == State.WINDUP
	if _charge_light:
		var k := clampf(_anim_time / data.windup, 0.0, 1.0) if charging else 0.0
		_charge_light.visible = k > 0.0
		_charge_light.light_energy = _charge_energy * k * k * (0.85 + 0.15 * sin(_anim_time * 40.0))
	if _charge_particles:
		_charge_particles.emitting = charging
	if _nocked:
		_nocked.visible = charging


func _apply_animation() -> void:
	super._apply_animation()
	if anim_state == State.RECOVER and _shoot_sound:
		_shoot_sound.play()
