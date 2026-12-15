class_name Flagpole
extends Node3D
## Флагшток с воротом на башне части замка. Игроки держат E у ворота — флаг ползёт вверх,
## а нежить волнами лезет на башню (точки волн — дочерние Marker3D в уровне).
## Флаг наверху освобождает часть: GameState.liberate, нежить части рассыпается, горит маяк.
## Всё считает хост; progress, state, turning и wave_in раздаёт синхронизатор.

enum State { IDLE, CAPTURING, RAISED }

@export var data: FlagCaptureData
## Высота узла знамени внизу и наверху флагштока, м.
@export var banner_low: float = 0.36
@export var banner_high: float = 4.52
## Скорость вращения барабана ворота, рад/с.
@export var drum_turn_speed: float = 3.0

@export var progress: float = 0.0:
	set(value):
		progress = value
		if is_node_ready():
			_update_banner()
@export var state: int = State.IDLE:
	set(value):
		var was := state
		state = value
		if is_node_ready():
			_update_state(was)
## Кто-то держит ворот (барабан крутится, скрипит цепь).
@export var turning: bool = false
## Секунд до следующей волны (для HUD), −1 — волн нет.
@export var wave_in: int = -1

var _holders: Dictionary[int, bool] = {}
var _prune_timer := 0.0
var _wave_timer: float = 0.0
var _wave_spawned: Array[Node] = []
var _part: CastlePart
var _chain_timer: float = 0.0

@onready var _banner: Node3D = %Banner
@onready var _drum: Node3D = %Drum
@onready var _beacon: Node3D = %Beacon
@onready var _interactable: Interactable = %Interactable
@onready var _chain_sound: AudioStreamPlayer3D = %ChainSound
@onready var _bell_sound: AudioStreamPlayer = %BellSound


func _ready() -> void:
	add_to_group("flagpoles")
	_part = CastlePart.part_of(self)
	_interactable.hold_changed.connect(_on_hold_changed)
	if multiplayer.is_server() and _part and _part.is_liberated():
		progress = 1.0
		state = State.RAISED
	if _part and _part.part_id == &"part_3":
		GameState.liberated_changed.connect(_update_final_prompt)
		_update_final_prompt()
	_update_banner()
	_update_state(state)


func _locked() -> bool:
	return _part != null and _part.part_id == &"part_3" and not (
		"part_1" in GameState.liberated_parts and "part_2" in GameState.liberated_parts)


func _update_final_prompt() -> void:
	_interactable.prompt = "Сначала поднимите оба флага замка" if _locked() else "Держать — поднять последнее знамя"


func get_part_name() -> String:
	return _part.display_name if _part else ""


func _on_hold_changed(peer_id: int, holding: bool) -> void:
	if holding and state != State.RAISED and not _locked():
		_holders[peer_id] = true
	else:
		_holders.erase(peer_id)


func _process(delta: float) -> void:
	if turning:
		_drum.rotate_x(-drum_turn_speed * delta)
		_chain_timer -= delta
		if _chain_timer <= 0.0:
			_chain_timer = 0.9
			_chain_sound.play()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server() or state == State.RAISED:
		return
	for peer_id: int in _holders.keys():
		if not _interactable.is_in_reach(peer_id):
			_holders.erase(peer_id)
	turning = not _holders.is_empty()
	if turning:
		if state == State.IDLE:
			state = State.CAPTURING
			_wave_timer = data.first_wave_delay
		progress = minf(progress + delta / data.raise_time, 1.0)
		if progress >= 1.0:
			_raise()
			return
	if state != State.CAPTURING:
		return
	# Считаем всю группу, даже если напарник ушёл в соседнюю комнату.
	var solo := get_tree().get_node_count_in_group("players") == 1
	var limit := data.wave_limit(solo)
	if _players_near():
		_wave_timer -= delta
	_prune_timer -= delta
	if not _wave_spawned.is_empty() and (_prune_timer <= 0.0 or _wave_timer <= 0.0):
		_prune_timer = 0.25
		_prune_wave()
		if solo and _wave_spawned.is_empty():
			_wave_timer = maxf(_wave_timer, 8.0)
	if _wave_timer <= 0.0:
		_wave_timer = data.wave_interval * (1.3 if solo else 1.0)
		_spawn_wave(data.wave_bounds(solo), limit)
	var full := _wave_spawned.size() >= limit
	wave_in = -1 if full else ceili(maxf(_wave_timer, 0.0))


func _players_near() -> bool:
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as Player
		if player.is_alive() and player.global_position.distance_to(global_position) <= data.wave_radius:
			return true
	return false


## Хост: волна нежити у точек WavePoint*, мобы сразу идут на ближайшего игрока.
func _prune_wave() -> void:
	for i in range(_wave_spawned.size() - 1, -1, -1):
		var enemy := _wave_spawned[i]
		if not is_instance_valid(enemy) or enemy.is_dead():
			_wave_spawned.remove_at(i)


func _spawn_wave(bounds: Vector2i, limit: int) -> void:
	if _wave_spawned.size() >= limit:
		return
	var points: Array[Node3D] = []
	for child in get_children():
		if child is Marker3D:
			points.append(child)
	var container := get_tree().get_first_node_in_group("enemies_root")
	if points.is_empty() or container == null or data.wave_enemies.is_empty():
		return
	var count := mini(randi_range(bounds.x, bounds.y), limit - _wave_spawned.size())
	for i in count:
		var point := points[i % points.size()]
		var enemy := data.wave_enemies.pick_random().instantiate() as Node3D
		var angle := randf() * TAU
		enemy.position = point.global_position + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(0.2, 0.6)
		enemy.rotation.y = randf() * TAU
		enemy.set("hunt_range", data.hunt_range)
		if _part:
			enemy.set_meta("part_id", _part.part_id)
		container.add_child(enemy, true)
		_wave_spawned.append(enemy)
	print("Флаг: волна %d мобов, подъём %d%%" % [count, roundi(progress * 100.0)])


## Хост: флаг наверху — часть освобождена.
func _raise() -> void:
	state = State.RAISED
	progress = 1.0
	turning = false
	wave_in = -1
	_holders.clear()
	if _part == null:
		return
	GameState.liberate(_part.part_id)
	# Нежить части (и волны) рассыпается.
	for node in get_tree().get_nodes_in_group("enemies"):
		if node.get_meta("part_id", &"") == _part.part_id and node.has_method("receive_hit"):
			node.receive_hit(1.0e6, null)
	_announce.rpc(_part.part_id, _part.display_name)


@rpc("authority", "call_local", "reliable")
func _announce(part_id: StringName, part_name: String) -> void:
	Events.part_liberated.emit(part_id, part_name)
	if part_id == &"part_3":
		# Три удара за три знамени. Звучат локально на каждом пире.
		var chime := create_tween()
		for pitch in [0.75, 0.94, 1.12]:
			chime.tween_callback(_ring.bind(pitch))
			chime.tween_interval(0.85)
	else:
		_ring(1.0)


func _ring(pitch: float) -> void:
	_bell_sound.pitch_scale = pitch
	_bell_sound.play()


func _update_banner() -> void:
	_banner.position.y = lerpf(banner_low, banner_high, progress)
	_banner.visible = progress > 0.0


func _update_state(_was: int) -> void:
	_beacon.visible = state == State.RAISED
	# Поднятый флаг больше не трогают: ворот убираем из слоя взаимодействий.
	_interactable.set_deferred("collision_layer", 0 if state == State.RAISED else 32)
