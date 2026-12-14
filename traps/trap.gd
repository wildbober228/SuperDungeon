class_name Trap
extends Node3D
## Общее для ловушек. Всё считает хост: срабатывание, урон игрокам и мобам.

@export var data: TrapData


## Хост: урон телу. Игроку — через владельца (CombatRules.AttackKind.TRAP: блоком не закрыть),
## мобу — сразу. kind — для стрел (их можно отбить и закрыть блоком).
func hurt(body: Node3D, kind: int = CombatRules.AttackKind.TRAP) -> void:
	if not multiplayer.is_server():
		return
	if body is Player:
		var player := body as Player
		if player.is_alive():
			player.get_combat().incoming_attack.rpc_id(player.get_multiplayer_authority(),
				get_path(), data.damage, 0.0, kind)
	elif body.has_method("receive_hit"):
		body.receive_hit(data.damage, null)


## Хост: есть ли живой игрок среди тел в зоне.
static func has_player(area: Area3D) -> bool:
	for body in area.get_overlapping_bodies():
		if body is Player and (body as Player).is_alive():
			return true
	return false
