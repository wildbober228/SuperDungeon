extends Node3D
## Дверь на петле. Хост переключает is_open по сигналу Interactable,
## MultiplayerSynchronizer раздаёт состояние, у всех setter плавно поворачивает створку.

@export var open_angle: float = 95.0
@export var open_time: float = 0.6
@export var is_open: bool = false:
	set(value):
		if is_open == value:
			return
		is_open = value
		if is_node_ready():
			_animate()

var _tween: Tween

@onready var _hinge: Node3D = %Hinge
@onready var _interactable: Interactable = %Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)
	_hinge.rotation.y = _target_angle()
	_update_prompt()


func _on_interacted(_peer_id: int) -> void:
	if multiplayer.is_server():
		is_open = not is_open


func _animate() -> void:
	$Creak.pitch_scale = 0.9 if is_open else 0.75
	$Creak.play()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_hinge, "rotation:y", _target_angle(), open_time)
	_update_prompt()


func _target_angle() -> float:
	return deg_to_rad(open_angle) if is_open else 0.0


func _update_prompt() -> void:
	_interactable.prompt = "Закрыть" if is_open else "Открыть"
