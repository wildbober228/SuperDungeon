class_name OneShotEffect
extends Node3D
## Разовый эффект (вспышка попадания): запускает частицы и звук, гасит свет и удаляет себя.
## Живёт только у своего пира, по сети не ходит.

@export var lifetime: float = 1.0

var _lights: Array[Light3D] = []
var _energy: Array[float] = []
var _age: float = 0.0


func _ready() -> void:
	for child in find_children("*", "", true, false):
		if child is GPUParticles3D:
			(child as GPUParticles3D).restart()
		elif child is AudioStreamPlayer3D:
			(child as AudioStreamPlayer3D).play()
		elif child is Light3D:
			_lights.append(child)
			_energy.append((child as Light3D).light_energy)


func _process(delta: float) -> void:
	_age += delta
	var k := clampf(1.0 - _age / (lifetime * 0.5), 0.0, 1.0)
	for i in _lights.size():
		_lights[i].light_energy = _energy[i] * k
	if _age >= lifetime:
		queue_free()
