class_name ItemData
extends Resource
## Предмет: лут, крупный лут, расходник. Цены и всё прочее правим в items/data/<id>.tres.

enum Kind { SMALL, LARGE, CONSUMABLE }

@export var id: StringName
@export var display_name: String
@export var icon: Texture2D
@export var kind: Kind = Kind.SMALL
## Сколько платит торговец.
@export var price: int = 10
## Сколько просит торговец (расходники и снаряжение, этап 4). 0 — не продаёт.
@export var buy_price: int = 0
## Внешний вид: префаб без физики (items/models/<id>/), он и в мире, и в руках.
@export var model_scene: PackedScene
## Форма для физики предмета в мире и её подъём над полом.
@export var shape: Shape3D
@export var shape_offset_y: float = 0.05
@export var mass: float = 1.0
## Крупный лут: насколько поднять предмет в руках (высокие иначе уходят под край кадра), м.
@export var hold_lift: float = 0.0

const DATA_DIR: String = "res://items/data/%s.tres"


## Предмет по id: данные лежат в items/data/<id>.tres (по id предметы ходят по сети).
static func find(item_id: StringName) -> ItemData:
	return load(DATA_DIR % item_id) as ItemData if item_id else null
