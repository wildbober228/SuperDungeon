class_name LocationTitle
extends Control
## Название локации при входе, как в Dark Souls: регион мелко сверху, комната крупно, плавно
## проявляется и гаснет. Каждый видит свою локацию (точка своего игрока в LocationArea).

## Игрок перешёл в другую локацию (HUD пишет её в панели целей).
signal location_changed(region: String, place: String)

@export var check_interval: float = 0.25
@export var fade_in: float = 0.7
@export var hold: float = 2.6
@export var fade_out: float = 1.5
## Комнату, которую недавно показывали, снова не показываем столько секунд (ходят через дверь туда-сюда).
## Смена региона показывается всегда.
@export var repeat_cooldown: float = 45.0

var _current: LocationArea
var _region: String = ""
var _shown_at: Dictionary[LocationArea, float] = {}
## Сколько секунд идёт показ; меньше нуля — не показываем.
var _time: float = -1.0
var _check: float = 0.0

@onready var _region_label: Label = %Region
@onready var _place_label: Label = %Place


func _ready() -> void:
	modulate.a = 0.0


## HUD каждый кадр даёт своего игрока (или null).
func track(player: Player) -> void:
	_check -= get_process_delta_time()
	if _check > 0.0 or player == null:
		return
	_check = check_interval
	var area := LocationArea.locate(get_tree(), player.global_position + Vector3.UP * 0.9)
	if area == null or area == _current:
		return
	_current = area
	location_changed.emit(area.region, area.display_name)
	var now := Time.get_ticks_msec() / 1000.0
	var new_region := area.region != _region
	_region = area.region
	if new_region or now - _shown_at.get(area, -INF) > repeat_cooldown:
		_shown_at[area] = now
		_show(area)


func _show(area: LocationArea) -> void:
	if area.display_name.is_empty():
		_region_label.text = ""
		_place_label.text = area.region
	else:
		_region_label.text = area.region.to_upper()
		_place_label.text = area.display_name
	# Уже видна — не мигаем, просто меняем текст и держим заново.
	_time = minf(_time, fade_in) if _time >= 0.0 and _time < fade_in + hold else 0.0


func _process(delta: float) -> void:
	if _time < 0.0:
		return
	_time += delta
	if _time < fade_in:
		modulate.a = _time / fade_in
	elif _time < fade_in + hold:
		modulate.a = 1.0
	elif _time < fade_in + hold + fade_out:
		modulate.a = 1.0 - (_time - fade_in - hold) / fade_out
	else:
		modulate.a = 0.0
		_time = -1.0
