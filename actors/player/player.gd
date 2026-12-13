class_name Player
extends CharacterBody3D
## Игрок от первого лица. Владелец (multiplayer authority, имя ноды = peer_id) двигает
## себя сам и пишет состояние в sync_*; остальные пиры плавно догоняют его.

const LOOK_LIMIT: float = 1.45

@export var stats: PlayerStats
@export var interpolation_speed: float = 15.0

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

@onready var _head: Node3D = %Head
@onready var _camera: Camera3D = %Camera
@onready var _body: PlayerBody = %Body
@onready var _view_model: Node3D = %ViewModel
@onready var _interact_ray: RayCast3D = %InteractRay
@onready var _name_label: Label3D = %NameLabel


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
	# Место спавна уже записано в sync_* из данных хоста (main.gd, spawn_function).
	global_position = sync_position
	rotation.y = sync_yaw
	if local:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		set_physics_process(false)
	Events.player_spawned.emit(name.to_int())


func _exit_tree() -> void:
	Events.player_despawned.emit(name.to_int())


func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		rotate_y(-motion.screen_relative.x * stats.mouse_sensitivity)
		_head.rotation.x = clampf(_head.rotation.x - motion.screen_relative.y * stats.mouse_sensitivity, -LOOK_LIMIT, LOOK_LIMIT)
	elif event.is_action_pressed("interact") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var target := get_interact_target()
		if target:
			target.request_interact()


## То, на что игрок сейчас смотрит (для подсказки в HUD).
func get_interact_target() -> Interactable:
	if _interact_ray.is_colliding():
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
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif controls and Input.is_action_just_pressed("jump"):
		velocity.y = stats.jump_velocity
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if controls else Vector2.ZERO
	var direction := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var speed := stats.sprint_speed if controls and Input.is_action_pressed("sprint") else stats.walk_speed
	var accel := stats.acceleration * (1.0 if is_on_floor() else stats.air_control) * delta
	velocity.x = move_toward(velocity.x, direction.x * speed, accel)
	velocity.z = move_toward(velocity.z, direction.z * speed, accel)
	move_and_slide()
	sync_position = global_position
	sync_yaw = rotation.y
	sync_pitch = _head.rotation.x
	move_speed = Vector2(velocity.x, velocity.z).length()
	grounded = is_on_floor()


func _process(delta: float) -> void:
	if not is_multiplayer_authority():
		var weight := 1.0 - exp(-interpolation_speed * delta)
		global_position = global_position.lerp(sync_position, weight)
		rotation.y = lerp_angle(rotation.y, sync_yaw, weight)
		_head.rotation.x = lerpf(_head.rotation.x, sync_pitch, weight)
	_body.set_locomotion(move_speed, grounded)
	if _view_model.visible:
		_view_model.update_motion(move_speed, grounded, delta)
