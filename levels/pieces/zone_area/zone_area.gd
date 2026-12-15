class_name ZoneArea
extends Area3D
## Объём зоны мира: где игрок — на поверхности или под землёй. Вне всех ZoneArea — поверхность.
## По зоне карта выбирает слой, позже по ней будет охотиться хоррор-моб.
## Overlap считают все пиры (тела игроков двигаются у всех), сигнал Events — тоже у всех.

const SURFACE := &"surface"
const UNDERGROUND := &"underground"

@export var zone: StringName = UNDERGROUND


func _ready() -> void:
	add_to_group("zone_areas")
	body_entered.connect(_on_body_changed)
	body_exited.connect(_on_body_changed)


func _on_body_changed(body: Node3D) -> void:
	if body is Player:
		# Списки пересечений обновятся к следующему кадру. Передаём id: игрок к этому времени
		# может быть уже удалён (вышел из игры), а удалённый объект в отложенный вызов не проходит.
		_notify.call_deferred(body.get_instance_id())


func _notify(player_id: int) -> void:
	var player := instance_from_id(player_id) as Player
	if player and player.is_inside_tree():
		Events.player_zone_changed.emit(player.name.to_int(), zone_of(player))


## Зона, в которой стоит тело.
static func zone_of(body: Node3D) -> StringName:
	for area: ZoneArea in body.get_tree().get_nodes_in_group("zone_areas"):
		if area.overlaps_body(body):
			return area.zone
	return SURFACE
