extends Node
## Общая карта: какие клетки открыты на слоях «поверхность» и «подземелья». Открывает хост —
## вокруг каждого живого игрока на его слое (зона — ZoneArea) и целиком области башен
## (MapRevealArea, только поверхность). Клиенты получают слои через Sync.
## Всё постоянное для сохранения — здесь (to_dict / from_dict).

signal changed

enum Layer { SURFACE, UNDERGROUND }

## Мировые x, z левого верхнего (северо-западного) угла карты и её размер, м.
## Должны совпадать с подложками ui/map/map_*.png (tools/map_bake.gd).
@export var origin := Vector2(-45.0, -100.0)
@export var size := Vector2(120.0, 140.0)
## Сторона клетки, м.
@export var cell: float = 2.0
## Игрок открывает карту вокруг себя на столько метров.
@export var reveal_radius: float = 9.0
## Как часто хост открывает клетки вокруг игроков, с.
@export var check_interval: float = 0.5

## Открытые клетки поверхности и подземелий (0 — закрыто, 255 — открыто).
@export var revealed: PackedByteArray = PackedByteArray():
	set(value):
		revealed = value
		changed.emit()
@export var revealed_under: PackedByteArray = PackedByteArray():
	set(value):
		revealed_under = value
		changed.emit()

var _timer: float = 0.0


func _ready() -> void:
	reset()


func columns() -> int:
	return int(size.x / cell)


func rows() -> int:
	return int(size.y / cell)


## Хост: новая игра — карта пустая.
func reset() -> void:
	var blank := PackedByteArray()
	blank.resize(columns() * rows())
	revealed = blank
	revealed_under = blank.duplicate()


func get_revealed(layer: Layer) -> PackedByteArray:
	return revealed_under if layer == Layer.UNDERGROUND else revealed


## Слой, на котором стоит тело: под землёй — подземелья.
static func layer_of(body: Node3D) -> Layer:
	return Layer.UNDERGROUND if ZoneArea.zone_of(body) == ZoneArea.UNDERGROUND else Layer.SURFACE


## Доля карты (0..1) по мировой точке: x — запад→восток, y — север→юг.
func world_to_uv(point: Vector3) -> Vector2:
	return Vector2((point.x - origin.x) / size.x, (point.z - origin.y) / size.y)


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = check_interval
	var surface := revealed.duplicate()
	var under := revealed_under.duplicate()
	var opened_surface := false
	var opened_under := false
	for node in get_tree().get_nodes_in_group("players"):
		var player := node as Player
		if not player.is_alive():
			continue
		var p := player.global_position
		var rect := Rect2(p.x - reveal_radius, p.z - reveal_radius, reveal_radius * 2.0, reveal_radius * 2.0)
		if layer_of(player) == Layer.UNDERGROUND:
			opened_under = _mark(under, rect, true) or opened_under
		else:
			opened_surface = _mark(surface, rect, true) or opened_surface
	if opened_surface:
		revealed = surface
	if opened_under:
		revealed_under = under


## Хост: открыть прямоугольник мира (x, z) на поверхности.
func reveal_rect(rect: Rect2) -> void:
	if not multiplayer.is_server():
		return
	var grid := revealed.duplicate()
	if _mark(grid, rect, false):
		revealed = grid


## Отметить клетки в прямоугольнике (circle — только круг, вписанный в него). true — что-то открылось.
func _mark(grid: PackedByteArray, rect: Rect2, circle: bool) -> bool:
	var cols := columns()
	var from := ((rect.position - origin) / cell).floor()
	var to := ((rect.end - origin) / cell).ceil()
	var center := rect.get_center()
	var radius := rect.size.x * 0.5
	var changed_any := false
	for y in range(maxi(int(from.y), 0), mini(int(to.y), rows())):
		for x in range(maxi(int(from.x), 0), mini(int(to.x), cols)):
			var cell_center := origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * cell
			if circle and cell_center.distance_to(center) > radius:
				continue
			var i := y * cols + x
			if grid[i] == 0:
				grid[i] = 255
				changed_any = true
	return changed_any


func to_dict() -> Dictionary:
	return {"revealed": Marshalls.raw_to_base64(revealed),
		"revealed_under": Marshalls.raw_to_base64(revealed_under)}


func from_dict(data: Dictionary) -> void:
	revealed = Marshalls.base64_to_raw(data.get("revealed", ""))
	revealed_under = Marshalls.base64_to_raw(data.get("revealed_under", ""))
