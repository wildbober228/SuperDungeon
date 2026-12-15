extends CanvasLayer
## Пауза по Esc: освобождает мышь. Игра не останавливается — она сетевая.

signal disconnect_requested
signal quit_requested

@onready var _address: Label = %Address
@onready var _panel: Control = %Panel
@onready var _settings: Control = %Settings


func _ready() -> void:
	visible = false
	_settings.closed.connect(func() -> void: _panel.visible = true)


func _unhandled_input(event: InputEvent) -> void:
	# Открывается только в игре (мышь захвачена), закрывается всегда.
	if event.is_action_pressed("pause") and (visible or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	visible = not visible
	_settings.visible = false
	_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED
	var ip := Net.get_tailscale_ip()
	_address.text = "Адрес для друга: %s" % ip if multiplayer.is_server() and not ip.is_empty() else ""


func _on_resume_pressed() -> void:
	toggle()


func _on_settings_pressed() -> void:
	_panel.visible = false
	_settings.open()


func _on_disconnect_pressed() -> void:
	visible = false
	Net.leave()
	disconnect_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()
