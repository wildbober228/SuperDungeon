extends SceneTree
## redot --headless --path . --script tools/room_sound_check.gd
## Проверка без аудиоустройства. Сигнал воспроизведения и границы, не громкость.


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var locations := (load("res://levels/world/locations/locations.tscn") as PackedScene).instantiate()
	root.add_child(locations)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	var failures: Array[String] = []
	for room_name in ["Hall", "Kitchen", "Wine", "Dungeon", "Crypt", "Cistern",
			"Chapel", "Barracks", "Infirmary", "Library"]:
		var sound := locations.get_node_or_null(room_name + "/Ambience") as AudioStreamPlayer3D
		if not sound or not sound.stream or sound.bus != &"Ambient":
			failures.append(room_name + " — нет источника или шины")
			continue
		sound.set_process(false)
		camera.global_position = sound.global_position
		sound.call("_process", 1.0)
		sound.call("_process", 3.0)
		if not sound.playing:
			failures.append(room_name + " — звук не включился")
		camera.global_position += Vector3.UP * 15.0
		sound.stop()
		await physics_frame
		await physics_frame
		sound.call("_process", 45.0)
		if sound.playing:
			failures.append(room_name + " — звук на другом этаже")
	var door := (load("res://levels/pieces/door/door.tscn") as PackedScene).instantiate()
	root.add_child(door)
	door.set("is_open", true)
	var creak := door.get_node("Creak") as AudioStreamPlayer3D
	if not creak.playing:
		failures.append("Дверь — нет скрипа")
	door.queue_free()
	locations.queue_free()
	await create_timer(0.25).timeout
	for failure in failures:
		push_error(failure)
	print("Проверка 10 комнат и двери. Ошибок — ", failures.size())
	quit(0 if failures.is_empty() else 1)
