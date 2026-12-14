extends SceneTree
# Печёт навмеш уровня и ищет пути между точками: проверка, что мобы дойдут (лестницы, проёмы).
# redot --headless --path . -s /home/wildbober/ForDanikProd/tools/nav_check.gd -- \
#   --scene=res://levels/world/world.tscn "--paths=0,0.1,-75>1.5,15.1,-84;0,0.1,-33>0,0.1,-60"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var level: Node3D = (load(args["scene"]) as PackedScene).instantiate()
	var started := Time.get_ticks_msec()
	# Уровень (level.gd) сам печёт навмеш на «сервере» — как хост в игре.
	root.add_child(level)
	await level.navigation_ready
	var nav := level.find_child("Nav", true, false) as NavigationRegion3D
	print("NAV: испечён за %d мс, полигонов %d" % [Time.get_ticks_msec() - started, nav.navigation_mesh.get_polygon_count()])
	var map := nav.get_navigation_map()
	for i in 10:
		await physics_frame
	print("NAV: итерация карты %d" % NavigationServer3D.map_get_iteration_id(map))
	for spec: String in String(args.get("paths", "")).split(";", false):
		var ends := spec.split(">")
		var a := _vec(ends[0])
		var b := _vec(ends[1])
		print("NAV: ближайшие точки ", NavigationServer3D.map_get_closest_point(map, a), " ", NavigationServer3D.map_get_closest_point(map, b))
		var path := NavigationServer3D.map_get_path(map, a, b, true)
		var last := path[path.size() - 1] if path.size() > 0 else Vector3.INF
		var ok := path.size() > 0 and last.distance_to(b) < 1.0
		print("NAV: %s → %s: %s, точек %d, конец %s" % [a, b, "ДОХОДИТ" if ok else "НЕ ДОХОДИТ", path.size(), last])
		if not ok or args.has("verbose"):
			print("     ", path)
	quit()


func _vec(text: String) -> Vector3:
	var p := text.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
