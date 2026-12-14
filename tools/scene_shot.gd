extends SceneTree
# Снимки любой сцены с заданных камер: проверка кита и раскладки уровня до запуска игры.
# redot --path . --resolution 1200x800 -s /home/wildbober/ForDanikProd/tools/scene_shot.gd -- \
#   --scene=res://levels/world/world.tscn --out=/путь/префикс \
#   "--cams=имя:x,y,z>x,y,z@fov;сверху:0,80,-40>0,0,-40@o60" [--bright] [--row=res://a.tscn,res://b.tscn]
# @fov — перспектива, @oN — ортокамера размером N м. --bright — дневной свет вместо ночного окружения.
# --row — вместо --scene: поставить сцены в ряд через 5 м (смотреть префабы кита).
# --collisions — показать формы коллизий (как --debug-collisions в игре).
# --hide=Ceiling,Roof — спрятать узлы, чьи имена начинаются так (смотреть сверху внутрь).


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	debug_collisions_hint = args.has("collisions")
	var world := Node3D.new()
	root.add_child(world)
	if args.has("row"):
		var x := 0.0
		for path: String in String(args["row"]).split(",", false):
			var node: Node3D = (load(path) as PackedScene).instantiate()
			node.position.x = x
			world.add_child(node)
			x += float(args.get("step", "5"))
	else:
		world.add_child((load(args["scene"]) as PackedScene).instantiate())
	if args.has("hide"):
		var prefixes := String(args["hide"]).split(",", false)
		for node in world.find_children("*", "Node3D", true, false):
			for prefix in prefixes:
				if String(node.name).begins_with(prefix):
					node.visible = false
	if args.has("bright"):
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.32, 0.34, 0.38)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
		env.environment.ambient_light_energy = 0.9
		world.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-55, 150, 0)
		sun.light_energy = 1.3
		sun.shadow_enabled = true
		world.add_child(sun)
		# Свои окружение и луна сцены мешают: гасим.
		for node in world.find_children("*", "WorldEnvironment", true, false):
			if node != env:
				node.queue_free()
		for node in world.find_children("*", "FogVolume", true, false):
			node.queue_free()
	var cam := Camera3D.new()
	cam.far = 400.0
	world.add_child(cam)
	cam.current = true
	for i in 6:
		await process_frame
	for spec: String in String(args["cams"]).split(";", false):
		var name_rest := spec.split(":", true, 1)
		var pos_rest := name_rest[1].split(">", true, 1)
		var look_fov := pos_rest[1].split("@", true, 1)
		var pos := _vec(pos_rest[0])
		var look := _vec(look_fov[0])
		var lens := look_fov[1] if look_fov.size() > 1 else "60"
		if lens.begins_with("o"):
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = float(lens.substr(1))
		else:
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = float(lens)
		cam.position = pos
		var up := Vector3.UP if absf((look - pos).normalized().y) < 0.99 else Vector3.FORWARD
		cam.look_at(look, up)
		for i in 4:
			await process_frame
		var file := "%s_%s.png" % [args["out"], name_rest[0]]
		root.get_texture().get_image().save_png(file)
		print("SHOT: ", file)
	quit()


func _vec(text: String) -> Vector3:
	var p := text.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
