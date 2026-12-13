extends PanelContainer
## Панель настроек: громкость и чувствительность мыши. Меняет сразу и сохраняет.

signal closed

@onready var _sliders: Dictionary[String, HSlider] = {
	"master": %MasterSlider, "sfx": %SfxSlider, "voice": %VoiceSlider, "ambient": %AmbientSlider}
@onready var _mouse_slider: HSlider = %MouseSlider


func _ready() -> void:
	for key in _sliders:
		var slider := _sliders[key]
		slider.value = GameSettings.volumes[key] * 100.0
		slider.value_changed.connect(func(value: float) -> void: GameSettings.set_volume(key, value / 100.0))
	_mouse_slider.value = GameSettings.mouse_sensitivity
	_mouse_slider.value_changed.connect(GameSettings.set_mouse_sensitivity)
	(%BackButton as Button).pressed.connect(func() -> void:
		visible = false
		closed.emit())


func open() -> void:
	for key in _sliders:
		_sliders[key].set_value_no_signal(GameSettings.volumes[key] * 100.0)
	_mouse_slider.set_value_no_signal(GameSettings.mouse_sensitivity)
	visible = true
