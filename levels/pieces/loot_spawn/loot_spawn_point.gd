class_name LootSpawnPoint
extends Marker3D
## Точка лута в уровне. Хост при заселении вылазки бросает таблицу и кладёт предмет.
## Предмет ставится низом на точку, поворот по Y случайный.

@export var table: LootTable
## Шанс, что здесь вообще что-то будет.
@export_range(0.0, 1.0) var chance: float = 1.0


func _ready() -> void:
	add_to_group("loot_spawn_points")


func spawn_loot(spawner: ItemSpawner, chance_factor: float = 1.0) -> void:
	if table == null or randf() > chance * chance_factor:
		return
	var item := table.roll()
	if item == null:
		return
	var basis := Basis(Vector3.UP, randf() * TAU)
	spawner.spawn_item(item, Transform3D(basis, global_position + Vector3.UP * 0.02))
