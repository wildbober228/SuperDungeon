class_name GameSettings
extends RefCounted
## Настройки игрока: громкость по шинам, чувствительность мыши, микрофон, графика.
## Хранятся в user://settings.cfg (там же имя и адрес из главного меню).

enum MicMode { OFF, PUSH_TO_TALK, VOICE }
enum AntiAliasing { MSAA, SMAA, OFF }

const PATH: String = "user://settings.cfg"
## Ключ настройки → шина звука (default_bus_layout.tres).
const BUSES: Dictionary[String, StringName] = {
	"master": &"Master", "sfx": &"SFX", "voice": &"Voice", "ambient": &"Ambient"}
## Ноды с методом apply_graphics(): применяют сглаживание к своему вьюпорту.
const GRAPHICS_GROUP: StringName = &"graphics_listeners"

## Громкость 0…1 по шинам.
static var volumes: Dictionary[String, float] = {"master": 0.8, "sfx": 1.0, "voice": 1.0, "ambient": 0.8}
## Множитель к PlayerStats.mouse_sensitivity.
static var mouse_sensitivity: float = 1.0
## Микрофон: выключен, по клавише V или по голосу.
static var mic_mode: MicMode = MicMode.PUSH_TO_TALK
## Активация голосом: уровень микрофона (RMS 0…1), с которого идёт передача.
static var mic_threshold: float = 0.02
## Сглаживание 3D. Значение по умолчанию зависит от видеокарты (_default_antialiasing).
static var antialiasing: AntiAliasing = AntiAliasing.MSAA
## Эффекты окружения. Выключаются, если видеодрайвер с ними рисует мусор.
static var effects: Dictionary[String, bool] = {"ssao": true, "fog": true, "glow": true}
## Окружение мира: держим ссылку, чтобы уровни грузили этот же экземпляр с нашими флагами.
static var _world_env: Environment = preload("res://resources/env/world_env.tres")


static func load_and_apply() -> void:
	antialiasing = _default_antialiasing()
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		for key in volumes:
			volumes[key] = float(config.get_value("audio", key, volumes[key]))
		mouse_sensitivity = float(config.get_value("controls", "mouse_sensitivity", mouse_sensitivity))
		mic_mode = clampi(int(config.get_value("voice", "mic_mode", mic_mode)), 0, MicMode.size() - 1) as MicMode
		mic_threshold = float(config.get_value("voice", "mic_threshold", mic_threshold))
		antialiasing = clampi(int(config.get_value("graphics", "antialiasing", antialiasing)),
			0, AntiAliasing.size() - 1) as AntiAliasing
		for key in effects:
			effects[key] = bool(config.get_value("graphics", key, effects[key]))
	print("Графика: %s, сглаживание %s, эффекты %s" % [RenderingServer.get_video_adapter_name(),
		AntiAliasing.keys()[antialiasing], effects])
	apply()


static func apply() -> void:
	for key in volumes:
		var index := AudioServer.get_bus_index(BUSES[key])
		if index < 0:
			continue
		var value := volumes[key]
		AudioServer.set_bus_mute(index, value <= 0.001)
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))
	apply_graphics()


static func apply_graphics() -> void:
	_world_env.ssao_enabled = effects["ssao"]
	_world_env.volumetric_fog_enabled = effects["fog"]
	_world_env.glow_enabled = effects["glow"]
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.call_group(GRAPHICS_GROUP, &"apply_graphics")


## На AMD под Windows MSAA вместе с SSAO даёт чёрные квадраты (баг драйвера), там SMAA.
static func _default_antialiasing() -> AntiAliasing:
	var vendor := RenderingServer.get_video_adapter_vendor().to_upper()
	if vendor.contains("AMD") or vendor.contains("ADVANCED MICRO"):
		return AntiAliasing.SMAA
	return AntiAliasing.MSAA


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


static func set_antialiasing(value: AntiAliasing) -> void:
	antialiasing = value
	apply_graphics()
	save()


static func set_effect(key: String, enabled: bool) -> void:
	effects[key] = enabled
	apply_graphics()
	save()


static func save() -> void:
	var config := ConfigFile.new()
	config.load(PATH)
	for key in volumes:
		config.set_value("audio", key, volumes[key])
	config.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	config.set_value("voice", "mic_mode", int(mic_mode))
	config.set_value("voice", "mic_threshold", mic_threshold)
	config.set_value("graphics", "antialiasing", int(antialiasing))
	for key in effects:
		config.set_value("graphics", key, effects[key])
	config.save(PATH)
