class_name TrapData
extends Resource
## Числа ловушки. Ловушки считает хост; урон игроку блоком не закрыть (кроме стрел).

@export var damage: float = 25.0
## От срабатывания (щелчок плиты) до удара, с.
@export var warn_time: float = 0.4
## Сработавшая ловушка держится столько (шипы наверху, решётка опущена), с.
@export var active_time: float = 1.2
## Потом не срабатывает столько, с.
@export var cooldown: float = 2.0

@export_group("Стрелы")
@export var projectile_speed: float = 22.0

@export_group("Маятник")
## Полный размах туда и обратно, с.
@export var period: float = 2.6
## Отклонение от вертикали, градусы.
@export var amplitude: float = 38.0
