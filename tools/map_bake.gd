extends SceneTree
# Подложка карты: вид сверху ортокамерой на world.tscn без потолков, крыш и верхних этажей.
# Прямоугольник — как в MapState (origin, size), пропорции 6:7. Свет ровный сверху, без теней.
# redot --path . --resolution 960x1120 -s /home/wildbober/ForDanikProd/tools/map_bake.gd -- \
#   --out=/home/wildbober/ForDanikProd/ui/map/map_surface.png
# Слой подземелий: --layer=under --out=…/ui/map/map_under.png (погреба и катакомбы).
# Потом: redot --headless --path . --import

## Узлы с такими началами имён прячем: сверху они закрывают комнаты.
const HIDE_PREFIXES := ["Ceiling", "Void", "Roof", "Merlon", "Parapet", "Flagpole", "Floor3_", "Floor6_", "Floor9_",
	"Floor12_", "Floor15_", "Beacon", "Pendulum", "Portcullis", "Storeroom", "Barracks", "Archery", "Quarters",
	"Bell1", "Bell2", "Bell3", "Bell4"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var map_state: Node = (load("res://systems/map_state/map_state.tscn") as PackedScene).instantiate()
	var origin: Vector2 = map_state.origin
	var size: Vector2 = map_state.size
	map_state.free()
	var world: Node3D = (load(args.get("scene", "res://levels/world/world.tscn")) as PackedScene).instantiate()
	world.set_script(null)
	root.add_child(world)
	await process_frame
	var under: bool = args.get("layer", "") == "under"
	var cellars := world.find_child("Cellars", true, false) as Node3D
	var cat := world.find_child("Catacombs", true, false) as Node3D
	var keep := world.find_child("Donjon", true, false) as Node3D
	var hidden := 0
	for node in world.find_children("*", "Node3D", true, false):
		var n := String(node.name)
		var in_cellars := cellars != null and (node == cellars or cellars.is_ancestor_of(node))
		in_cellars = in_cellars or (cat != null and (node == cat or cat.is_ancestor_of(node)))
		var hide: bool = node is Light3D or node is WorldEnvironment or node is ReflectionProbe or node is FogVolume \
			or HIDE_PREFIXES.any(func(p: String) -> bool: return n.begins_with(p))
		# Поверхность — без погребов (провалы видны тёмными), подземелья — погреба и катакомбы.
		if under and node is VisualInstance3D and not in_cellars:
			hide = true
		if keep and keep.is_ancestor_of(node) and node.global_position.y >= 2.95:
			hide = true
		if not under and (node == cellars or node == cat):
			hide = true
		if hide:
			node.visible = false
			hidden += 1
	for node in world.find_children("*", "WorldEnvironment", true, false):
		node.queue_free()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.1, 0.1, 0.1)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1, 1, 1)
	env.environment.ambient_light_energy = 0.55
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-75, 20, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = false
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size.y
	cam.far = 200.0
	world.add_child(cam)
	var center := origin + size * 0.5
	cam.position = Vector3(center.x, 80.0, center.y)
	cam.look_at(Vector3(center.x, 0.0, center.y), Vector3.FORWARD)
	cam.current = true
	for i in 8:
		await process_frame
	var img := root.get_texture().get_image()
	var out: String = args.get("out", "/tmp/map_surface.png")
	print("MAP: спрятано %d узлов, %dx%d → %s: %s" % [hidden, img.get_width(), img.get_height(), out,
		error_string(img.save_png(out))])
	quit()
