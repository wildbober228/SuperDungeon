class_name HorrorDirector
extends Node3D
## Режиссёр охоты хоррор-моба. Считает хост. Пока игроки под землёй, копится тревога: от времени,
## бега, ударов и сильнее всего от голоса (Voice.speaking). На 1.0 начинается охота: в стене
## слышен скрежет, моб вылезает из норы рядом с самым шумным игроком; уйдя в нору от взгляда,
## выходит из другой. После хвата или по времени охота кончается, наступает покой.
## Ещё режиссёр запоминает обрывки речи игроков и проигрывает их из нор (подражание голосам).
## Ставится в castle.tscn. Числа — в HorrorData.

enum Phase { QUIET, HUNT, CALM }

const GROUP := &"horror_director"

## DevCli --horror-log: печатать ход охоты.
static var log_enabled: bool = false

@export var data: HorrorData
@export var horror_scene: PackedScene
@export var voice_config: VoiceConfig
## Логово: здесь ложатся останки тех, кого убил моб.
@export var lair_path: NodePath = ^"../Cellars/Lair"

var alarm: float = 0.0
var phase: Phase = Phase.QUIET

var _phase_left: float = 0.0
var _hunt_left: float = 0.0
var _emerge_in: float = 0.0
var _next_hole: HorrorHole
var _horror: Horror
## peer_id → сколько шумел недавно (по этому выбирается жертва).
var _noise: Dictionary[int, float] = {}
var _swings: Dictionary[int, int] = {}
# Голоса: peer_id → идущая запись {frames, last} и готовые фразы (каждая — список кадров).
var _recording: Dictionary[int, Dictionary] = {}
var _phrases: Dictionary[int, Array] = {}
var _mimic_in: float = 0.0
var _mimic_queue: Array = []
var _mimic_debt: float = 0.0

@onready var _mimic: MimicSpeaker = %Mimic


## Можно ли охотиться на игрока: жив и стоит в охотничьей локации (погреба, помещения
## неосвобождённых частей замка; LocationArea.hunting).
static func is_huntable(player: Player) -> bool:
	if not player.is_alive():
		return false
	var area := LocationArea.locate(player.get_tree(), player.global_position + Vector3.UP * 0.9)
	return area != null and area.is_hunting_ground()


static func of(tree: SceneTree) -> HorrorDirector:
	return tree.get_first_node_in_group(GROUP) as HorrorDirector


func _ready() -> void:
	add_to_group(GROUP)
	if multiplayer.is_server():
		Voice.speaking.connect(_on_speaking)
		Voice.frame_heard.connect(_on_voice_frame)
		_mimic_in = randf_range(data.mimic_interval.x, data.mimic_interval.y)


## Состояние одной строкой (DevCli --dump).
func status() -> String:
	return "фаза=%s тревога=%.2f охота=%.0fс моб=%s фраз=%s" % [Phase.keys()[phase], alarm, maxf(_hunt_left, 0.0),
		Horror.State.keys()[_horror.anim_state] if is_instance_valid(_horror) else "нет",
		_phrases.keys().map(func(peer: int) -> String: return "%d:%d" % [peer, _phrases[peer].size()])]


## DevCli: начать охоту сейчас.
func force_hunt() -> void:
	if phase != Phase.HUNT:
		phase = Phase.QUIET
		alarm = 1.0


## DevCli: проиграть чужой голос сейчас.
func force_mimic() -> void:
	var players := _huntable_players()
	if players.is_empty():
		for node in get_tree().get_nodes_in_group("players"):
			players.append(node as Player)
	if not players.is_empty():
		_play_mimic(players[0])


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	var hunted := _huntable_players()
	for peer in _noise:
		_noise[peer] = maxf(_noise[peer] - data.noise_decay * delta, 0.0)
	for player in hunted:
		var peer := player.name.to_int()
		var gain := data.alarm_per_second * delta
		var walk := player.stats.walk_speed * (1.0 + player.get_skill_bonus(SkillData.Stat.MOVE_SPEED))
		if player.move_speed > walk * 1.25:
			gain += data.alarm_sprint * delta * _quiet(player)
		var swings := player.get_combat().swing_count
		if _swings.get(peer, swings) != swings:
			gain += data.alarm_swing * _quiet(player)
		_swings[peer] = swings
		_add_noise(peer, gain)
	match phase:
		Phase.QUIET:
			if hunted.is_empty():
				alarm = maxf(alarm - data.alarm_decay * delta, 0.0)
			elif alarm >= 1.0:
				_start_hunt()
		Phase.HUNT:
			_update_hunt(delta, hunted)
		Phase.CALM:
			_phase_left -= delta
			if _phase_left <= 0.0:
				phase = Phase.QUIET
				alarm = 0.0
				_log("покой кончился")
	_close_phrases()
	_update_mimic(delta, hunted)
	_pump_mimic(delta)


func _huntable_players() -> Array[Player]:
	var result: Array[Player] = []
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as Player
		if player and is_huntable(player):
			result.append(player)
	return result


