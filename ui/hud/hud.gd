extends CanvasLayer
## HUD: прицел, подсказка взаимодействия, полоски HP и выносливости, полоса клинча,
## красная виньетка при уроне, надпись смерти, отладочная строка (F3),
## рюкзак (Tab) и короткие сообщения («+ Кольцо», «Рюкзак полон»), масло в фонаре,
## отсчёт до возрождения, подъём флага рядом и объявление об освобождённой части.
## Название локации при входе, глобальные цели справа сверху, опыт и выбор навыков.

## Как быстро светлый «след» на полоске HP догоняет здоровье, доля в секунду.
@export var trail_speed: float = 1.5
## Вспышка виньетки на 1 ед. урона и её затухание в секунду.
@export var flash_per_damage: float = 0.025
@export var flash_decay: float = 1.6
## Ниже этой доли HP виньетка пульсирует.
@export var low_hp_fraction: float = 0.3
## Сколько висит сообщение и за сколько гаснет, с.
@export var notice_time: float = 1.8
@export var notice_fade: float = 0.5
## Ниже этой доли масла — подсказка долить.
@export var low_oil_fraction: float = 0.15
## Полоска подъёма флага видна ближе этого к флагштоку, м.
@export var flag_hud_range: float = 25.0
## Сколько висит объявление «часть освобождена», с.
@export var announce_time: float = 6.0
## Метка попадания мечом на прицеле: сколько гаснет, с, и цвета.
@export var hit_mark_time: float = 0.25
@export var hit_mark_color: Color = Color(0.85, 0.12, 0.08, 1.0)
@export var crosshair_color: Color = Color(0.92, 0.86, 0.74, 0.75)

var _local_player: Player
var _flash: float = 0.0
var _hp_fraction: float = 1.0
var _notice_left: float = 0.0
var _respawn_left: float = -1.0
var _oil_fraction: float = 1.0
var _announce_left: float = 0.0
## Метка попадания: прицел вспыхивает красным и раздувается.
var _shield_mark := false
var _hit_mark: float = 0.0

@onready var _prompt: Label = %Prompt
@onready var _debug: Label = %Debug
@onready var _hp_bar: ProgressBar = %HpBar
@onready var _hp_trail: ProgressBar = %HpTrail
@onready var _stamina_bar: ProgressBar = %StaminaBar
@onready var _clinch_bar: ProgressBar = %ClinchBar
@onready var _clinch_label: Label = %ClinchLabel
@onready var _death_label: Label = %DeathLabel
@onready var _backpack: BackpackPanel = %Backpack
@onready var _notice: Label = %Notice
@onready var _oil_bar: ProgressBar = %OilBar
@onready var _oil_hint: Label = %OilHint
@onready var _respawn_label: Label = %RespawnLabel
@onready var _vignette: ShaderMaterial = (%Vignette as ColorRect).material as ShaderMaterial
@onready var _flag_label: Label = %FlagLabel
@onready var _flag_bar: ProgressBar = %FlagBar
@onready var _announce: Label = %Announce
@onready var _voice_label: Label = %VoiceLabel
@onready var _location_title: LocationTitle = %LocationTitle
@onready var _objectives: ObjectivesPanel = %Objectives
@onready var _level_hud: LevelHud = %LevelHud
@onready var _crosshair: ColorRect = $Root/Crosshair


func _ready() -> void:
	Events.part_liberated.connect(_on_part_liberated)
	_location_title.location_changed.connect(_objectives.set_location)
	_level_hud.notice.connect(show_notice)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_overlay"):
		_debug.visible = not _debug.visible
	elif event.is_action_pressed("inventory") and visible and _find_local_player():
		_backpack.visible = not _backpack.visible


func _process(delta: float) -> void:
	var player := _find_local_player()
	var target := player.get_interact_target() if player else null
	_prompt.text = "[E] %s" % target.prompt if target else ""
	_location_title.track(player)
	_update_voice()
	if _debug.visible:
		_debug.text = "FPS %d   пинг %d мс   игроков %d" % [Engine.get_frames_per_second(), Net.get_ping_ms(), Net.players.size()]
	_hp_trail.value = move_toward(_hp_trail.value, _hp_bar.value, _hp_bar.max_value * trail_speed * delta * 0.5) \
		if _hp_trail.value > _hp_bar.value else _hp_bar.value
	_flash = maxf(_flash - flash_decay * delta, 0.0)
	_update_hit_mark(delta)
	_notice_left = maxf(_notice_left - delta, 0.0)
	if _respawn_left >= 0.0:
		_respawn_left = maxf(_respawn_left - delta, 0.0)
		_respawn_label.text = "Возрождение на опушке через %d…" % ceili(_respawn_left)
	_update_oil_hint(player)
	_update_flag(player)
	_announce_left = maxf(_announce_left - delta, 0.0)
	_announce.visible = _announce_left > 0.0
	_announce.modulate.a = clampf(_announce_left / 1.5, 0.0, 1.0)
	_notice.modulate.a = clampf(_notice_left / notice_fade, 0.0, 1.0)
	var pulse := 0.0
	if _hp_fraction > 0.0 and _hp_fraction < low_hp_fraction:
		pulse = (0.25 + 0.15 * sin(Time.get_ticks_msec() * 0.006)) * (1.0 - _hp_fraction / low_hp_fraction)
	_vignette.set_shader_parameter("intensity", clampf(maxf(_flash, pulse), 0.0, 1.0))


