extends SubViewportContainer
## Вывод 3D-мира. Картинка считается в пикселях экрана, а не канваса:
## pixel_scale — сколько пикселей экрана на один пиксель картинки.
## 1 — чистый рендер в родном разрешении с MSAA (по умолчанию),
## 2 и больше — пиксельный вид с ровными пикселями на любом мониторе.

@export_range(1, 8, 1) var pixel_scale: int = 1:
	set(value):
		pixel_scale = value
		if is_node_ready():
			_update_view()
@export var native_msaa: Viewport.MSAA = Viewport.MSAA_4X

@onready var _viewport: SubViewport = %GameViewport


func _ready() -> void:
	stretch = false
	get_viewport().size_changed.connect(_update_view)
	_update_view()


func _update_view() -> void:
	var screen_size := Vector2(get_window().size)
	# Пикселей экрана на единицу канваса (растяжение canvas_items, база 1920×1080).
	var factor := screen_size.y / get_viewport_rect().size.y
	_viewport.size = Vector2i((screen_size / pixel_scale).ceil())
	scale = Vector2.ONE * (pixel_scale / factor)
	_viewport.msaa_3d = native_msaa if pixel_scale == 1 else Viewport.MSAA_DISABLED
