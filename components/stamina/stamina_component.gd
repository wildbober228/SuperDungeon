class_name StaminaComponent
extends Node
## Выносливость. Считает её authority владельца; восстанавливается после паузы,
## пока regen_blocked (блок, клинч) — не восстанавливается.

signal changed(stamina: float, max_stamina: float)

@export var max_stamina: float = 100.0
@export var regen_per_second: float = 20.0
@export var regen_delay: float = 1.0

var stamina: float = 100.0:
	set(value):
		var old := stamina
		stamina = clampf(value, 0.0, max_stamina)
		if not is_equal_approx(old, stamina):
			changed.emit(stamina, max_stamina)
var regen_blocked: bool = false

var _delay_timer: float = 0.0


func setup(new_max: float, regen: float, delay: float) -> void:
	max_stamina = new_max
	regen_per_second = regen
	regen_delay = delay
	stamina = new_max
	changed.emit(stamina, max_stamina)


## Новый запас и восстановление (амулет другого уровня); текущая не больше запаса.
func configure(new_max: float, regen: float) -> void:
	max_stamina = new_max
	regen_per_second = regen
	stamina = minf(stamina, max_stamina)
	changed.emit(stamina, max_stamina)


## Разовая или непрерывная трата: обнуляет паузу восстановления.
func spend(amount: float) -> void:
	stamina -= amount
	_delay_timer = regen_delay


func restore(amount: float) -> void:
	stamina += amount


func reset() -> void:
	stamina = max_stamina
	_delay_timer = 0.0


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	if regen_blocked:
		_delay_timer = regen_delay
		return
	if _delay_timer > 0.0:
		_delay_timer -= delta
	elif stamina < max_stamina:
		stamina += regen_per_second * delta
