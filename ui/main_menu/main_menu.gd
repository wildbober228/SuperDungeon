extends CanvasLayer
## Главное меню: имя, IP хоста, порт, «Создать игру» / «Подключиться».
## Имя, IP и порт запоминаются в user://settings.cfg.

const Campaign := preload("res://systems/game_state/campaign.gd")
var pending_campaign := {}
@onready var _continue: Button = %ContinueButton

const SETTINGS_PATH: String = "user://settings.cfg"

@onready var _name_edit: LineEdit = %NameEdit
@onready var _address_edit: LineEdit = %AddressEdit
@onready var _port_edit: LineEdit = %PortEdit
@onready var _host_button: Button = %HostButton
@onready var _join_button: Button = %JoinButton
@onready var _status: Label = %Status
@onready var _margin: Control = %Margin
@onready var _settings: Control = %Settings


func _ready() -> void:
	_continue.pressed.connect(_continue_game)
	$ConfirmNew.confirmed.connect(_host_new)
	_load_settings()
	Net.hosted.connect(_on_session_started)
	Net.joined.connect(_on_session_started)
	Net.join_failed.connect(_on_join_failed)
	Net.session_ended.connect(show_menu)
	show_menu("")


func show_menu(message: String) -> void:
	visible = true
	_continue.visible = Campaign.exists()
	_host_button.text = "Новая игра" if _continue.visible else "Создать игру"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_busy(false)
	if message.is_empty():
		var ip := Net.get_tailscale_ip()
		message = "Твой Tailscale-IP: %s" % ip if not ip.is_empty() else "Tailscale не найден: играть можно только по локальной сети"
	_status.text = message


func _on_host_pressed() -> void:
	if Campaign.exists():
		$ConfirmNew.popup_centered()
	else:
		_host_new()


func _host_new() -> void:
	pending_campaign = {}
	_start_host()


func _continue_game() -> void:
	pending_campaign = Campaign.read_campaign()
	if pending_campaign.is_empty():
		_status.text = "Сохранение не читается. Файлы оставлены без изменений."
		return
	_start_host()


func _start_host() -> void:
	_save_settings()
	if Net.host(_name_edit.text, _port()) != OK:
		_status.text = "Не удалось создать игру: порт %d занят?" % _port()


func _on_join_pressed() -> void:
	_save_settings()
	var address := _address_edit.text.strip_edges()
	if Net.join(_name_edit.text, address, _port()) != OK:
		_status.text = "Неверный адрес: %s" % address
		return
	_set_busy(true)
	_status.text = "Подключаюсь к %s…" % address


func _on_settings_pressed() -> void:
	_margin.visible = false
	_settings.open()
	await _settings.closed
	_margin.visible = true


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_session_started() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_join_failed(reason: String) -> void:
	_set_busy(false)
	_status.text = reason


func _set_busy(busy: bool) -> void:
	_continue.disabled = busy
	_host_button.disabled = busy
	_join_button.disabled = busy


func _port() -> int:
	var port := _port_edit.text.to_int()
	return port if port > 0 and port < 65536 else Net.DEFAULT_PORT


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		_name_edit.text = config.get_value("player", "name", "")
		_address_edit.text = config.get_value("network", "address", "127.0.0.1")
		_port_edit.text = str(config.get_value("network", "port", Net.DEFAULT_PORT))


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)  # там же громкость (GameSettings) — не затираем
	config.set_value("player", "name", _name_edit.text.strip_edges())
	config.set_value("network", "address", _address_edit.text.strip_edges())
	config.set_value("network", "port", _port())
	config.save(SETTINGS_PATH)
