class_name ProjectileSpawner
extends MultiplayerSpawner
## Снаряды врагов. Хост вызывает launch, у всех пиров снаряд появляется из одинаковых данных
## (сцена, точка, цель, скорость) и дальше летит сам, без синхронизации позиции.

## Сцены снарядов берём только отсюда (путь приходит от хоста).
const SCENE_DIR := "res://actors/enemies/projectiles/"


func _ready() -> void:
	spawn_function = _create
	add_to_group("projectile_spawner")


static func of(tree: SceneTree) -> ProjectileSpawner:
	return tree.get_first_node_in_group("projectile_spawner") as ProjectileSpawner


## Хост: выпустить снаряд из origin в точку target.
func launch(scene: PackedScene, origin: Vector3, target: Vector3, speed: float, shooter: Node,
		damage: float, kind: int) -> void:
	if not multiplayer.is_server() or scene == null:
		return
	spawn({"scene": scene.resource_path, "origin": origin, "target": target, "speed": speed,
		"shooter": shooter.get_path(), "damage": damage, "kind": kind})


func _create(spawn_data: Dictionary) -> Node:
	var path: String = spawn_data["scene"]
	if not path.begins_with(SCENE_DIR):
		push_error("ProjectileSpawner: чужая сцена %s" % path)
		return null
	var projectile := (load(path) as PackedScene).instantiate() as Projectile
	var origin: Vector3 = spawn_data["origin"]
	projectile.position = origin
	projectile.velocity = projectile.aim_velocity(origin, spawn_data["target"], spawn_data["speed"])
	projectile.shooter_path = spawn_data["shooter"]
	projectile.damage = spawn_data["damage"]
	projectile.kind = spawn_data["kind"]
	return projectile
