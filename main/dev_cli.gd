extends Node
## Аргументы командной строки для тестов (после «--»):
##   --host | --join=IP   автостарт без меню;  --name=Имя  --port=7777
##   --level=res://…tscn          уровень хоста вместо start_level;  --no-enemies  без врагов
##   --warp=x,y,z,yaw[,pitch]@сек[;…] поставить своего игрока в точку (pitch — наклон головы)
##   --dump=сек[,сек…]            напечатать игроков и их позиции
##   --press=interact@3,move_forward@4-6   нажать действие (тап или удержание)
##   --shot=сек[,сек…] --shot-path=файл.png  скриншот окна (несколько — файл_1.png, файл_2.png…);  --quit=сек  выход
##   --key=E@сек[,…]              настоящее нажатие клавиши (InputEventKey, physical_keycode), как у игрока
##   --lmb=сек[,…]                настоящий клик левой кнопкой мыши в центр окна (удар)
##   --click=ИмяКнопки@сек[,…]   клик мышью по кнопке UI (первая видимая нода с таким именем)
##   --give=id@сек[,…]            хост кладёт предмет (items/data/<id>.tres) своему игроку
##   --money=N@сек  хост: деньги в кошелёк;  --oil=N@сек[,…]  хост: масло своему фонарю;  --kill=сек  убить своего игрока
##   --trace=сек-сек              печатать позицию и скорость своего игрока каждые 0.1 с
##   --enemies=skeleton_archer,zombie  хост ставит только этих врагов (часть пути сцены)
##   --combat-log                 печатать удары по своему игроку: урон, блок (цена), отбив, пробой
##   --auto-block=0.1             поднимать блок за столько секунд до прилёта снаряда (отбив — до 0.2)
##   --flag-time=сек              хост: флаг поднимается за столько секунд (быстрая проверка захвата)
##   --god                        свой игрок не получает урона (проверка волн и ловушек)
##   --map=сек[,сек…]             открыть или закрыть карту (как M)
##   --wheel=сек[,сек…]           прокрутка колеса мыши вниз (на открытой карте — другой слой)
##   --fps=сек[,сек…]             напечатать FPS, время кадра и число объектов в кадре
##   --voice-tone=Гц@сек-сек      вместо микрофона слать в голосовой чат тон (проверка без речи)
##   --voice-log                  раз в секунду: кто говорит, тембр, громкость и частота на шине Voice
##   --mic=off|ptt|voice[,порог]  режим микрофона на этот запуск (настройки не трогает); порог — для voice
##   --hurt=N@сек[,…]             ранить своего игрока на N HP
##   --horror=сек[,…]             хост: хоррор-моб начинает охоту сейчас;  --horror-log  печатать ход охоты
##   --mimic=сек[,…]              хост: проиграть чужой голос из норы (нужна запомненная фраза)
##   --face-horror=сек[,…]        повернуть своего игрока лицом к хоррор-мобу (снимок моба);  --face-enemy — к ближайшему врагу
##   --warp-horror=м@сек[,…]      встать в стольких метрах от хоррор-моба лицом к нему (спасение напарника)
##   --xp=N@сек[,…]               хост: опыт партии;  --liberate=part_1@сек  хост: часть освобождена (цели)

