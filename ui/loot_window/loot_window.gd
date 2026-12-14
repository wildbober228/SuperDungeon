class_name LootWindow
extends PanelContainer
## Окно обыска (останки, позже сундуки): что лежит в LootBag источника, «Взять»
## и «Взять всё». Мышь свободна, пока окно открыто; закрывается кнопкой, Esc, E, Tab
## или если игрок отошёл. Источник: get_title(), get_bag(), is_in_reach(),
## request_take(index), request_take_all().

@export var row_scene: PackedScene

var _source: Node3D
var _bag: LootBag

## Кадр, в котором окно открылось. У хоста окно открывается тем же нажатием E,
## и это нажатие может прийти сюда следом (порядок зависит от фокуса поля игры
## после кликов мышью) — его не считаем командой «закрыть».
var _opened_frame: int = -1

@onready var _title: Label = %Title
@onready var _rows: VBoxContainer = %Rows
@onready var _empty: Label = %Empty
@onready var _take_all: Button = %TakeAll
@onready var _sound: AudioStreamPlayer = %TakeSound


func _ready() -> void:
	visible = false
	Events.loot_opened.connect(_on_loot_opened)


func _on_loot_opened(source: Node3D) -> void:
	if _bag and _bag.changed.is_connected(_refresh):
		_bag.changed.disconnect(_refresh)
	_source = source
	_bag = source.call("get_bag")
	_bag.changed.connect(_refresh)
	_title.text = source.call("get_title")
	_refresh()
	visible = true
	_opened_frame = Engine.get_process_frames()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not visible:
		return
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if visible and Engine.get_process_frames() != _opened_frame and (event.is_action_pressed("pause") \
			or event.is_action_pressed("interact") or event.is_action_pressed("inventory")):
		close()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible:
		return
	var player := _local_player()
	if player == null or not player.is_alive() or not is_instance_valid(_source) or not _source.call("is_in_reach", player):
		close()


func _refresh() -> void:
	if not is_instance_valid(_bag):
		return
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for i in _bag.entries.size():
		var entry := _bag.get_entry(i)
		var row := row_scene.instantiate() as EntryRow
		_rows.add_child(row)
		if entry is GearData:
			var data := entry as GearData
			row.setup(i, data.icon, "%s (ур. %d)" % [data.display_name, data.level], data.summary, -1, "Надеть")
		elif entry is ItemData:
			var item := entry as ItemData
			row.setup(i, item.icon, item.display_name, "крупный, в руки" if item.kind == ItemData.Kind.LARGE else "", -1, "Взять")
		row.action_pressed.connect(_on_take_pressed)
	_empty.visible = _bag.is_empty()
	_take_all.disabled = _bag.is_empty()


func _on_take_pressed(index: Variant) -> void:
	_source.call("request_take", index)
	_sound.play()


func _on_take_all_pressed() -> void:
	_source.call("request_take_all")
	_sound.play()


func _on_close_pressed() -> void:
	close()


func _local_player() -> Player:
	for node in get_tree().get_nodes_in_group("players"):
		if node.is_multiplayer_authority():
			return node as Player
	return null
