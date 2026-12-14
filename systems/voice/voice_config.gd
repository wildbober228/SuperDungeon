class_name VoiceConfig
extends Resource
## Числа голосового чата: кодек, активация голосом, буфер воспроизведения, тембр от HP.

@export_group("Кодек")
## Частота речи в сети, Гц (моно, 16 бит).
@export var sample_rate: int = 16000
## Длина одного сетевого кадра, мс.
@export var frame_ms: int = 20

@export_group("Активация голосом")
## Сколько держим микрофон открытым после последнего громкого кадра, с.
@export var hold_time: float = 0.5
## Сколько кадров до открытия досылаем, чтобы не съедать начало слова.
@export var pre_roll_frames: int = 3

@export_group("Буфер воспроизведения")
## Запас тишины перед речью после паузы, мс: сглаживает неровный приход кадров.
@export var jitter_ms: int = 60
## Если в очереди больше, кадр выбрасываем: отставание не копится.
@export var max_queue_ms: int = 300
## Игрок считается говорящим столько секунд после последнего кадра.
@export var speaking_timeout: float = 0.3

@export_group("Тембр от HP")
@export var pitch_full_hp: float = 1.0
@export var pitch_low_hp: float = 1.6
## Доля HP, на которой тембр достигает pitch_low_hp.
@export_range(0.0, 0.9) var low_hp_fraction: float = 0.1
## Скорость, с которой тембр догоняет HP, 1/с.
@export var pitch_smoothing: float = 6.0


func get_frame_size() -> int:
	return sample_rate * frame_ms / 1000


## Высота голоса по доле HP: 1.0 при полном здоровье, pitch_low_hp при low_hp_fraction и ниже.
func get_pitch(hp_fraction: float) -> float:
	var t := clampf((1.0 - hp_fraction) / (1.0 - low_hp_fraction), 0.0, 1.0)
	return lerpf(pitch_full_hp, pitch_low_hp, t)
