extends Node
## Состояние партии: общий кошелёк, номер вылазки, освобождённые части замка.
## Меняет только хост, клиенты получают через Sync (game_state_sync.tres).
## Всё постоянное для сохранения — здесь (to_dict / from_dict).

signal money_changed(money: int)
signal sortie_changed(sortie: int)

var money: int = 0:
	set(value):
		money = value
		money_changed.emit(money)
var sortie: int = 0:
	set(value):
		sortie = value
		sortie_changed.emit(sortie)
var liberated_parts: PackedStringArray = []


## Хост: новая игра.
func reset() -> void:
	money = 0
	sortie = 0
	liberated_parts = PackedStringArray()


## Хост: часть замка освобождена (флаг поднят). Синхронизатор раздаёт новый список.
func liberate(part_id: StringName) -> void:
	if not multiplayer.is_server() or liberated_parts.has(String(part_id)):
		return
	var parts := liberated_parts.duplicate()
	parts.append(String(part_id))
	liberated_parts = parts


## Хост: деньги в общий кошелёк.
func add_money(amount: int) -> void:
	if multiplayer.is_server():
		money += amount


## Хост: потратить из общего кошелька; false — не хватает.
func spend_money(amount: int) -> bool:
	if not multiplayer.is_server() or money < amount:
		return false
	money -= amount
	return true


func to_dict() -> Dictionary:
	return {"money": money, "sortie": sortie, "liberated_parts": Array(liberated_parts)}


func from_dict(data: Dictionary) -> void:
	money = int(data.get("money", 0))
	sortie = int(data.get("sortie", 0))
	liberated_parts = PackedStringArray(data.get("liberated_parts", []))
