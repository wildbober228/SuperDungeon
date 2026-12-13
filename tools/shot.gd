extends SceneTree
# Скриншот главной сцены в окне нужного размера (до появления DevCli --shot).
# redot --path . --resolution 1920x1080 -s /home/wildbober/ForDanikProd/tools/shot.gd -- --scale=1 --out=/путь.png [--frames=90] [--cam=x,y,z,pitch,yaw]

func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	var main: Node = load("res://main/main.tscn").instantiate()
	if args.has("scale"):
		main.get_node("WorldView").pixel_scale = int(args["scale"])
	root.add_child(main)
	if args.has("cam"):
		var c: PackedFloat64Array = PackedFloat64Array(Array(args["cam"].split(",")).map(func(v): return float(v)))
		var cam: Camera3D = main.find_children("*", "Camera3D", true, false)[0]
		cam.position = Vector3(c[0], c[1], c[2])
		cam.rotation_degrees = Vector3(c[3], c[4], 0)
	for i in int(args.get("frames", "90")):
		await process_frame
	var view: SubViewportContainer = main.get_node("WorldView")
	print("SHOT: window=", root.size, " render=", view.get_child(0).size, " view_scale=", view.scale)
	var img := root.get_texture().get_image()
	img.save_png(args["out"])
	print("SHOT: ", img.get_size(), " -> ", args["out"])
	quit()
