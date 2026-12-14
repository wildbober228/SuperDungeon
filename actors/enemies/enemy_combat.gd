class_name EnemyCombat
extends RefCounted
## Общие действия врагов (хост): выбор цели, удар по игроку, отпуск клинча.
## Ответ игрока приходит врагу в on_attack_result(player, result) и on_clinch_end(player, won).


## Ближайший живой игрок не дальше max_range; если need_sight — с прямой видимостью.
static func find_target(from: Node3D, max_range: float, need_sight: bool = true) -> Player:
	var best: Player = null
	var best_dist := max_range
	for node in from.get_tree().get_nodes_in_group("players"):
		var player := node as Player
		if player == null or not player.is_alive():
			continue
		var dist := from.global_position.distance_to(player.global_position)
		if dist > best_dist:
			continue
		if need_sight and not has_sight(from, player):
			continue
		best = player
		best_dist = dist
	return best


static func has_sight(from: Node3D, player: Player) -> bool:
	var eye := from.global_position + Vector3.UP * 1.5
	var query := PhysicsRayQueryParameters3D.create(eye, player.global_position + Vector3.UP * 1.4, 1)
	return from.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Цель в конусе удара и на дистанции. forward — куда смотрит атакующий.
static func can_hit(from: Node3D, player: Player, hit_range: float, hit_angle: float, forward: Vector3) -> bool:
	if player == null or not player.is_alive():
		return false
	var to := player.global_position - from.global_position
	to.y = 0.0
	if to.length() > hit_range:
		return false
	return rad_to_deg(forward.angle_to(to.normalized())) <= hit_angle * 0.5


## Удар по игроку: результат решает владелец игрока (PlayerCombat.incoming_attack).
static func attack(attacker: Node, player: Player, data: EnemyData) -> void:
	player.get_combat().incoming_attack.rpc_id(player.get_multiplayer_authority(),
		attacker.get_path(), data.damage, data.clinch_strength, data.attack_kind)


## Снаряд попал в игрока: результат (блок, отбив, урон) решает владелец игрока.
## Атакующим считается стрелок — по нему владелец проверяет, спереди ли удар.
static func projectile_hit(shooter_path: NodePath, player: Player, damage: float, kind: int) -> void:
	player.get_combat().incoming_attack.rpc_id(player.get_multiplayer_authority(), shooter_path, damage, 0.0, kind)


static func release_clinch(attacker: Node, player: Player) -> void:
	if is_instance_valid(player):
		player.get_combat().release_clinch.rpc_id(player.get_multiplayer_authority(), attacker.get_path())


## Можно ли начинать замах на игрока: не больше max_attackers замахов разом,
## и пока игрок в клинче с другим, остальные ждут.
static func can_engage(attacker: Node, player: Player, max_attackers: int = 2) -> bool:
	if player.get_combat().state == PlayerCombat.State.CLINCH:
		return false
	var busy := 0
	for node in attacker.get_tree().get_nodes_in_group("enemies"):
		if node != attacker and node.has_method("is_winding_up_at") and node.is_winding_up_at(player):
			busy += 1
	return busy < max_attackers


## Выигранный клинч: отбросить и оглушить всех мобов рядом с игроком (кроме державшего — его отбросит он сам).
static func push_away_around(player: Player, rules: CombatRules, except: Node = null) -> void:
	for node in player.get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		if enemy == except or not enemy.has_method("knock_back"):
			continue
		if enemy.global_position.distance_to(player.global_position) <= rules.clinch_push_radius:
			enemy.knock_back(player.global_position, rules.clinch_knockback, rules.clinch_push_stun)
