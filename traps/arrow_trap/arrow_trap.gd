extends Trap
## Нажимная плита и стрелы из стены: игрок наступил — щелчок, через warn_time из каждой
## бойницы (дочерние Marker3D «Emitter*», смотрят вдоль −Z) летит стрела в грудь над плитой.
## Стрелу можно отбить и закрыть блоком, как стрелу лучника.

enum Phase { IDLE, ARMED, COOLDOWN }

@export var arrow_scene: PackedScene
## Насколько плита утапливается, м.
@export var press_depth: float = 0.035

@export var pressed: bool = false:
	set(value):
		pressed = value
		if is_node_ready():
			_plate.position.y = -press_depth if value else 0.0
			if value:
				_click_sound.play()

var _phase: Phase = Phase.IDLE
var _timer: float = 0.0

@onready var _plate: Node3D = %Plate
@onready var _trigger: Area3D = %Trigger
@onready var _click_sound: AudioStreamPlayer3D = %ClickSound


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_timer -= delta
	match _phase:
		Phase.IDLE:
			if Trap.has_player(_trigger):
				_phase = Phase.ARMED
				_timer = data.warn_time
				pressed = true
		Phase.ARMED:
			if _timer <= 0.0:
				_phase = Phase.COOLDOWN
				_timer = data.cooldown
				_shoot()
		Phase.COOLDOWN:
			if _timer <= 0.0 and not Trap.has_player(_trigger):
				_phase = Phase.IDLE
				pressed = false


func _shoot() -> void:
	var spawner := ProjectileSpawner.of(get_tree())
	if spawner == null:
		return
	for child in get_children():
		if child is Marker3D:
			var emitter := child as Marker3D
			var target := _plate.global_position + Vector3.UP * 1.3 \
				+ emitter.global_basis.x * randf_range(-0.15, 0.15)
			spawner.launch(arrow_scene, emitter.global_position, target, data.projectile_speed, self,
				data.damage, CombatRules.AttackKind.ARROW)