var _args: Dictionary = {}
## Снаряды, перед которыми --auto-block уже поднимал блок.
var _blocked_projectiles: Dictionary = {}
## Слушает шину Voice для --voice-log.
var _voice_capture: AudioEffectCapture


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
	if _args.has("enemies"):
		get_parent().set("enemy_filter", _args["enemies"].split(","))
	if _args.has("combat-log"):
		Events.player_spawned.connect(_on_player_spawned_log)
		get_tree().node_added.connect(_on_node_added_log)
	if _args.has("fps"):
		for t in _args["fps"].split(","):
			_after(float(t), _print_fps)
	if _args.has("map"):
		for t in _args["map"].split(","):
			_after(float(t), _send_action.bind(&"map", true))
			_after(float(t) + 0.1, _send_action.bind(&"map", false))
	if _args.has("wheel"):
		for t in _args["wheel"].split(","):
			_after(float(t), _send_wheel)
	if _args.has("flag-time"):
		get_tree().node_added.connect(_on_node_added_flag)
	if _args.has("god"):
		Events.player_spawned.connect(_on_player_spawned_god)
	if _args.has("mic"):
		var mic: PackedStringArray = _args["mic"].split(",")
		GameSettings.mic_mode = {"off": GameSettings.MicMode.OFF, "ptt": GameSettings.MicMode.PUSH_TO_TALK,
			"voice": GameSettings.MicMode.VOICE}[mic[0]]
		if mic.size() > 1:
			GameSettings.mic_threshold = float(mic[1])
	if _args.has("voice-tone"):
		var spec: PackedStringArray = _args["voice-tone"].split("@")
		var span: PackedStringArray = spec[1].split("-")
		_after(float(span[0]), func() -> void: Voice.test_tone_hz = float(spec[0]))
		_after(float(span[1]), func() -> void: Voice.test_tone_hz = 0.0)
	if _args.has("voice-log"):
		_voice_capture = AudioEffectCapture.new()
		AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Voice"), _voice_capture)
		var timer := Timer.new()
		timer.autostart = true
		timer.timeout.connect(_voice_log)
		add_child(timer)
	if _args.has("hurt"):
		for item in _args["hurt"].split(","):
			var spec: PackedStringArray = item.split("@")
			_after(float(spec[1]), func() -> void:
				var me := _own_player()
				if me:
					me.get_combat().call("_take_damage", float(spec[0]))
					print("DevCli: hurt %s → hp=%.0f" % [spec[0], me.get_health().hp]))
	if _args.has("horror-log"):
		HorrorDirector.log_enabled = true
	if _args.has("horror"):
		for t in _args["horror"].split(","):
			_after(float(t), func() -> void:
				var director := HorrorDirector.of(get_tree())
				if director and multiplayer.is_server():
					director.force_hunt()
					print("DevCli: horror"))
	if _args.has("xp"):
		for item in _args["xp"].split(","):
			var spec: PackedStringArray = item.split("@")
			_after(float(spec[1]), func() -> void:
				GameState.add_xp(int(spec[0]))
				print("DevCli: xp=%d ур=%d навыки=%s" % [GameState.xp, GameState.get_level(), GameState.skill_ranks]))
	if _args.has("liberate"):
		for item in _args["liberate"].split(","):
			var spec: PackedStringArray = item.split("@")
			_after(float(spec[1]), func() -> void: GameState.liberate(StringName(spec[0])))
	if _args.has("face-horror"):
		for t in _args["face-horror"].split(","):
			_after(float(t), _face_group.bind(Horror.GROUP))
	if _args.has("warp-horror"):
		for item in _args["warp-horror"].split(","):
			var spec: PackedStringArray = item.split("@")
			_after(float(spec[1]), _warp_to_horror.bind(float(spec[0])))
	if _args.has("face-enemy"):
		for t in _args["face-enemy"].split(","):
			_after(float(t), _face_group.bind(&"enemies"))
	if _args.has("mimic"):
		for t in _args["mimic"].split(","):
			_after(float(t), func() -> void:
				var director := HorrorDirector.of(get_tree())
				if director and multiplayer.is_server():
					director.force_mimic()
					print("DevCli: mimic"))
	if _args.has("host"):
		Net.host(player_name, port)
	elif _args.has("join"):
		Net.join(player_name, _args["join"], port)
	if _args.has("warp"):
		for item in _args["warp"].split(";"):
			var spec: PackedStringArray = item.split("@")
			_after(float(spec[1]) if spec.size() > 1 else 0.0, _warp.bind(spec[0]))
	if _args.has("press"):
		for item in _args["press"].split(","):
			_schedule_press(item)
	if _args.has("click"):
		for item in _args["click"].split(","):
			var spec: PackedStringArray = item.split("@")
			_after(float(spec[1]), _click.bind(spec[0]))
	if _args.has("key"):
		for item in _args["key"].split(","):
			var spec: PackedStringArray = item.split("@")
			var keycode := OS.find_keycode_from_string(spec[0])
			_after(float(spec[1]), _send_key.bind(keycode, true))
			_after(float(spec[1]) + 0.1, _send_key.bind(keycode, false))
	if _args.has("money"):
		var spec: PackedStringArray = _args["money"].split("@")
		_after(float(spec[1]), func() -> void: GameState.add_money(int(spec[0])))
	if _args.has("oil"):
		for item in _args["oil"].split(","):
			var spec: PackedStringArray = item.split("@")
			_after(float(spec[1]), func() -> void:
				var loadout := LoadoutComponent.of_peer(get_tree(), multiplayer.get_unique_id())
				loadout.add_oil(float(spec[0]) - loadout.oil))
	if _args.has("kill"):
		_after(float(_args["kill"]), func() -> void:
			for node in get_tree().get_nodes_in_group("players"):
				if node.is_multiplayer_authority():
					# Через бой, как настоящий удар: он и объявляет смерть.
					(node as Player).get_combat().call("_take_damage", 10000.0)
					print("DevCli: kill"))
	if _args.has("lmb"):
		for t in _args["lmb"].split(","):
			_after(float(t), _send_lmb.bind(true))
			_after(float(t) + 0.08, _send_lmb.bind(false))
	if _args.has("give"):
		for item in _args["give"].split(","):
			var spec: PackedStringArray = item.split("@")
			_after(float(spec[1]), _give.bind(StringName(spec[0])))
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
		_after(float(_args["quit"]), Callable(get_parent(), "request_quit"))


