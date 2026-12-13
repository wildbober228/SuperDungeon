class_name WeaponData
extends Resource
## Оружие ближнего боя. Улучшенный меч — другой .tres с теми же полями.

@export var display_name: String = "Двуручный меч"
@export var damage: float = 35.0
## Длительность удара целиком, с.
@export var attack_duration: float = 0.8
@export var stamina_cost: float = 15.0
## Окно попадания внутри удара, с от начала.
@export var hit_start: float = 0.26
@export var hit_end: float = 0.42
## Дальность удара, м (для проверки на хосте; форма зоны удара — в префабе игрока).
@export var reach: float = 2.3
## Сколько целей задевает один удар (ближние первыми попадают в зону).
@export var max_targets: int = 2
## Последние столько секунд удара клик ставит следующий удар в очередь.
@export var queue_window: float = 0.3
