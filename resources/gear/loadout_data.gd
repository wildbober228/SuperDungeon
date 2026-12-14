class_name LoadoutData
extends Resource
## Набор снаряжения по слотам. starter_loadout.tres — с ним игрок начинает и возрождается.

@export var weapon: WeaponData
@export var armor: ArmorData
@export var amulet: AmuletData
@export var lantern: LanternData
@export var backpack: BackpackData


func to_list() -> Array[GearData]:
	return [weapon, armor, amulet, lantern, backpack]
