class_name PlayerStats
extends Resource
## Параметры игрока. Числа баланса правим в player_stats.tres.
## Рыцарь тяжёлый: медленно разгоняется, но не скользит — ноги упираются в пол.

@export_group("Здоровье и выносливость")
@export var max_hp: float = 100.0
@export var max_stamina: float = 100.0
@export var stamina_regen: float = 20.0
## Пауза после траты перед восстановлением, с.
@export var stamina_regen_delay: float = 1.0
## Бег тратит выносливость, в секунду.
@export var sprint_stamina_per_second: float = 10.0
## Начать бег можно, только если выносливости не меньше этого.
@export var sprint_min_stamina: float = 15.0

@export_group("Скорость")
@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.2
## Множители скорости шага вбок и назад (бег — только вперёд).
@export var strafe_multiplier: float = 0.8
@export var back_multiplier: float = 0.6
## Множитель скорости, пока в руках крупный лут.
@export var carry_multiplier: float = 0.6

@export_group("Инерция")
## Разгон до шага, м/с².
@export var acceleration: float = 7.0
## Разгон от шага до бега, м/с².
@export var sprint_acceleration: float = 3.0
## Торможение, м/с²: остановка и разворот.
@export var deceleration: float = 20.0
## Как быстро гаснет скорость поперёк желаемого направления (против заноса), м/с².
@export var turn_friction: float = 18.0

@export_group("Прыжок")
@export var jump_velocity: float = 3.8
## Доля управления в воздухе.
@export var air_control: float = 0.12
## Какая доля горизонтальной скорости остаётся после приземления.
@export var landing_speed_keep: float = 0.45
## Пауза после приземления перед следующим прыжком, с.
@export var jump_cooldown: float = 0.5
## Прыжок стоит выносливости.
@export var jump_stamina_cost: float = 10.0

@export_group("Падение")
## С такой высоты падение не ранит, м.
@export var fall_safe_height: float = 2.0
## Урон за каждый метр сверх безопасной высоты.
@export var fall_damage_per_meter: float = 10.0

@export_group("Управление")
## Временно здесь, потом переедет в настройки.
@export var mouse_sensitivity: float = 0.0025
