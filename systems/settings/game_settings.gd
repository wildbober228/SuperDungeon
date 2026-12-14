class_name GameSettings
extends RefCounted
## Настройки игрока: громкость по шинам, чувствительность мыши, микрофон.
## Хранятся в user://settings.cfg (там же имя и адрес из главного меню).

enum MicMode { OFF, PUSH_TO_TALK, VOICE }

const PATH: String = "user://settings.cfg"
## Ключ настройки → шина звука (default_bus_layout.tres).
const BUSES: Dictionary[String, StringName] = {
	"master": &"Master", "sfx": &"SFX", "voice": &"Voice", "ambient": &"Ambient"}

## Громкость 0…1 по шинам.
static var volumes: Dictionary[String, float] = {"master": 0.8, "sfx": 1.0, "voice": 1.0, "ambient": 0.8}
## Множитель к PlayerStats.mouse_sensitivity.
static var mouse_sensitivity: float = 1.0
## Микрофон: выключен, по клавише V или по голосу.
static var mic_mode: MicMode = MicMode.PUSH_TO_TALK
## Активация голосом: уровень микрофона (RMS 0…1), с которого идёт передача.
static var mic_threshold: float = 0.02


static func load_and_apply() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		for key in volumes:
			volumes[key] = float(config.get_value("audio", key, volumes[key]))
		mouse_sensitivity = float(config.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
		mic_mode = clampi(int(config.get_value("voice", "mic_mode", mic_mode)), 0, MicMode.size() - 1) as MicMode
		mic_threshold = float(config.get_value("voice", "mic_threshold", mic_threshold))
	apply()


static func apply() -> void:
	for key in volumes:
		var index := AudioServer.get_bus_index(BUSES[key])
		if index < 0:
			continue
		var value := volumes[key]
		AudioServer.set_bus_mute(index, value <= 0.001)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))


static func set_volume(key: String, value: float) -> void:
	volumes[key] = clampf(value, 0.0, 1.0)
	apply()
	save()


static func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = value
	save()


static func set_mic_mode(value: MicMode) -> void:
	mic_mode = value
	save()


static func set_mic_threshold(value: float) -> void:
	mic_threshold = value
	save()


static func save() -> void:
	var config := ConfigFile.new()
	config.load(PATH)
	for key in volumes:
		config.set_value("audio", key, volumes[key])
	config.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	config.set_value("voice", "mic_mode", int(mic_mode))
	config.set_value("voice", "mic_threshold", mic_threshold)
	config.save(PATH)