## Навык «Тихий шаг»: бег, удары и голос этого игрока будят моба слабее.
func _quiet(player: Player) -> float:
	return maxf(1.0 - player.get_skill_bonus(SkillData.Stat.QUIET), 0.2)


func _add_noise(peer: int, amount: float) -> void:
	_noise[peer] = _noise.get(peer, 0.0) + amount
	if phase == Phase.QUIET:
		alarm = minf(alarm + amount, 1.0)


func _on_speaking(peer_id: int, loudness: float) -> void:
	for player in _huntable_players():
		if player.name.to_int() == peer_id:
			var weight := clampf(loudness / data.voice_reference_loudness, 0.5, 2.0)
			_add_noise(peer_id, data.alarm_voice * weight * voice_config.frame_ms / 1000.0 * _quiet(player))


# --- Охота ---

func _start_hunt() -> void:
	phase = Phase.HUNT
	_hunt_left = data.hunt_time
	_emerge_in = data.first_emerge_delay
	_next_hole = null
	_log("охота началась")


func _update_hunt(delta: float, hunted: Array[Player]) -> void:
	_hunt_left -= delta
	if _horror != null:
		if not is_instance_valid(_horror):
			# Моба убрали без нас (новая вылазка).
			_horror = null
			_on_horror_left(Horror.Leave.LOST)
		elif _hunt_left <= 0.0:
			_horror.give_up()
		return
	if _hunt_left <= 0.0 or hunted.is_empty():
		_end_hunt(data.calm_after_hunt)
		return
	_emerge_in -= delta
	# Нору выбираем заранее: в ней слышен скрежет.
	if _next_hole == null and _emerge_in <= data.scrape_lead:
		_next_hole = _pick_hole(_pick_target(hunted), hunted)
		if _next_hole:
			_next_hole.play_scrape.rpc()
	if _emerge_in <= 0.0:
		_emerge(hunted)


func _emerge(hunted: Array[Player]) -> void:
	var target := _pick_target(hunted)
	var hole := _next_hole if is_instance_valid(_next_hole) else _pick_hole(target, hunted)
	var root := get_tree().get_first_node_in_group("enemies_root")
	_next_hole = null
	if hole == null or root == null:
		_emerge_in = 3.0
		return
	var horror := horror_scene.instantiate() as Horror
	var facing := hole.facing()
	horror.position = hole.exit_position()
	horror.rotation.y = atan2(-facing.x, -facing.z)
	horror.target = target
	var lair := get_node_or_null(lair_path) as Node3D
	horror.lair_position = lair.global_position if lair else hole.exit_position()
	horror.left.connect(_on_horror_left)
	root.add_child(horror, true)
	_horror = horror
	_log("вылез из норы %s за игроком %s" % [hole.global_position.snapped(Vector3.ONE * 0.1), target.name])


func _on_horror_left(reason: Horror.Leave) -> void:
	_horror = null
	_log("ушёл в нору: %s" % Horror.Leave.keys()[reason])
	if reason == Horror.Leave.FLED or reason == Horror.Leave.DRAGGED:
		_end_hunt(data.calm_after_grab)
	elif _hunt_left > 0.0:
		_emerge_in = randf_range(data.reemerge_delay.x, data.reemerge_delay.y)
		_next_hole = null
	else:
		_end_hunt(data.calm_after_hunt)


func _end_hunt(calm: float) -> void:
	phase = Phase.CALM
	_phase_left = calm
	alarm = 0.0
	_noise.clear()
	_log("охота кончилась, покой %d с" % roundi(calm))


## Жертва — тот, кто больше шумел.
func _pick_target(hunted: Array[Player]) -> Player:
	var best: Player = null
	var best_noise := -1.0
	for player in hunted:
		var noise: float = _noise.get(player.name.to_int(), 0.0) + randf() * 0.01
		if noise > best_noise:
			best_noise = noise
			best = player
	return best


## Нора для выхода: на своём этаже, в hole_range от жертвы, вне поля зрения игроков, лучше со спины.
func _pick_hole(target: Player, players: Array[Player]) -> HorrorHole:
	if target == null:
		return null
	var best: HorrorHole = null
	var best_score := INF
	var forward := -target.global_basis.z
	for node in get_tree().get_nodes_in_group(HorrorHole.GROUP):
		var hole := node as HorrorHole
		if not hole.is_open():
			continue
		var point := hole.exit_position()
		var to := point - target.global_position
		if absf(to.y) > 2.0 or to.length() < data.hole_range.x:
			continue
		var score := to.length() + randf() * 4.0
		if to.length() > data.hole_range.y:
			score += 40.0
		if _in_sight(point + Vector3.UP * 1.2, players):
			score += 25.0
		if forward.dot(to.normalized()) > 0.0:
			score += 6.0
		if score < best_score:
			best_score = score
			best = hole
	return best


