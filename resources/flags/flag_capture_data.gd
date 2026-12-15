class_name FlagCaptureData
extends Resource
## Захват флага части замка: удержание ворота и волны нежити. Числа — в .tres части.

## Флаг поднимается за столько секунд удержания. Если никто не держит — прогресс стоит.
@export var raise_time: float = 60.0
## Волна приходит раз в столько секунд, пока идёт захват и кто-то есть у флага.
@export var wave_interval: float = 15.0
## Первая волна — через столько секунд после начала захвата.
@export var first_wave_delay: float = 5.0
## Мобов в волне: от x до y.
@export var wave_size := Vector2i(4, 6)
## Из кого собирается волна (случайно, с повторами).
@export var wave_enemies: Array[PackedScene] = []
## Больше этого живых мобов из волн не бывает: лишних волна не добавляет.
@export var max_wave_alive: int = 10
## Волны идут, пока хоть один игрок ближе этого к флагу, м.
@export var wave_radius: float = 14.0
## Мобы из волны сразу идут на ближайшего игрока не дальше этого, м (стены не мешают).
@export var hunt_range: float = 60.0


func wave_bounds(solo: bool) -> Vector2i:
	if not solo:
		return wave_size
	return Vector2i(maxi(1, floori(wave_size.x * 0.5)), ceili(wave_size.y * 0.5))


func wave_limit(solo: bool) -> int:
	return ceili(max_wave_alive * 0.5) if solo else max_wave_alive
