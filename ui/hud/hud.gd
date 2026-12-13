extends CanvasLayer
## HUD: прицел, подсказка взаимодействия, полоски HP и выносливости, полоса клинча,
## красная виньетка при уроне, надпись смерти, отладочная строка (F3).

## Как быстро светлый «след» на полоске HP догоняет здоровье, доля в секунду.
@export var trail_speed: float = 1.5
## Вспышка виньетки на 1 ед. урона и её затухание в секунду.
@export var flash_per_damage: float = 0.025
@export var flash_decay: float = 1.6
## Ниже этой доли HP виньетка пульсирует.
@export var low_hp_fraction: float = 0.3

var _local_player: Player
var _flash: float = 0.0
var _hp_fraction: float = 1.0

@onready var _prompt: Label = %Prompt
@onready var _debug: Label = %Debug
@onready var _hp_bar: ProgressBar = %HpBar
@onready var _hp_trail: ProgressBar = %HpTrail
@onready var _stamina_bar: ProgressBar = %StaminaBar
@onready var _clinch_bar: ProgressBar = %ClinchBar
@onready var _clinch_label: Label = %ClinchLabel
@onready var _death_label: Label = %DeathLabel
@onready var _vignette: ShaderMaterial = (%Vignette as ColorRect).material as ShaderMaterial


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_overlay"):
		_debug.visible = not _debug.visible


func _process(delta: float) -> void:
	var player := _find_local_player()
	var target := player.get_interact_target() if player else null
	_prompt.text = "[E] %s" % target.prompt if target else ""
	if _debug.visible:
		_debug.text = "FPS %d   пинг %d мс   игроков %d" % [Engine.get_frames_per_second(), Net.get_ping_ms(), Net.players.size()]
	_hp_trail.value = move_toward(_hp_trail.value, _hp_bar.value, _hp_bar.max_value * trail_speed * delta * 0.5) \
		if _hp_trail.value > _hp_bar.value else _hp_bar.value
	_flash = maxf(_flash - flash_decay * delta, 0.0)
	var pulse := 0.0
	if _hp_fraction > 0.0 and _hp_fraction < low_hp_fraction:
		pulse = (0.25 + 0.15 * sin(Time.get_ticks_msec() * 0.006)) * (1.0 - _hp_fraction / low_hp_fraction)
	_vignette.set_shader_parameter("intensity", clampf(maxf(_flash, pulse), 0.0, 1.0))


func _find_local_player() -> Player:
	if is_instance_valid(_local_player):
		return _local_player
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority():
			_bind(node as Player)
			return _local_player
	return null


func _bind(player: Player) -> void:
	_local_player = player
	var health := player.get_health()
	var stamina := player.get_stamina()
	var combat := player.get_combat()
	health.changed.connect(_on_hp_changed)
	health.damaged.connect(_on_damaged)
	stamina.changed.connect(_on_stamina_changed)
	combat.clinch_progress_changed.connect(_on_clinch_progress)
	combat.state_changed.connect(_on_combat_state)
	_on_hp_changed(health.hp, health.max_hp)
	_hp_trail.value = health.hp
	_on_stamina_changed(stamina.stamina, stamina.max_stamina)
	_on_combat_state(combat.state)


func _on_hp_changed(hp: float, max_hp: float) -> void:
	_hp_bar.max_value = max_hp
	_hp_trail.max_value = max_hp
	_hp_bar.value = hp
	_hp_fraction = hp / max_hp if max_hp > 0.0 else 0.0


func _on_damaged(amount: float) -> void:
	_flash = minf(_flash + 0.25 + amount * flash_per_damage, 0.9)


func _on_stamina_changed(value: float, max_value: float) -> void:
	_stamina_bar.max_value = max_value
	_stamina_bar.value = value


func _on_clinch_progress(progress: float) -> void:
	_clinch_bar.value = progress


func _on_combat_state(state: int) -> void:
	var clinch := state == PlayerCombat.State.CLINCH
	_clinch_bar.visible = clinch
	_clinch_label.visible = clinch
	_death_label.visible = state == PlayerCombat.State.DEAD
