class_name SortieGate
extends Area3D
## Триггер сразу за воротами замка. Хост сообщает Events, что игрок вошёл в замок:
## по этому main.gd решает, пора ли перезаселять замок (новая вылазка).


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if multiplayer.is_server() and body is Player:
		Events.sortie_gate_entered.emit(body.name.to_int())
