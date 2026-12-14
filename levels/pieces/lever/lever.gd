extends Node3D
## Рычаг на стене. E — хост дёргает рычаг (один раз) и вызывает open() у цели (target):
## фальш-стены, решётки, двери. Синхронизатор раздаёт pulled.

@export var target: NodePath
@export var pulled: bool = false:
	set(value):
		if pulled == value:
			return
		pulled = value
		if is_node_ready():
			_animate()

@onready var _handle: Node3D = %Handle
@onready var _interactable: Interactable = %Interactable
@onready var _sound: AudioStreamPlayer3D = %Sound


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)
	_handle.rotation.x = _angle()
	_update_prompt()


func _on_interacted(_peer_id: int) -> void:
	if not multiplayer.is_server() or pulled:
		return
	pulled = true
	var node := get_node_or_null(target)
	if node and node.has_method("open"):
		node.open()


func _angle() -> float:
	return deg_to_rad(-45.0 if pulled else 45.0)


func _animate() -> void:
	_sound.play()
	create_tween().tween_property(_handle, "rotation:x", _angle(), 0.25).set_trans(Tween.TRANS_BACK)
	_update_prompt()


func _update_prompt() -> void:
	# Дёрнутый рычаг больше не подсвечивается.
	_interactable.set_deferred("collision_layer", 0 if pulled else 32)
