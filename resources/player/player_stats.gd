class_name PlayerStats
extends Resource
## Параметры движения игрока. Числа баланса правим в player_stats.tres.

@export var walk_speed: float = 4.0
@export var sprint_speed: float = 6.5
## Разгон и торможение, м/с².
@export var acceleration: float = 12.0
@export var jump_velocity: float = 4.5
## Доля управления в воздухе.
@export var air_control: float = 0.3
## Временно здесь, потом переедет в настройки.
@export var mouse_sensitivity: float = 0.0025
