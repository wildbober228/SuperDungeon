extends Control
## Пергаментная карта на M: подложка вида сверху (ui/map/map_surface.png), открытые клетки
## из MapState, стрелки игроков (свой — красный) и флаги частей. Только смотреть, ввод не ловит.

@export var own_color := Color(0.65, 0.08, 0.05)
@export var other_color := Color(0.12, 0.16, 0.35)
@export var flag_color := Color(0.7, 0.1, 0.08)
@export var marker_size: float = 11.0

var _mask: ImageTexture
var _dirty: bool = true

@onready var _paper: TextureRect = %Paper
@onready var _markers: Control = %Markers


func _ready() -> void:
	visible = false
	MapState.changed.connect(func() -> void: _dirty = true)
	_markers.draw.connect(_draw_markers)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and _local_player() != null:
		visible = not visible
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible:
		return
	if _local_player() == null:
		visible = false
		return
	if _dirty:
		_dirty = false
		_update_mask()
	_markers.queue_redraw()


func _update_mask() -> void:
	var data := MapState.revealed
	if data.size() != MapState.columns() * MapState.rows():
		return
	var image := Image.create_from_data(MapState.columns(), MapState.rows(), false, Image.FORMAT_L8, data)
	if _mask == null:
		_mask = ImageTexture.create_from_image(image)
		(_paper.material as ShaderMaterial).set_shader_parameter("mask_tex", _mask)
	else:
		_mask.update(image)


func _draw_markers() -> void:
	var area := _markers.size
	for node in get_tree().get_nodes_in_group("flagpoles"):
		var flag := node as Flagpole
		if flag.state == Flagpole.State.RAISED:
			var p := MapState.world_to_uv(flag.global_position) * area
			_markers.draw_line(p, p + Vector2(0, -16), Color.BLACK, 2.0)
			_markers.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -16), p + Vector2(10, -12), p + Vector2(0, -8)]), flag_color)
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as Player
		if not player.is_alive():
			continue
		var p := MapState.world_to_uv(player.global_position) * area
		var forward := -player.global_basis.z
		var dir := Vector2(forward.x, forward.z).normalized()
		var side := Vector2(-dir.y, dir.x)
		var own := player.is_multiplayer_authority()
		var s := marker_size * (1.2 if own else 1.0)
		var tri := PackedVector2Array([p + dir * s, p - dir * s * 0.6 + side * s * 0.6, p - dir * s * 0.6 - side * s * 0.6])
		_markers.draw_colored_polygon(tri, own_color if own else other_color)


func _local_player() -> Player:
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority():
			return node as Player
	return null
