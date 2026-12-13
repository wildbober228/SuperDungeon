extends SceneTree
# Габариты импортированных сцен: -- res://a.gltf res://b.glb ...

func _initialize() -> void:
	for path in OS.get_cmdline_user_args():
		var scene: PackedScene = load(path)
		var inst := scene.instantiate()
		root.add_child(inst)
		await process_frame
		var box := AABB()
		var first := true
		var parts := []
		for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
			var b := mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
			parts.append("%s %s..%s" % [mi.name, b.position.snapped(Vector3.ONE * 0.01), b.end.snapped(Vector3.ONE * 0.01)])
		print("%s  min=%s max=%s" % [path.get_file(), box.position.snapped(Vector3.ONE * 0.01), box.end.snapped(Vector3.ONE * 0.01)])
		if parts.size() > 1:
			for p in parts: print("    ", p)
		inst.queue_free()
	quit()
