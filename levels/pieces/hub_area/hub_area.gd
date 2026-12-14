class_name HubArea
extends Area3D
## Опушка (хаб): объём, где игроки в безопасности. Нужен для правила вылазки —
## «все живые на опушке» — и чтобы не убирать лут, вынесенный на опушку.


func _ready() -> void:
	add_to_group("hub_areas")


static func contains(tree: SceneTree, body: Node3D) -> bool:
	for area: HubArea in tree.get_nodes_in_group("hub_areas"):
		if area.overlaps_body(body):
			return true
	return false
