extends SceneTree
# Сохраняет единственный меш модели в .res: -- res://model.gltf res://out.res

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var inst: Node = load(args[0]).instantiate()
	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	print("meshes: ", meshes.size(), " local xform: ", (meshes[0] as MeshInstance3D).transform)
	print("save: ", ResourceSaver.save((meshes[0] as MeshInstance3D).mesh, args[1]))
	quit()
