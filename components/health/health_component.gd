class_name HealthComponent
extends Node
## Здоровье. Меняет его только authority владельца: хост — у врагов, сам игрок — у себя.
## Остальные пиры получают hp через синхронизатор владельца, сигналы срабатывают у всех.

signal changed(hp: float, max_hp: float)
## Здоровье уменьшилось (у всех пиров, в том числе по синхронизации).
signal damaged(amount: float)
signal died
signal revived

@export var max_hp: float = 100.0
@export var hp: float = 100.0:
	set(value):
		var old := hp
		hp = clampf(value, 0.0, max_hp)
		if is_equal_approx(old, hp):
			return
		changed.emit(hp, max_hp)
		if hp < old:
			damaged.emit(old - hp)
		if old > 0.0 and hp <= 0.0:
			died.emit()
		elif old <= 0.0 and hp > 0.0:
			revived.emit()


func setup(new_max_hp: float) -> void:
	max_hp = new_max_hp
	hp = new_max_hp
	changed.emit(hp, max_hp)


## Новый запас (броня другого уровня). Владелец сдвигает и текущее здоровье на разницу.
func set_max_hp(value: float) -> void:
	if is_equal_approx(value, max_hp):
		return
	var delta := value - max_hp
	max_hp = value
	if is_multiplayer_authority() and hp > 0.0:
		hp = clampf(hp + delta, 1.0, max_hp)
	else:
		hp = minf(hp, max_hp)
	changed.emit(hp, max_hp)


func is_dead() -> bool:
	return hp <= 0.0


func apply_damage(amount: float) -> void:
	if amount > 0.0 and hp > 0.0:
		hp -= amount


func heal(amount: float) -> void:
	if hp > 0.0:
		hp += amount


func reset() -> void:
	hp = max_hp