func _process(_delta: float) -> void:
	if _args.has("auto-block"):
		_auto_block(float(_args["auto-block"]))


## Поднять блок перед прилётом снаряда в своего игрока (проверка отбива).
func _auto_block(lead: float) -> void:
	var container := get_tree().root.find_child("Projectiles", true, false)
	var me := _own_player()
	if container == null or me == null:
		return
	for projectile: Projectile in container.get_children():
		if _blocked_projectiles.has(projectile.get_instance_id()) or projectile.velocity.length() < 1.0:
			continue
		var to_me := me.global_position + Vector3.UP * 1.2 - projectile.global_position
		var closing := to_me.dot(projectile.velocity.normalized())
		if closing <= 0.0 or closing / projectile.velocity.length() > lead:
			continue
		_blocked_projectiles[projectile.get_instance_id()] = true
		print("DevCli: auto-block за %.2f с до попадания" % (closing / projectile.velocity.length()))
		_send_action(&"block", true)
		_after(0.7, _send_action.bind(&"block", false))


func _own_player() -> Player:
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority():
			return node as Player
	return null


func _on_player_spawned_log(peer_id: int) -> void:
	if peer_id != multiplayer.get_unique_id():
		return
	var me := _own_player()
	if me == null:
		return
	var combat := me.get_combat()
	var stamina := me.get_stamina()
	combat.took_damage.connect(func(amount: float) -> void:
		print("COMBAT: %.2f с урон %.1f hp=%.0f" % [Time.get_ticks_msec() / 1000.0, amount, me.get_health().hp]))
	combat.blocked_hit.connect(func(cost: float) -> void:
		print("COMBAT: блок, выносливость −%.1f → %.1f" % [cost, stamina.stamina]))
	combat.parried.connect(func() -> void:
		print("COMBAT: отбив, выносливость %.1f" % stamina.stamina))
	combat.guard_broken.connect(func() -> void: print("COMBAT: блок пробит"))
	combat.state_changed.connect(func(state: int) -> void:
		if state == PlayerCombat.State.CLINCH:
			print("COMBAT: клинч, выносливость %.1f" % stamina.stamina))
	combat.clinch_ended.connect(func(won: bool) -> void:
		print("COMBAT: клинч %s, выносливость %.1f" % ["выигран" if won else "проигран", stamina.stamina]))


func _on_node_added_log(node: Node) -> void:
	var enemy := node as Enemy
	if enemy == null:
		return
	enemy.hit_blocked.connect(func() -> void: print("ENEMY: %s — удар в щит" % enemy.name))
	enemy.ready.connect(func() -> void:
		var health := enemy.get_node("%Health") as HealthComponent
		health.damaged.connect(func(amount: float) -> void:
			print("ENEMY: %s урон %.0f hp=%.0f" % [enemy.name, amount, health.hp])), CONNECT_ONE_SHOT)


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


func _send_wheel() -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_WHEEL_DOWN
		event.pressed = pressed
		event.position = get_viewport().get_visible_rect().size * 0.5
		Input.parse_input_event(event)
	print("DevCli: колесо")


