class_name PlayerBody
extends Node3D
## Тело игрока от третьего лица: рыцарь KayKit с анимациями ходьбы и боя.
## У владельца тело только отбрасывает тень (слой own_body).

const OWN_BODY_LAYER: int = 1 << 1

@export var locomotion_library: AnimationLibrary
@export var general_library: AnimationLibrary
@export var combat_library: AnimationLibrary
## Скорости, на которых анимации ходьбы и бега не скользят, м/с.
@export var walk_anim_speed: float = 2.2
@export var run_anim_speed: float = 5.0
@export var blend_time: float = 0.2
## Сколько длится удар у чужих, с (как WeaponData.attack_duration).
@export var attack_time: float = 0.8

var _current: StringName
var _first_person: bool = false
var _last_swing: int = 0
var _attack_left: float = 0.0

@onready var _anim: AnimationPlayer = %AnimationPlayer
@onready var _sword: Node3D = %Sword
@onready var _held: Node3D = %HeldItem


func _ready() -> void:
	_anim.add_animation_library("move", locomotion_library)
	_anim.add_animation_library("general", general_library)
	_anim.add_animation_library("combat", combat_library)
	for anim_name in [&"move/Walking_A", &"move/Running_A", &"move/Jump_Idle", &"general/Idle_A", &"combat/Melee_Blocking"]:
		_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_play(&"general/Idle_A")


func set_first_person(enabled: bool) -> void:
	_first_person = enabled
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if enabled \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mesh.layers = OWN_BODY_LAYER if enabled else 1


## Крупный лут в руках: меч прячем, предмет держим перед грудью. null — снова меч.
func set_held_item(item: ItemData) -> void:
	for child in _held.get_children():
		child.queue_free()
	_sword.visible = item == null
	if item:
		_held.add_child(item.model_scene.instantiate())
		set_first_person(_first_person)


## Каждый кадр: ходьба, поверх неё — состояние боя (PlayerCombat.State) и новые удары.
func update_animation(speed: float, on_floor: bool, combat_state: int, swing_count: int, delta: float) -> void:
	if swing_count != _last_swing:
		_last_swing = swing_count
		if combat_state == PlayerCombat.State.ATTACK:
			var attack := &"combat/Melee_2H_Attack_Slice" if swing_count % 2 == 1 else &"combat/Melee_2H_Attack_Chop"
			_attack_left = attack_time
			_play(attack, 0.08, _anim.get_animation(attack).length / attack_time)
	# Удар у чужих доигрывается, пока его не прервал блок (или клинч, оглушение, смерть).
	if combat_state != PlayerCombat.State.IDLE and combat_state != PlayerCombat.State.ATTACK:
		_attack_left = 0.0
	if _attack_left > 0.0:
		_attack_left -= delta
		return
	match combat_state:
		PlayerCombat.State.BLOCK, PlayerCombat.State.CLINCH:
			_play(&"combat/Melee_Blocking", 0.1)
			return
		PlayerCombat.State.STUNNED, PlayerCombat.State.GRABBED:
			_play(&"general/Hit_B", 0.05)
			return
		PlayerCombat.State.DEAD:
			_play(&"general/Death_A", 0.1)
			return
	_set_locomotion(speed, on_floor)


func _set_locomotion(speed: float, on_floor: bool) -> void:
	if not on_floor:
		_play(&"move/Jump_Idle")
	elif speed < 0.3:
		_play(&"general/Idle_A")
	elif speed < (walk_anim_speed + run_anim_speed) * 0.5:
		_play(&"move/Walking_A", blend_time, speed / walk_anim_speed)
	else:
		_play(&"move/Running_A", blend_time, speed / run_anim_speed)


func _play(anim_name: StringName, blend: float = blend_time, speed: float = 1.0) -> void:
	if _current != anim_name:
		_current = anim_name
		_anim.play(anim_name, blend)
	_anim.speed_scale = speed
