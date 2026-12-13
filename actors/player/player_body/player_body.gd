class_name PlayerBody
extends Node3D
## Тело игрока от третьего лица: рыцарь KayKit с анимациями ходьбы.
## У владельца тело только отбрасывает тень (слой own_body).

const OWN_BODY_LAYER: int = 1 << 1

@export var locomotion_library: AnimationLibrary
@export var general_library: AnimationLibrary
## Скорости, на которых анимации ходьбы и бега не скользят, м/с.
@export var walk_anim_speed: float = 2.2
@export var run_anim_speed: float = 5.0
@export var blend_time: float = 0.2

var _current: StringName

@onready var _anim: AnimationPlayer = %AnimationPlayer


func _ready() -> void:
	_anim.add_animation_library("move", locomotion_library)
	_anim.add_animation_library("general", general_library)
	for anim_name in [&"move/Walking_A", &"move/Running_A", &"move/Jump_Idle", &"general/Idle_A"]:
		_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_play(&"general/Idle_A")


func set_first_person(enabled: bool) -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mesh.layers = OWN_BODY_LAYER if enabled else 1


func set_locomotion(speed: float, on_floor: bool) -> void:
	if not on_floor:
		_play(&"move/Jump_Idle")
		_anim.speed_scale = 1.0
	elif speed < 0.3:
		_play(&"general/Idle_A")
		_anim.speed_scale = 1.0
	elif speed < (walk_anim_speed + run_anim_speed) * 0.5:
		_play(&"move/Walking_A")
		_anim.speed_scale = speed / walk_anim_speed
	else:
		_play(&"move/Running_A")
		_anim.speed_scale = speed / run_anim_speed


func _play(anim_name: StringName) -> void:
	if _current != anim_name:
		_current = anim_name
		_anim.play(anim_name, blend_time)
