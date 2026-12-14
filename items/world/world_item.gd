class_name WorldItem
extends RigidBody3D
## Предмет в мире. Физику считает хост, клиенты держат тело замороженным и плавно
## двигают его к синхронизированному положению. Что за предмет — ItemData из данных
## спавна (ItemSpawner): модель и форма берутся из него. E → хост кладёт предмет
## в инвентарь игрока и убирает из мира (спавнер удалит его у всех).

@export var interpolation_speed: float = 18.0
## Ниже этой высоты предмет считается потерянным и удаляется.
@export var kill_height: float = -60.0
## Блеск поверх материалов модели, чтобы лут находился в темноте.
@export var glint_material: Material

var data: ItemData
var sync_position: Vector3
var sync_rotation: Quaternion = Quaternion.IDENTITY

var _taken: bool = false

@onready var _shape: CollisionShape3D = %Shape
@onready var _model_root: Node3D = %Model
@onready var _interactable: Interactable = %Interactable


func _ready() -> void:
	add_to_group("world_items")
	_model_root.add_child(data.model_scene.instantiate())
	for mesh: MeshInstance3D in _model_root.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = glint_material
	_shape.shape = data.shape
	_shape.position.y = data.shape_offset_y
	_interactable.position.y = data.shape_offset_y
	_interactable.prompt = "Взять: %s" % data.display_name
	mass = data.mass
	if multiplayer.is_server():
		_interactable.interacted.connect(_on_interacted)
	else:
		freeze = true
		set_physics_process(false)
		global_position = sync_position
		quaternion = sync_rotation


func _physics_process(_delta: float) -> void:
	if sleeping:
		return
	sync_position = global_position
	sync_rotation = quaternion
	if global_position.y < kill_height:
		queue_free()


func _process(delta: float) -> void:
	if multiplayer.is_server():
		return
	var weight := 1.0 - exp(-interpolation_speed * delta)
	global_position = global_position.lerp(sync_position, weight)
	quaternion = quaternion.slerp(sync_rotation, weight)


func _on_interacted(peer_id: int) -> void:
	if _taken:
		return
	var inventory := InventoryComponent.of_peer(get_tree(), peer_id)
	if inventory and inventory.try_take(data):
		_taken = true
		queue_free()
