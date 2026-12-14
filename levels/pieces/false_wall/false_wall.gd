extends Node3D
## Фальш-стена тайника (с трещинами — подсказка). Рычаг вызывает open() на хосте:
## стена медленно уходит в пол и остаётся открытой. Синхронизатор раздаёт is_open.

@export var open_depth: float = 2.98
@export var open_time: float = 2.2
@export var is_open: bool = false:
	set(value):
		if is_open == value:
			return
		is_open = value
		if is_node_ready():
			_animate()

@onready var _wall: Node3D = %Wall
@onready var _sound: AudioStreamPlayer3D = %Sound


func _ready() -> void:
	_wall.position.y = -open_depth if is_open else 0.0


## Хост: открыть тайник.
func open() -> void:
	if multiplayer.is_server():
		is_open = true


func _animate() -> void:
	_sound.play()
	create_tween().tween_property(_wall, "position:y", -open_depth if is_open else 0.0, open_time) \
		.set_trans(Tween.TRANS_SINE)
