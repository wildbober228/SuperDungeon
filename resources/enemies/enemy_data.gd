class_name EnemyData
extends Resource
## Параметры моба. ИИ общий (enemy_ai.gd), поведение задают эти числа.

@export var display_name: String = "Зомби"
@export var max_hp: float = 80.0
@export var damage: float = 15.0
@export var move_speed: float = 2.0
## Скорость поворота к цели, рад/с.
@export var turn_speed: float = 4.0
## Сила клинча: 0 — моб не хватает (удар в блок просто гасится).
@export var clinch_strength: float = 1.0
@export var attack_kind: CombatRules.AttackKind = CombatRules.AttackKind.MELEE

@export_group("Дистанции")
## Замечает игрока на таком расстоянии, м.
@export var aggro_range: float = 12.0
## Теряет игрока дальше этого, м.
@export var lose_range: float = 20.0
## Начинает замах с такого расстояния, м.
@export var attack_range: float = 1.7
## Удар достаёт на столько, м (проверка в момент удара).
@export var hit_range: float = 2.2
## Конус удара спереди, градусы (всего).
@export var hit_angle: float = 100.0

@export_group("Тайминги")
## Видимый замах до удара, с.
@export var windup: float = 0.8
## Восстановление после удара, с.
@export var recovery: float = 1.0
## Предел клинча: если игрок пропал, моб отпускает через столько секунд.
@export var clinch_timeout: float = 15.0
## Тело лежит после смерти, с.
@export var corpse_time: float = 6.0
