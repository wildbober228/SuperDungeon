class_name EnemyData
extends Resource
## Параметры моба. ИИ общий (actors/enemies/enemy.gd, стрелки — ranged_enemy.gd), поведение задают эти числа.

@export var display_name: String = "Зомби"
@export var max_hp: float = 80.0
@export var damage: float = 15.0
@export var move_speed: float = 2.0
## Скорость поворота к цели, рад/с.
@export var turn_speed: float = 4.0
## Сила клинча: 0 — моб не хватает (удар в блок просто гасится).
@export var clinch_strength: float = 1.0
@export var attack_kind: CombatRules.AttackKind = CombatRules.AttackKind.MELEE
## Опыт всей партии, когда моба убивает игрок (ловушки и поднятый флаг опыта не дают).
@export var xp_reward: int = 10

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

@export_group("Блок (скелет-воин)")
## Шанс поднять щит, когда цель рядом начинает удар. 0 — не блокирует.
@export_range(0.0, 1.0) var block_chance: float = 0.0
## Щит держится столько секунд…
@export var block_time: float = 1.2
## …и снова поднимается не раньше чем через столько.
@export var block_cooldown: float = 3.0
## Реагирует на удар цели не дальше этого, м.
@export var block_react_range: float = 3.2
## Щит закрывает конус спереди, градусы (всего).
@export var block_angle: float = 140.0

@export_group("Стрельба (лучник, маг)")
## Держит цель на таком расстоянии, м: ближе — пятится, дальше — подходит.
@export var keep_range := Vector2(10.0, 15.0)
## Скорость снаряда, м/с.
@export var projectile_speed: float = 24.0
## Пауза между выстрелами (после восстановления), с.
@export var shot_cooldown: float = 1.5
## Пятится с такой долей скорости.
@export var retreat_speed_multiplier: float = 0.6

@export_group("Тайминги")
## Видимый замах до удара, с.
@export var windup: float = 0.8
## Восстановление после удара, с.
@export var recovery: float = 1.0
## Предел клинча: если игрок пропал, моб отпускает через столько секунд.
@export var clinch_timeout: float = 15.0
## Тело лежит после смерти, с.
@export var corpse_time: float = 6.0
