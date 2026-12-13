extends Node
## Аргументы командной строки для тестов (после «--»):
##   --host | --join=IP   автостарт без меню;  --name=Имя  --port=7777
##   --level=res://…tscn          уровень хоста вместо start_level;  --no-enemies  без врагов
##   --warp=x,y,z,yaw@сек         поставить своего игрока в точку
##   --dump=сек[,сек…]            напечатать игроков и их позиции
##   --press=interact@3,move_forward@4-6   нажать действие (тап или удержание)
##   --shot=сек[,сек…] --shot-path=файл.png  скриншот окна (несколько — файл_1.png, файл_2.png…);  --quit=сек  выход
##   --trace=сек-сек              печатать позицию и скорость своего игрока каждые 0.1 с

var _args: Dictionary = {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	if _args.is_empty():
		return
	print("DevCli: ", _args)
	_start.call_deferred()


func _start() -> void:
	var player_name: String = _args.get("name", "")
	var port := int(_args.get("port", Net.DEFAULT_PORT))
	if _args.has("level"):
		get_parent().set("start_level", load(_args["level"]))
	if _args.has("no-enemies"):
		get_parent().set("spawn_enemies", false)
	if _args.has("host"):
		Net.host(player_name, port)
	elif _args.has("join"):
		Net.join(player_name, _args["join"], port)
	if _args.has("warp"):
		var spec: PackedStringArray = _args["warp"].split("@")
		_after(float(spec[1]) if spec.size() > 1 else 0.0, _warp.bind(spec[0]))
	if _args.has("press"):
		for item in _args["press"].split(","):
			_schedule_press(item)
	if _args.has("shot"):
		var times: PackedStringArray = _args["shot"].split(",")
		for i in times.size():
			_after(float(times[i]), _shot.bind(i + 1 if times.size() > 1 else 0))
	if _args.has("dump"):
		for t in _args["dump"].split(","):
			_after(float(t), _dump)
	if _args.has("trace"):
		var span: PackedStringArray = _args["trace"].split("-")
		var t := float(span[0])
		while t <= float(span[1]) + 0.001:
			_after(t, _trace.bind(t))
			t += 0.1
	if _args.has("quit"):
		_after(float(_args["quit"]), get_tree().quit)


func _schedule_press(item: String) -> void:
	var spec := item.split("@")
	var action := StringName(spec[0])
	var times := spec[1].split("-")
	var start := float(times[0])
	var stop := float(times[1]) if times.size() > 1 else start + 0.1
	_after(start, _send_action.bind(action, true))
	_after(stop, _send_action.bind(action, false))


# Событие, а не Input.action_press: его видят и опрос, и _unhandled_input (E).
func _send_action(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	if pressed:
		print("DevCli: press ", action)


func _warp(spec: String) -> void:
	var v := spec.split(",")
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority():
			var player := node as Node3D
			player.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
			if v.size() > 3:
				player.rotation.y = deg_to_rad(float(v[3]))
			print("DevCli: warp ", player.global_position)
			return
	print("DevCli: warp — своего игрока нет")


func _dump() -> void:
	var lines := []
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as Node3D
		lines.append("%s%s «%s» @%s" % [player.name, "*" if player.is_multiplayer_authority() else "", player.get("player_name"), player.global_position.snapped(Vector3.ONE * 0.1)])
	var enemies := []
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		enemies.append("%s hp=%.0f st=%s @%s" % [enemy.name, enemy.get_node("%Health").hp, enemy.get("anim_state"), enemy.global_position.snapped(Vector3.ONE * 0.1)])
	print("DevCli: dump id=%d players=%s enemies=[%s]" % [multiplayer.get_unique_id(), ", ".join(lines), "; ".join(enemies)])


func _trace(t: float) -> void:
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority():
			var player := node as CharacterBody3D
			var v := player.velocity
			var combat := (player as Player).get_combat()
			print("DevCli: trace t=%.1f pos=%s speed=%.2f vy=%.2f floor=%s state=%s hp=%.0f st=%.1f clinch=%.2f" % [t, player.global_position.snapped(Vector3.ONE * 0.01), Vector2(v.x, v.z).length(), v.y, player.is_on_floor(),
				PlayerCombat.State.keys()[combat.state], player.get_node("%Health").hp, player.get_node("%Stamina").stamina, combat.clinch_progress])
			return


func _shot(index: int) -> void:
	var path: String = _args.get("shot-path", "user://shot.png")
	if index > 0:
		path = "%s_%d.%s" % [path.get_basename(), index, path.get_extension()]
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("DevCli: shot ", path, " err=", err)


func _after(seconds: float, callable: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(callable)
