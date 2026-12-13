extends CanvasLayer
## HUD: точка прицела, подсказка взаимодействия, отладочная строка (F3).

var _local_player: Player

@onready var _prompt: Label = %Prompt
@onready var _debug: Label = %Debug


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_overlay"):
		_debug.visible = not _debug.visible


func _process(_delta: float) -> void:
	var player := _find_local_player()
	var target := player.get_interact_target() if player else null
	_prompt.text = "[E] %s" % target.prompt if target else ""
	if _debug.visible:
		_debug.text = "FPS %d   пинг %d мс   игроков %d" % [Engine.get_frames_per_second(), Net.get_ping_ms(), Net.players.size()]


func _find_local_player() -> Player:
	if is_instance_valid(_local_player):
		return _local_player
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority():
			_local_player = node as Player
			return _local_player
	return null
