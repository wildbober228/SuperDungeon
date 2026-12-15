extends SceneTree
# Стенд эффекта попадания (HitFx): враг на полу при свете «фонаря», три удара в грудь, кадры после удара.
# redot --path . --resolution 900x700 -s /home/wildbober/ForDanikProd/tools/hitfx_preview.gd -- \
#   --scene=res://actors/enemies/zombie/zombie.tscn --out=/путь/префикс
# Кадры: префикс_t005.png … (после первого удара), префикс_final.png (раны и пятна после трёх ударов).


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
	env.environment.background_color = Color(0.02, 0.02, 0.025)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.12, 0.1, 0.09)
	world.add_child(env)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(10, 0.1, 10)
	shape.position.y = -0.05
	floor_body.add_child(shape)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(10, 10)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.3, 0.26)
	floor_mesh.material_override = mat
	floor_body.add_child(floor_mesh)
	world.add_child(floor_body)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 2.5
	lamp.omni_range = 9.0
	lamp.shadow_enabled = true
	lamp.position = Vector3(0.6, 1.3, 2.4)
	world.add_child(lamp)
	var enemy := (load(args["scene"]) as PackedScene).instantiate() as Node3D
	world.add_child(enemy)
	enemy.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 55
	world.add_child(cam)
	cam.look_at_from_position(Vector3(1.6, 1.5, 2.2), Vector3(0, 1.0, 0))
	cam.current = true
	# Враг встаёт из-под земли (~2 с): ждём, пока стоит на ногах.
	for i in 200:
		await process_frame
	var fx := HitFx.of(enemy)
	var hits := [Vector3(0.15, 1.25, 0.32), Vector3(-0.1, 1.05, 0.34), Vector3(0.05, 1.45, 0.3)]
	var normal := Vector3(0.3, 0.1, 1.0).normalized()
	# Перед модели — −Z: удар спереди приходит с −Z. Разворачиваем врага лицом к камере (+Z).
	enemy.rotation.y = PI
	for i in 5:
		await process_frame
	fx.play_predicted(hits[0], normal)
	var started := Time.get_ticks_msec()
	for t in [0.05, 0.15, 0.3, 0.6]:
		while (Time.get_ticks_msec() - started) / 1000.0 < t:
			await process_frame
		_save(args["out"] + "_t%03d.png" % roundi(t * 100))
	for h in hits.slice(1):
		fx.play_predicted(h, normal)
		for i in 30:
			await process_frame
	for i in 60:
		await process_frame
	_save(args["out"] + "_final.png")
	quit()


func _save(path: String) -> void:
	root.get_texture().get_image().save_png(path)
	print("HITFX: ", path)
