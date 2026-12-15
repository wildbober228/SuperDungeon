class_name ObjectivesPanel
extends VBoxContainer
## Панель справа сверху: где ты сейчас, текущая глобальная цель, сколько флагов поднято.
## Цели — ObjectiveList; следующая открывается, когда поднят флаг (GameState.liberated_parts).

@export var objectives: ObjectiveList

@onready var _location: Label = %LocationLine
@onready var _title: Label = %ObjectiveTitle
@onready var _hint: Label = %ObjectiveHint
@onready var _progress: Label = %ObjectiveProgress
@onready var _side: Label = %SideHint


func _ready() -> void:
	GameState.liberated_changed.connect(_refresh)
	_location.text = ""
	_refresh()


func set_location(region: String, place: String) -> void:
	_location.text = region if place.is_empty() else "%s · %s" % [region, place]


func _refresh() -> void:
	var current := objectives.current()
	_title.text = current.title if current else objectives.finished
	_hint.text = current.hint if current else ""
	_hint.visible = not _hint.text.is_empty()
	_progress.text = "%s · флаги %d из %d" % [objectives.goal, objectives.done_count(), objectives.objectives.size()]
	_side.text = objectives.side_hint if current else "Можно вернуться на опушку с добычей."
	_side.visible = not _side.text.is_empty()
