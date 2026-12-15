extends PanelContainer
## Панель настроек: громкость, чувствительность мыши, микрофон, графика. Меняет сразу и сохраняет.

signal closed

const MIC_MODE_NAMES: Dictionary[int, String] = {
	GameSettings.MicMode.OFF: "Выключен",
	GameSettings.MicMode.PUSH_TO_TALK: "По клавише V",
	GameSettings.MicMode.VOICE: "По голосу"}
const AA_NAMES: Dictionary[int, String] = {
	GameSettings.AntiAliasing.MSAA: "MSAA 4×",
	GameSettings.AntiAliasing.SMAA: "SMAA",
	GameSettings.AntiAliasing.OFF: "Выключено"}

var _monitoring: bool = false

@onready var _sliders: Dictionary[String, HSlider] = {
	"master": %MasterSlider, "sfx": %SfxSlider, "voice": %VoiceSlider, "ambient": %AmbientSlider}
@onready var _mouse_slider: HSlider = %MouseSlider
@onready var _mic_mode_button: Button = %MicModeButton
@onready var _mic_threshold_slider: HSlider = %MicThresholdSlider
@onready var _mic_level_bar: ProgressBar = %MicLevelBar
@onready var _aa_button: Button = %AntialiasingButton
@onready var _effect_buttons: Dictionary[String, Button] = {
	"ssao": %SsaoButton, "fog": %FogButton, "glow": %GlowButton}


func _ready() -> void:
	for key in _sliders:
		var slider := _sliders[key]
		slider.value = GameSettings.volumes[key] * 100.0
		slider.value_changed.connect(func(value: float) -> void: GameSettings.set_volume(key, value / 100.0))
	_mouse_slider.value = GameSettings.mouse_sensitivity
	_mouse_slider.value_changed.connect(GameSettings.set_mouse_sensitivity)
	_mic_mode_button.pressed.connect(_on_mic_mode_pressed)
	_mic_threshold_slider.value_changed.connect(GameSettings.set_mic_threshold)
	visibility_changed.connect(_update_monitoring)
	_aa_button.pressed.connect(_on_aa_pressed)
	for key in _effect_buttons:
		_effect_buttons[key].pressed.connect(func() -> void:
			GameSettings.set_effect(key, not GameSettings.effects[key])
			_refresh_graphics())
	_refresh_mic()
	_refresh_graphics()
	(%BackButton as Button).pressed.connect(func() -> void:
		visible = false
		closed.emit())


func open() -> void:
	for key in _sliders:
		_sliders[key].set_value_no_signal(GameSettings.volumes[key] * 100.0)
	_mouse_slider.set_value_no_signal(GameSettings.mouse_sensitivity)
	_refresh_mic()
	_refresh_graphics()
	visible = true


func _process(_delta: float) -> void:
	if _monitoring:
		_mic_level_bar.value = Voice.mic_level


func _exit_tree() -> void:
	if _monitoring:
		Voice.set_monitoring(false)


## Режимы идут по кругу: выключен → по клавише → по голосу.
func _on_mic_mode_pressed() -> void:
	var next := (int(GameSettings.mic_mode) + 1) % GameSettings.MicMode.size()
	GameSettings.set_mic_mode(next as GameSettings.MicMode)
	_refresh_mic()


func _refresh_mic() -> void:
	var mode := GameSettings.mic_mode
	_mic_mode_button.text = MIC_MODE_NAMES[mode]
	_mic_threshold_slider.set_value_no_signal(GameSettings.mic_threshold)
	# Порог нужен только при активации голосом, уровень — пока микрофон включён.
	for node: Control in [%MicThresholdLabel, _mic_threshold_slider]:
		node.visible = mode == GameSettings.MicMode.VOICE
	for node: Control in [%MicLevelLabel, _mic_level_bar]:
		node.visible = mode != GameSettings.MicMode.OFF


## Сглаживание по кругу: MSAA → SMAA → выключено.
func _on_aa_pressed() -> void:
	var next := (int(GameSettings.antialiasing) + 1) % GameSettings.AntiAliasing.size()
	GameSettings.set_antialiasing(next as GameSettings.AntiAliasing)
	_refresh_graphics()


func _refresh_graphics() -> void:
	_aa_button.text = AA_NAMES[GameSettings.antialiasing]
	for key in _effect_buttons:
		_effect_buttons[key].text = "Вкл" if GameSettings.effects[key] else "Выкл"


## Пока панель на экране, Voice слушает микрофон и вне игры: показать уровень.
func _update_monitoring() -> void:
	var shown := is_visible_in_tree()
	if shown != _monitoring:
		_monitoring = shown
		Voice.set_monitoring(shown)