func _send_key(keycode: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = pressed
	Input.parse_input_event(event)
	if pressed:
		print("DevCli: key ", OS.get_keycode_string(keycode))


func _send_lmb(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = get_viewport().get_visible_rect().size * 0.5
	event.global_position = event.position
	Input.parse_input_event(event)
	if pressed:
		print("DevCli: lmb")


func _warp(spec: String) -> void:
	var v := spec.split(",")
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority():
			var player := node as Player
			player.velocity = Vector3.ZERO
			player.global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
			if v.size() > 3:
				player.rotation.y = deg_to_rad(float(v[3]))
			if v.size() > 4:
				(player.get_node("%Head") as Node3D).rotation.x = deg_to_rad(float(v[4]))
			print("DevCli: warp ", player.global_position)
			return
	print("DevCli: warp — своего игрока нет")


func _location_name(player: Player) -> String:
	var area := LocationArea.locate(get_tree(), player.global_position + Vector3.UP * 0.9)
	return "%s / %s" % [area.region, area.display_name] if area else "—"


func _warp_to_horror(distance: float) -> void:
	var horror := get_tree().get_first_node_in_group(Horror.GROUP) as Node3D
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority() and horror:
			var player := node as Node3D
			var away := player.global_position - horror.global_position
			away.y = 0.0
			away = away.normalized() if away.length() > 0.1 else Vector3.BACK
			player.global_position = horror.global_position + away * distance
			_face_group(Horror.GROUP)
			return
	print("DevCli: warp-horror — нет моба или игрока")


func _face_group(group: StringName) -> void:
	for node in get_tree().get_nodes_in_group("players"):
		if not node.is_multiplayer_authority():
			continue
		var player := node as Node3D
		var target: Node3D = null
		for other in get_tree().get_nodes_in_group(group):
			if other.has_method("is_dead") and other.is_dead():
				continue
			if target == null or (other as Node3D).global_position.distance_to(player.global_position) \
					< target.global_position.distance_to(player.global_position):
				target = other as Node3D
		if target == null:
			break
		var to := target.global_position + Vector3.UP * 1.3 - (player.global_position + Vector3.UP * 1.6)
		player.rotation.y = atan2(-to.x, -to.z)
		(player.get_node("%Head") as Node3D).rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		print("DevCli: face %s %s" % [group, target.global_position.snapped(Vector3.ONE * 0.1)])
		return
	print("DevCli: face %s — нет цели или игрока" % group)


func _give(item_id: StringName) -> void:
	var inventory := InventoryComponent.of_peer(get_tree(), multiplayer.get_unique_id())
	var item := ItemData.find(item_id)
	print("DevCli: give %s → %s" % [item_id, inventory.try_take(item) if inventory and item else false])


func _click(button_name: String) -> void:
	var button: BaseButton = null
	for node in get_tree().root.find_children(button_name, "BaseButton", true, false):
		if (node as BaseButton).is_visible_in_tree():
			button = node
			break
	if button == null:
		print("DevCli: click — нет видимой кнопки ", button_name)
		return
	# Настоящий клик мышью в центр кнопки: координаты канваса → пиксели окна.
	var point := get_tree().root.get_final_transform() * button.get_global_rect().get_center()
	print("DevCli: click ", button_name, " @", point.round())
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		Input.parse_input_event(event)


func _dump() -> void:
	var lines := []
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as Node3D
		var inventory := (player as Player).get_inventory()
		var loadout := (player as Player).get_loadout()
		var levels := []
		for slot in loadout.gear.size():
			var data := loadout.get_gear(slot)
			levels.append(data.level if data else 0)
		var target := (player as Player).get_interact_target() if player.is_multiplayer_authority() else null
		lines.append("%s%s «%s» @%s hp=%.0f/%.0f ур=%s масло=%.0f рюкзак=%s руки=%s%s" % [player.name, "*" if player.is_multiplayer_authority() else "", player.get("player_name"),
			player.global_position.snapped(Vector3.ONE * 0.1), (player as Player).get_health().hp, (player as Player).get_health().max_hp,
			levels, loadout.oil, inventory.slots, inventory.held,
			" смотрит=«%s»" % target.prompt if target else ""])
	var enemies := []
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		enemies.append("%s hp=%.0f st=%s @%s" % [enemy.name, enemy.get_node("%Health").hp, enemy.get("anim_state"), enemy.global_position.snapped(Vector3.ONE * 0.1)])
	var items := []
	for node in get_tree().get_nodes_in_group("world_items"):
		var item := node as WorldItem
		items.append("%s@%s" % [item.data.id, item.global_position.snapped(Vector3.ONE * 0.01)])
	var corpses := []
	for node in get_tree().get_nodes_in_group("corpses"):
		var corpse := node as Corpse
		corpses.append("%s @%s %s" % [corpse.get_title(), corpse.global_position.snapped(Vector3.ONE * 0.1), corpse.get_bag().entries])
	var horrors := []
	for node in get_tree().get_nodes_in_group(Horror.GROUP):
		var horror := node as Horror
		horrors.append("%s @%s" % [Horror.State.keys()[horror.anim_state], horror.global_position.snapped(Vector3.ONE * 0.1)])
	var director := HorrorDirector.of(get_tree())
	var mine := get_tree().get_nodes_in_group("players").filter(func(n: Node) -> bool: return n.is_multiplayer_authority())
	var me: Array = get_tree().get_nodes_in_group("players").filter(func(n: Node) -> bool: return n.is_multiplayer_authority())
	if not me.is_empty():
		var p := me[0] as Player
		print("DevCli: опыт xp=%d ур=%d навыки=%s мои: hp=%.0f/%.0f выносл=%.0f урон=%.1f удар=%.2fс локация=%s" % [GameState.xp,
			GameState.get_level(), GameState.skill_ranks, p.get_health().hp, p.get_health().max_hp,
			p.get_stamina().max_stamina, p.get_combat().weapon.damage, p.get_combat().weapon.attack_duration,
			_location_name(p)])
	print("DevCli: horror мобы=%s режиссёр=[%s] мой бой=%s" % [horrors, director.status() if director else "нет",
		PlayerCombat.State.keys()[(mine[0] as Player).get_combat().state] if not mine.is_empty() else "?"])
	print("DevCli: dump id=%d деньги=%d players=%s enemies=[%s] items=[%s] corpses=[%s]" % [multiplayer.get_unique_id(), GameState.money,
		", ".join(lines), "; ".join(enemies), "; ".join(items), "; ".join(corpses)])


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


func _on_node_added_flag(node: Node) -> void:
	if node is Flagpole:
		var flag := node as Flagpole
		flag.data = flag.data.duplicate()
		flag.data.raise_time = float(_args["flag-time"])


## Бессмертие своего игрока: урон тут же возвращается.
func _on_player_spawned_god(peer_id: int) -> void:
	if peer_id != multiplayer.get_unique_id():
		return
	var player := get_tree().get_nodes_in_group("players").filter(
		func(p: Node) -> bool: return p.name == str(peer_id)).front() as Player
	if player:
		var health := player.get_health()
		health.damaged.connect(func(_amount: float) -> void: health.hp = health.max_hp)
		print("DevCli: god")


func _print_fps() -> void:
	var player := get_tree().get_nodes_in_group("players").filter(
		func(p: Node) -> bool: return p.is_multiplayer_authority())
	var where: Vector3 = (player[0] as Node3D).global_position if not player.is_empty() else Vector3.ZERO
	print("DevCli: fps=%d кадр=%.1f мс объектов=%d примитивов=%d вызовов=%d врагов=%d @%s" % [
		Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		get_tree().get_nodes_in_group("enemies").size(), where.snapped(Vector3.ONE * 0.1)])


## Что слышно на шине Voice за последнюю секунду: громкость и частота по переходам через ноль.
func _voice_log() -> void:
	var frames := _voice_capture.get_buffer(_voice_capture.get_frames_available())
	var sum := 0.0
	var crossings := 0
	var previous := 0.0
	for frame in frames:
		var sample := (frame.x + frame.y) * 0.5
		sum += sample * sample
		if previous <= 0.0 and sample > 0.0:
			crossings += 1
		previous = sample
	var seconds := frames.size() / AudioServer.get_mix_rate()
	var speakers := []
	for peer_id in Voice.get_speaking_peers():
		var player := get_tree().get_nodes_in_group("players").filter(
			func(p: Node) -> bool: return p.name == str(peer_id)).front() as Player
		speakers.append("%d тембр=%.2f hp=%.0f" % [peer_id,
			player.get_voice_speaker().get_pitch() if player else 0.0, player.get_health().hp if player else 0.0])
	print("VOICE: id=%d говорят=[%s] микрофон=%.4f шина: rms=%.4f частота=%.0f Гц (%.2f с)" % [
		multiplayer.get_unique_id(), "; ".join(speakers), Voice.mic_level,
		sqrt(sum / maxi(frames.size(), 1)), crossings / maxf(seconds, 0.001), seconds])
