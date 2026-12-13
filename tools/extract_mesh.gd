extends SceneTree
# Сохраняет меш модели в .res: -- res://model.gltf res://out.res [ИмяУзла]
# Без имени берёт первый MeshInstance3D, с именем — узел, в чьём имени оно встречается.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var inst: Node = load(args[0]).instantiate()
	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	var found := meshes[0] as MeshInstance3D
	if args.size() > 2:
		for m: MeshInstance3D in meshes:
			if args[2] in String(m.name):
				found = m
	print("meshes: ", meshes.size(), " picked: ", found.name, " local xform: ", found.transform)
	print("save: ", ResourceSaver.save(found.mesh, args[1]))
	quit()
