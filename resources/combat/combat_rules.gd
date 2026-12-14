class_name CombatRules
extends Resource
## Общие правила боя: блок, отбив, клинч, оглушения. Числа — из таблицы docs/GameDesign.md.

## TRAP — ловушка (шипы, решётка, маятник): блоком не закрыть.
enum AttackKind { MELEE, ARROW, MAGIC, TRAP }

@export_group("Блок")
## Удар в блок стоит урон × это выносливости.
@export var block_stamina_multiplier: float = 0.8
## Магия в блок: урон × это выносливости.
@export var magic_block_multiplier: float = 1.5
## Окно отбива стрелы после нажатия блока, с.
@export var parry_window: float = 0.2
## Блок закрывает конус спереди, градусы (всего).
@export var block_angle: float = 160.0
## Блок пробит: игрок оглушён, с.
@export var guard_break_stun: float = 1.2

@export_group("Клинч")
## Убыль выносливости в клинче, в секунду × сила клинча моба.
@export var clinch_drain: float = 25.0
## Один клик ЛКМ: доля полоски отброса.
@export var clinch_click_fill: float = 0.07
## Один клик ЛКМ: выносливость.
@export var clinch_click_stamina: float = 2.0
## Полоска отброса сама убывает, доля в секунду.
@export var clinch_decay: float = 0.15
## Клинч выигран: моба отбрасывает на столько метров…
@export var clinch_knockback: float = 3.0
## …и оглушает на столько секунд.
@export var clinch_stun: float = 2.5
## Выигранный клинч расталкивает и остальных мобов в этом радиусе от игрока, м…
@export var clinch_push_radius: float = 3.5
## …и оглушает их на столько секунд.
@export var clinch_push_stun: float = 1.5

@export_group("Движение в бою")
@export var attack_move_multiplier: float = 0.45
@export var block_move_multiplier: float = 0.55
@export var stunned_move_multiplier: float = 0.2

@export_group("Прочее")
## Запас к дальности удара при проверке на хосте (задержка сети), м.
@export var hit_tolerance: float = 1.5
## Временная смерть до этапа 4: возрождение на спавне через столько секунд.
@export var respawn_delay: float = 3.0
