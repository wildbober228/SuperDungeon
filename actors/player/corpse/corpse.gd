class_name Corpse
extends Node3D
## Останки игрока: всё, что было при нём, в LootBag. E — «Обыскать»: хост открывает
## окно обыска тому, кто подошёл. Создаёт хост (CorpseSpawner) при смерти игрока;
## опустевшие останки исчезают.

@export var general_library: AnimationLibrary
@export var pose: StringName = &"general/Death_A_Pose"
## Дальше этого обыскивать нельзя (окно закрывается), м.
@export var max_distance: float = 4.0

## Из данных спавна.
var player_name: String = ""

@onready var _anim: AnimationPlayer = %AnimationPlayer
@onready var _interactable: Interactable = %Interactable
@onready var _bag: LootBag = %LootBag


func _ready() -> void:
	add_to_group("corpses")
	_anim.add_animation_library("general", general_library)
	_anim.play(pose)
	_interactable.prompt = "Обыскать: %s" % player_name
	_interactable.interacted.connect(_on_interacted)
	if multiplayer.is_server():
		_bag.changed.connect(_on_bag_changed)


func get_title() -> String:
	return "Останки: %s" % player_name


func get_bag() -> LootBag:
	return _bag


func is_in_reach(player: Node3D) -> bool:
	return player.global_position.distance_to(global_position) <= max_distance


func _on_interacted(peer_id: int) -> void:
	_open.rpc_id(peer_id)


@rpc("authority", "call_local", "reliable")
func _open() -> void:
	Events.loot_opened.emit(self)


## Взять одну запись мешка.
func request_take(index: int) -> void:
	if multiplayer.is_server():
		_take(multiplayer.get_unique_id(), index)
	else:
		_server_take.rpc_id(1, index)


## Взять всё, что влезет: снаряжение — только если оно лучше надетого.
func request_take_all() -> void:
	request_take(-1)


@rpc("any_peer", "call_remote", "reliable")
func _server_take(index: int) -> void:
	_take(multiplayer.get_remote_sender_id(), index)


func _take(peer_id: int, index: int) -> void:
	var inventory := InventoryComponent.of_peer(get_tree(), peer_id)
	if inventory == null or not is_in_reach(inventory.owner as Node3D):
		return
	if index >= 0:
		_bag.give(index, peer_id)
		return
	# С конца: взятое убирается из списка, а снятое снаряжение дописывается в хвост.
	for i in range(_bag.entries.size() - 1, -1, -1):
		_bag.give(i, peer_id, true)


func _on_bag_changed() -> void:
	if _bag.is_empty():
		queue_free()
