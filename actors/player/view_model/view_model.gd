extends Node3D
## Руки с мечом от первого лица: покачивание от мыши и боб при ходьбе.
## Анимации удара и блока — этап 2.

const VIEWMODEL_LAYER: int = 1 << 2

@export var idle_animation: StringName = &"Animation"
@export var sway_amount: float = 0.0012
@export var sway_max: float = 0.05
@export var sway_return: float = 8.0
@export var bob_amount: float = 0.018
## Шагов в секунду на скорости 4 м/с.
@export var bob_frequency: float = 1.8

var _rest_position: Vector3
var _sway := Vector2.ZERO
var _bob_phase: float = 0.0
var _bob_weight: float = 0.0

@onready var _pivot: Node3D = %Pivot


func _ready() -> void:
	_rest_position = _pivot.position
	# Руки и меч не отбрасывают и не принимают тени: иначе на них ложится тень своего тела.
	# Слой viewmodel: луна его не освещает (иначе меч светится в комнатах без окон),
	# подсвечивает только свой FillLight.
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.layers = VIEWMODEL_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if material:
				material = material.duplicate()
				material.disable_receive_shadows = true
				mesh.set_surface_override_material(i, material)
	var players := find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		(players[0] as AnimationPlayer).play(idle_animation)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventMouseMotion:
		_sway -= (event as InputEventMouseMotion).screen_relative * sway_amount


## Вызывает игрок каждый кадр.
func update_motion(speed: float, on_floor: bool, delta: float) -> void:
	_sway = _sway.limit_length(sway_max).lerp(Vector2.ZERO, 1.0 - exp(-sway_return * delta))
	var moving := on_floor and speed > 0.3
	_bob_weight = lerpf(_bob_weight, 1.0 if moving else 0.0, 1.0 - exp(-10.0 * delta))
	_bob_phase += delta * bob_frequency * TAU * (speed / 4.0)
	var bob := Vector3(cos(_bob_phase * 0.5) * bob_amount, -absf(sin(_bob_phase * 0.5)) * bob_amount, 0.0) * _bob_weight
	_pivot.position = _rest_position + Vector3(_sway.x, -_sway.y, 0.0) + bob
