class_name EnemySpawnPoint
extends Marker3D
## Точка спавна врагов в уровне. Хост вызывает spawn_into, когда уровень готов (навмеш испечён).
## respawn_delay > 0 — когда все враги точки умерли, через столько секунд встают новые (арена).

@export var enemy_scene: PackedScene
@export var count: int = 1
## Разброс вокруг точки, м.
@export var radius: float = 1.5
@export var respawn_delay: float = 0.0

var _alive: int = 0


func _ready() -> void:
	add_to_group("enemy_spawn_points")


func spawn_into(container: Node) -> void:
	var level := get_tree().get_first_node_in_group("level")
	for i in count:
		var key := ""
		if level and respawn_delay <= 0.0:
			key = "%s/%d" % [level.get_path_to(self), i]
			if GameState.defeated.has(key):
				continue
		var enemy := enemy_scene.instantiate() as Node3D
		if not key.is_empty():
			enemy.set_meta("spawn_key", key)
		var angle := TAU * i / maxf(count, 1) + randf() * 0.5
		var offset := Vector3(cos(angle), 0.0, sin(angle)) * (radius * sqrt(randf()) if count > 1 else 0.0)
		enemy.position = global_position + offset
		enemy.rotation.y = global_rotation.y + randf_range(-0.6, 0.6)
		var part := CastlePart.part_of(self)
		if part:
			enemy.set_meta("part_id", part.part_id)
		enemy.tree_exited.connect(_on_enemy_gone.bind(container), CONNECT_ONE_SHOT)
		_alive += 1
		container.add_child(enemy, true)


func _on_enemy_gone(container: Node) -> void:
	_alive -= 1
	if _alive > 0 or respawn_delay <= 0.0 or not is_inside_tree():
		return
	await get_tree().create_timer(respawn_delay).timeout
	if is_inside_tree() and is_instance_valid(container) and container.is_inside_tree():
		spawn_into(container)
