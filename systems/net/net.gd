extends Node
## Сеть через ENet: создать игру, подключиться по IP (Tailscale), список игроков.
## Хост — авторитет. Сигналы player_registered и player_left приходят только на хосте.

signal players_changed
signal hosted
signal joined
signal join_failed(reason: String)
signal session_ended(reason: String)
signal player_registered(peer_id: int)
signal player_left(peer_id: int)

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 4
const CONNECT_TIMEOUT: float = 8.0
const MAX_NAME_LENGTH: int = 24
## Обрыв связи (упал клиент или хост) замечаем за 3–8 с, а не за 30 с ENet по умолчанию.
const PEER_TIMEOUT_MIN_MS: int = 3000
const PEER_TIMEOUT_MAX_MS: int = 8000

## peer_id → имя игрока. Ведёт хост, на клиентов приходит через _sync_players.
var players: Dictionary[int, String] = {}
var local_name: String = ""

# Растёт при каждом подключении и выходе: устаревший таймер таймаута ничего не делает.
var _attempt: int = 0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host(player_name: String, port: int = DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	local_name = _clean_name(player_name, 1)
	players = {1: local_name}
	print("Net: игра создана, порт %d" % port)
	players_changed.emit()
	hosted.emit()
	return OK


func join(player_name: String, address: String, port: int = DEFAULT_PORT) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	local_name = player_name
	_attempt += 1
	var attempt := _attempt
	get_tree().create_timer(CONNECT_TIMEOUT).timeout.connect(_on_connect_timeout.bind(attempt))
	return OK


## Тихий выход без сигнала session_ended: его вызывает сам игрок.
func leave() -> void:
	_attempt += 1
	if is_online():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if not players.is_empty():
		players.clear()
		players_changed.emit()


func is_online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer is not OfflineMultiplayerPeer \
		and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


## Пинг до хоста в мс. У хоста — 0.
func get_ping_ms() -> int:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer == null or multiplayer.is_server():
		return 0
	var host_peer := peer.get_peer(1)
	if host_peer == null:
		return 0
	return int(host_peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))


## Адрес Tailscale (100.64.0.0/10), чтобы хост продиктовал его другу. Пусто, если нет.
func get_tailscale_ip() -> String:
	for address: String in IP.get_local_addresses():
		var parts := address.split(".")
		if parts.size() == 4 and parts[0] == "100":
			var second := parts[1].to_int()
			if second >= 64 and second <= 127:
				return address
	return ""


func _clean_name(player_name: String, peer_id: int) -> String:
	var clean := player_name.strip_edges().left(MAX_NAME_LENGTH)
	if clean.is_empty():
		clean = "Игрок %d" % peer_id
	return clean


func _on_peer_connected(peer_id: int) -> void:
	# Прямая связь ENet есть только хост ↔ клиент; о других клиентах клиент узнаёт через хост.
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer and (multiplayer.is_server() or peer_id == 1):
		peer.get_peer(peer_id).set_timeout(0, PEER_TIMEOUT_MIN_MS, PEER_TIMEOUT_MAX_MS)
	print("Net: пир %d подключился" % peer_id)


func _on_connected_to_server() -> void:
	print("Net: подключились к хосту, мой id %d" % multiplayer.get_unique_id())
	_attempt += 1
	_register.rpc_id(1, local_name)
	joined.emit()


func _on_connection_failed() -> void:
	_fail_join("Не удалось подключиться")


func _on_connect_timeout(attempt: int) -> void:
	if attempt != _attempt:
		return
	_fail_join("Хост не отвечает")


func _fail_join(reason: String) -> void:
	print("Net: подключиться не вышло: ", reason)
	leave()
	join_failed.emit(reason)


func _on_server_disconnected() -> void:
	print("Net: хост отключился")
	leave()
	session_ended.emit("Хост отключился")


func _on_peer_disconnected(peer_id: int) -> void:
	print("Net: пир %d отключился" % peer_id)
	if not multiplayer.is_server() or not players.has(peer_id):
		return
	players.erase(peer_id)
	_sync_players.rpc(players)
	players_changed.emit()
	player_left.emit(peer_id)


@rpc("any_peer", "call_remote", "reliable")
func _register(player_name: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if players.has(peer_id):
		return
	var base := _clean_name(player_name, peer_id) if not player_name.strip_edges().is_empty() else "Гость"
	var unique := base
	var suffix := 2
	while unique in players.values():
		unique = "%s #%d" % [base, suffix]
		suffix += 1
	players[peer_id] = unique
	_sync_players.rpc(players)
	players_changed.emit()
	player_registered.emit(peer_id)


@rpc("authority", "call_remote", "reliable")
func _sync_players(data: Dictionary) -> void:
	players.clear()
	for peer_id: int in data:
		players[peer_id] = str(data[peer_id])
	local_name = players.get(multiplayer.get_unique_id(), local_name)
	players_changed.emit()
