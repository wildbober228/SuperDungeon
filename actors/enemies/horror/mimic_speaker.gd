class_name MimicSpeaker
extends AudioStreamPlayer3D
## Чужой голос из темноты: режиссёр (HorrorDirector) ставит динамик в точку и шлёт кадры
## запомненной фразы игрока. Формат кадров — как у Voice (PCM 16 бит, моно, VoiceConfig).

@export var config: VoiceConfig

var _playback: AudioStreamGeneratorPlayback
var _capacity: int = 0


func _ready() -> void:
	var generator := stream.duplicate() as AudioStreamGenerator
	generator.mix_rate = config.sample_rate
	stream = generator


## Начать новую фразу в точке мира.
func begin(at: Vector3) -> void:
	global_position = at
	stop()
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback
	_capacity = _playback.get_frames_available() if _playback else 0


func push_packet(packet: PackedByteArray) -> void:
	if _playback == null or packet.size() < 2 or packet.size() % 2 != 0:
		return
	var frames := PackedVector2Array()
	@warning_ignore("integer_division")
	frames.resize(packet.size() / 2)
	for i in frames.size():
		var sample := packet.decode_s16(i * 2) / 32768.0
		frames[i] = Vector2(sample, sample)
	# Запас тишины в начале фразы сглаживает неровный приход кадров.
	if _playback.get_frames_available() >= _capacity:
		var silence := PackedVector2Array()
		@warning_ignore("integer_division")
		silence.resize(config.sample_rate * config.jitter_ms / 1000)
		_playback.push_buffer(silence)
	if _playback.get_frames_available() >= frames.size():
		_playback.push_buffer(frames)