func _update_hit_mark(delta: float) -> void:
	_hit_mark = maxf(_hit_mark - delta / hit_mark_time, 0.0)
	var k := _hit_mark * _hit_mark
	var flash := Color(0.52, 0.8, 1.0) if _shield_mark else hit_mark_color
	_crosshair.color = crosshair_color.lerp(flash, k)
	_crosshair.scale = Vector2.ONE.lerp(Vector2(3.5, 1.0) if _shield_mark else Vector2(2.6, 2.6), k)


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
	_level_hud.bind(player.player_name)
	var health := player.get_health()
	var stamina := player.get_stamina()
	var combat := player.get_combat()
	health.changed.connect(_on_hp_changed)
	health.damaged.connect(_on_damaged)
	stamina.changed.connect(_on_stamina_changed)
	combat.clinch_progress_changed.connect(_on_clinch_progress)
	combat.state_changed.connect(_on_combat_state)
	combat.hit_landed.connect(func(shielded: bool) -> void:
		_shield_mark = shielded
		_hit_mark = 1.0)
	var inventory := player.get_inventory()
	_backpack.bind(inventory)
	inventory.notice.connect(show_notice)
	var loadout := player.get_loadout()
	loadout.oil_changed.connect(_on_oil_changed)
	loadout.notice.connect(show_notice)
	_on_oil_changed(loadout.get_oil_fraction())
	combat.died.connect(func() -> void: _respawn_left = combat.rules.respawn_delay)
	combat.respawned.connect(func() -> void: _respawn_left = -1.0)
	inventory.item_added.connect(func(item: ItemData) -> void: show_notice("+ %s" % item.display_name))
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
	_respawn_label.visible = state == PlayerCombat.State.DEAD
	if state == PlayerCombat.State.GRABBED:
		show_notice("Тебя держат! Зови напарника")


func show_notice(text: String) -> void:
	_notice.text = text
	_notice_left = notice_time


func _on_oil_changed(fraction: float) -> void:
	_oil_fraction = fraction
	_oil_bar.value = fraction * _oil_bar.max_value


## Подсказка у полоски масла: кончается — долить флягой (F), кончилось — тьма.
func _update_oil_hint(player: Player) -> void:
	if player == null or _oil_fraction >= low_oil_fraction:
		_oil_hint.text = ""
		return
	var loadout := player.get_loadout()
	var has_flask := player.get_inventory().find_item(loadout.oil_flask) >= 0
	if has_flask:
		_oil_hint.text = "[F] долить масло"
	else:
		_oil_hint.text = "Масло кончилось" if _oil_fraction <= 0.0 else "Масло на исходе"


## Полоска подъёма флага, пока рядом идёт захват.
func _update_flag(player: Player) -> void:
	var flag := _capture_near(player)
	_flag_bar.visible = flag != null
	_flag_label.visible = flag != null
	if flag == null:
		return
	_flag_bar.value = flag.progress
	var text := "Флаг: %d%%" % floori(flag.progress * 100.0)
	if not flag.turning:
		text += " — ворот никто не крутит"
	if flag.wave_in >= 0:
		text += "   ·   волна через %d с" % flag.wave_in
	_flag_label.text = text


func _capture_near(player: Player) -> Flagpole:
	if player == null:
		return null
	for node in get_tree().get_nodes_in_group("flagpoles"):
		var flag := node as Flagpole
		if flag.state == Flagpole.State.CAPTURING \
				and flag.global_position.distance_to(player.global_position) <= flag_hud_range:
			return flag
	return null


func _on_part_liberated(_part_id: StringName, part_name: String) -> void:
	_announce.text = "Флаг поднят!\n%s — часть освобождена" % part_name
	_announce_left = announce_time
	if _part_id == &"part_3":
		_announce.text = "Победа! Замок отбит\nТри знамени подняты"
		_announce_left = 12.0


## Кто сейчас говорит: свой микрофон и имена остальных.
func _update_voice() -> void:
	var lines: PackedStringArray = []
	var me := multiplayer.get_unique_id()
	for peer_id in Voice.get_speaking_peers():
		lines.append("Микрофон включён" if peer_id == me else "Говорит: %s" % Net.players.get(peer_id, "Игрок"))
	var text := "\n".join(lines)
	if _voice_label.text != text:
		_voice_label.text = text
