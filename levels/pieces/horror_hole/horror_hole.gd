class_name HorrorHole
extends StaticBody3D
## Нора хоррор-моба: пролом в стене, из которого он вылезает и в который уходит.
## Ставится в уровне вместо куска стены, лицом (+Z) в комнату. Нора в части замка замуровывается,
## когда поднят флаг этой части: вместо пролома — целая стена (узел Sealed), моб ею не пользуется.

const GROUP := &"horror_holes"

var _part: CastlePart

@onready var _exit: Marker3D = $Exit
@onready var _scrape: AudioStreamPlayer3D = $Scrape
@onready var _model: Node3D = $Model
@onready var _void: Node3D = $Void
@onready var _sealed: Node3D = $Sealed


func _ready() -> void:
	add_to_group(GROUP)
	_part = CastlePart.part_of(self)
	GameState.liberated_changed.connect(_update_seal)
	_update_seal()


## Открыта ли нора (часть не освобождена).
func is_open() -> bool:
	return _part == null or not _part.is_liberated()


## Точка на полу перед норой: здесь моб встаёт на ноги.
func exit_position() -> Vector3:
	return _exit.global_position


## Хост → все: в стене скребётся — моб скоро вылезет отсюда.
@rpc("authority", "call_local", "reliable")
func play_scrape() -> void:
	_scrape.play()


## Куда смотрит нора (в комнату).
func facing() -> Vector3:
	return global_basis.z


func _update_seal() -> void:
	var open := is_open()
	_model.visible = open
	_void.visible = open
	_sealed.visible = not open
