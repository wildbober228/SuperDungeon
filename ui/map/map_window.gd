extends Control
## Пергаментная карта на M: подложка вида сверху своего слоя (ui/map/map_surface.png или
## map_under.png), открытые клетки слоя из MapState, стрелки игроков на этом слое (свой — красный)
## и флаги частей (только на поверхности). Открывается на слое, где стоишь; колесо мыши листает слои.
## Только смотреть: ловит лишь M и колесо, пока открыта.

@export var own_color := Color(0.65, 0.08, 0.05)
@export var other_color := Color(0.12, 0.16, 0.35)
@export var flag_color := Color(0.7, 0.1, 0.08)
@export var marker_size: float = 11.0
@export var surface_texture: Texture2D
@export var underground_texture: Texture2D
@export var surface_title: String = "Карта замка — поверхность"
@export var underground_title: String = "Карта замка — погреба"

var _layer: MapState.Layer = MapState.Layer.SURFACE
var _masks: Dictionary[int, ImageTexture] = {}
var _dirty: bool = true

@onready var _paper: TextureRect = %Paper
@onready var _markers: Control = %Markers
@onready var _title: Label = %Title


func _ready() -> void:
	visible = false
	MapState.changed.connect(func() -> void: _dirty = true)
	_markers.draw.connect(_draw_markers)


func _unhandled_input(event: InputEvent) -> void:
	var player := _local_player()
	if event.is_action_pressed("map") and player != null:
		visible = not visible
		if visible:
			_set_layer(MapState.layer_of(player))
		get_viewport().set_input_as_handled()
	elif visible and event is InputEventMouseButton and event.pressed \
			and (event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var other := MapState.Layer.SURFACE if _layer == MapState.Layer.UNDERGROUND else MapState.Layer.UNDERGROUND
		_set_layer(other)
		get_viewport().set_input_as_handled()


func _set_layer(layer: MapState.Layer) -> void:
	_layer = layer
	var underground := layer == MapState.Layer.UNDERGROUND
	_paper.texture = underground_texture if underground else surface_texture
	_title.text = underground_title if underground else surface_title
	_dirty = true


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
	var data := MapState.get_revealed(_layer)
	if data.size() != MapState.columns() * MapState.rows():
		return
	var image := Image.create_from_data(MapState.columns(), MapState.rows(), false, Image.FORMAT_L8, data)
	if not _masks.has(_layer):
		_masks[_layer] = ImageTexture.create_from_image(image)
	else:
		_masks[_layer].update(image)
	(_paper.material as ShaderMaterial).set_shader_parameter("mask_tex", _masks[_layer])


func _draw_markers() -> void:
	var area := _markers.size
	for node in get_tree().get_nodes_in_group("flagpoles"):
		var flag := node as Flagpole
		if flag.state == Flagpole.State.RAISED and _layer == MapState.Layer.SURFACE:
			var p := MapState.world_to_uv(flag.global_position) * area
			_markers.draw_line(p, p + Vector2(0, -16), Color.BLACK, 2.0)
			_markers.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -16), p + Vector2(10, -12), p + Vector2(0, -8)]), flag_color)
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as Player
		if not player.is_alive() or MapState.layer_of(player) != _layer:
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
