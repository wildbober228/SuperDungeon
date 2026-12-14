extends SceneTree
# Снимки префаба врага в позе: проверка оружия в руках и поз анимаций.
# redot --path . --resolution 900x900 -s /home/wildbober/ForDanikProd/tools/enemy_preview.gd -- \
#   --scene=res://actors/enemies/skeleton_warrior/skeleton_warrior.tscn \
#   --pose=combat/Melee_Blocking@0.5[;anim@t…] --out=/путь/префикс [--zoom=1.0] [--show=Nocked,ChargeLight]
# На каждую позу 4 кадра: спереди, сбоку, три четверти, крупно руки (префикс_поза_вид.png).
# Перед модели — −Z, камера «спереди» стоит на −Z.

const VIEWS := {
	"front": [Vector3(0.0, 1.1, -3.2), Vector3(0.0, 0.8, 0.0), 40.0],
	"side": [Vector3(3.2, 1.1, 0.0), Vector3(0.0, 0.8, 0.0), 40.0],
	"three": [Vector3(2.2, 1.6, -2.4), Vector3(0.0, 0.8, 0.0), 40.0],
	"hands": [Vector3(0.9, 1.3, -1.6), Vector3(0.0, 0.75, 0.0), 30.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.34, 0.38)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	env.environment.ambient_light_energy = 0.8
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 150, 0)
	sun.light_energy = 1.4
	world.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(8, 8)
	world.add_child(floor_mesh)
	var enemy: Node3D = (load(args["scene"]) as PackedScene).instantiate()
	world.add_child(enemy)
	enemy.set_physics_process(false)
	enemy.set_process(false)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	await process_frame
	await process_frame
	var anim: AnimationPlayer = enemy.get_node("%AnimationPlayer")
	# Узлы, которые скрипт показывает только в замахе (стрела на тетиве, свечение).
	for node_name: String in String(args.get("show", "")).split(",", false):
		enemy.get_node("%" + node_name).visible = true
	var zoom := float(args.get("zoom", "1.0"))
	for pose: String in args["pose"].split(";"):
		var spec := pose.split("@")
		anim.play(spec[0])
		anim.seek(float(spec[1]) if spec.size() > 1 else 0.0, true)
		anim.pause()
		for view_name: String in VIEWS:
			var v: Array = VIEWS[view_name]
			var target: Vector3 = v[1]
			cam.position = target + (v[0] - target) / zoom
			cam.fov = v[2]
			cam.look_at(target)
			for i in 4:
				await process_frame
			var img := root.get_texture().get_image()
			var file: String = "%s_%s_%s.png" % [args["out"], spec[0].get_file().replace("/", "_"), view_name]
			img.save_png(file)
			print("PREVIEW: ", file)
	quit()