## Видит ли точку кто-то из игроков (в поле зрения и без стены).
func _in_sight(point: Vector3, players: Array[Player]) -> bool:
	var space := get_world_3d().direct_space_state
	for player in players:
		var eye := player.global_position + Vector3.UP * 1.6
		var to := point - eye
		if to.length() > 30.0:
			continue
		var look := Basis.from_euler(Vector3(player.sync_pitch, player.sync_yaw, 0.0)) * Vector3.FORWARD
		if rad_to_deg(look.angle_to(to.normalized())) > 65.0:
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point, 1)).is_empty():
			return true
	return false


# --- Подражание голосам ---

## Хост слышит кадр речи (свой или чужой): складываем во фразу.
func _on_voice_frame(peer_id: int, packet: PackedByteArray) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if not _recording.has(peer_id):
		_recording[peer_id] = {"frames": [], "last": now}
	var record := _recording[peer_id]
	(record["frames"] as Array).append(packet)
	record["last"] = now
	if (record["frames"] as Array).size() * voice_config.frame_ms / 1000.0 >= data.phrase_length.y:
		_finish_phrase(peer_id)


## Тишина дольше phrase_gap — фраза кончилась.
func _close_phrases() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for peer_id: int in _recording.keys():
		if now - float(_recording[peer_id]["last"]) > data.phrase_gap:
			_finish_phrase(peer_id)


func _finish_phrase(peer_id: int) -> void:
	var frames: Array = _recording[peer_id]["frames"]
	_recording.erase(peer_id)
	if frames.size() * voice_config.frame_ms / 1000.0 < data.phrase_length.x:
		return
	if not _phrases.has(peer_id):
		_phrases[peer_id] = []
	_phrases[peer_id].append(frames)
	if _phrases[peer_id].size() > data.phrases_per_player:
		_phrases[peer_id].pop_front()


func _update_mimic(delta: float, hunted: Array[Player]) -> void:
	if phase == Phase.CALM or hunted.is_empty() or _horror != null or not _mimic_queue.is_empty():
		return
	if phase == Phase.QUIET and alarm < data.mimic_min_alarm:
		return
	_mimic_in -= delta
	if _mimic_in <= 0.0:
		_mimic_in = randf_range(data.mimic_interval.x, data.mimic_interval.y)
		_play_mimic(_pick_target(hunted))


## Проиграть слушателю фразу — лучше чужую — из норы неподалёку.
func _play_mimic(listener: Player) -> bool:
	var listener_id := listener.name.to_int()
	var speakers: Array = _phrases.keys().filter(func(peer: int) -> bool: return peer != listener_id)
	if speakers.is_empty():
		speakers = _phrases.keys()
	if speakers.is_empty():
		return false
	var speaker: int = speakers.pick_random()
	var phrase: Array = (_phrases[speaker] as Array).pick_random()
	var at := _pick_mimic_point(listener)
	_mimic_begin.rpc(at)
	_mimic_queue = phrase.duplicate()
	_mimic_debt = 0.0
	_log("голос игрока %d (%.1f с) для %d из %s" % [speaker, phrase.size() * voice_config.frame_ms / 1000.0,
		listener_id, at.snapped(Vector3.ONE * 0.1)])
	return true


## Точка для голоса: нора в mimic_range от слушателя, которую он не видит.
func _pick_mimic_point(listener: Player) -> Vector3:
	var options: Array[Vector3] = []
	# Нор рядом нет — голос звучит из-за спины.
	var fallback := listener.global_position + listener.global_basis.z * 6.0 + Vector3.UP * 1.2
	var nearest := INF
	for node in get_tree().get_nodes_in_group(HorrorHole.GROUP):
		if not (node as HorrorHole).is_open():
			continue
		var point := (node as HorrorHole).exit_position() + Vector3.UP * 1.2
		var distance := point.distance_to(listener.global_position)
		if absf(point.y - listener.global_position.y) > 3.0:
			continue
		if distance < nearest:
			nearest = distance
			fallback = point
		if distance >= data.mimic_range.x and distance <= data.mimic_range.y and not _in_sight(point, [listener]):
			options.append(point)
	return options.pick_random() if not options.is_empty() else fallback


## Кадры фразы уходят всем в темпе речи.
func _pump_mimic(delta: float) -> void:
	if _mimic_queue.is_empty():
		return
	_mimic_debt += delta * 1000.0 / voice_config.frame_ms
	while _mimic_debt >= 1.0 and not _mimic_queue.is_empty():
		_mimic_debt -= 1.0
		_mimic_frame.rpc(_mimic_queue.pop_front())


@rpc("authority", "call_local", "reliable")
func _mimic_begin(at: Vector3) -> void:
	_mimic.begin(at)
	_log("голос из темноты в %s" % at.snapped(Vector3.ONE * 0.1))


## Канал — как у голосового чата (Voice.VOICE_CHANNEL).
@rpc("authority", "call_local", "unreliable_ordered", 2)
func _mimic_frame(packet: PackedByteArray) -> void:
	_mimic.push_packet(packet)


func _log(text: String) -> void:
	if log_enabled:
		print("Horror: %s (тревога %.2f)" % [text, alarm])
