class_name GearData
extends Resource
## Снаряжение с уровнем: меч, броня, амулет, фонарь, рюкзак. Улучшение — покупка
## следующего уровня (next) у торговца. Поэтому улучшенное снаряжение — тоже вещь:
## оно лежит в трупе вместе с рюкзаком. По сети ходит путь к .tres (find).

enum Slot { WEAPON, ARMOR, AMULET, LANTERN, BACKPACK }

@export var slot: Slot = Slot.WEAPON
@export var display_name: String = ""
@export var icon: Texture2D
@export var level: int = 1
## Цена этого уровня у торговца (у стартового — 0).
@export var price: int = 0
## Следующий уровень; null — последний.
@export var next: GearData
## Коротко для торговца и окна обыска: «урон 45».
@export var summary: String = ""


static func find(path: String) -> GearData:
	return load(path) as GearData if path else null
