class_name VoiceSpeaker
extends AudioStreamPlayer3D
## Голос игрока в 3D из его головы. Кадры приходят из Voice. У каждого игрока своя шина
## с pitch shift: чем меньше HP, тем тоньше голос, речь при этом не ускоряется.

@export var config: VoiceConfig
## Образец эффекта; каждому игроку — своя копия на своей шине.
@export var pitch_effect: AudioEffectPitchShift
## Ниже этой высоты эффект выключен: на 1.0 он только портит звук.
@export var pitch_bypass_below: float = 1.02

var _peer_id: int = 0
var _playback: AudioStreamGeneratorPlayback
var _capacity: int = 0
var _bus_name: StringName
var _pitch: AudioEffectPitchShift
var _target_pitch: float = 1.0


func _ready() -> void:
	set_process(false)


## Включить динамик: свой поток и своя шина. Вызывает Player у чужих игроков.
func start(peer_id: int) -> void:
	_peer_id = peer_id
	_bus_name = StringName("Voice_%d" % peer_id)
	var index := AudioServer.get_bus_index(_bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, _bus_name)
		AudioServer.set_bus_send(index, &"Voice")
		AudioServer.add_bus_effect(index, pitch_effect.duplicate())
		AudioServer.set_bus_effect_enabled(index, 0, false)
	_pitch = AudioServer.get_bus_effect(index, 0) as AudioEffectPitchShift
	bus = _bus_name
	var generator := stream.duplicate() as AudioStreamGenerator
	generator.mix_rate = config.sample_rate
	stream = generator
	play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback
	_capacity = _playback.get_frames_available()
	Voice.register_speaker(peer_id, self)
	set_process(true)


func _exit_tree() -> void:
	if _peer_id == 0:
		return
	Voice.unregister_speaker(_peer_id, self)
	stop()
	_playback = null
	bus = &"Voice"
	var index := AudioServer.get_bus_index(_bus_name)
	if index >= 0:
		AudioServer.remove_bus(index)


func set_hp_fraction(fraction: float) -> void:
	_target_pitch = config.get_pitch(fraction)


func get_pitch() -> float:
	return _pitch.pitch_scale if _pitch else 1.0


func push_frames(frames: PackedVector2Array) -> void:
	if _playback == null:
		return
	var rate := config.sample_rate
	var queued := _capacity - _playback.get_frames_available()
	if queued <= 0:
		var silence := PackedVector2Array()
		@warning_ignore("integer_division")
		silence.resize(rate * config.jitter_ms / 1000)
		_playback.push_buffer(silence)
	else:
		@warning_ignore("integer_division")
		if queued > rate * config.max_queue_ms / 1000:
			return
	_playback.push_buffer(frames)


func _process(delta: float) -> void:
	var pitch := lerpf(_pitch.pitch_scale, _target_pitch, 1.0 - exp(-config.pitch_smoothing * delta))
	_pitch.pitch_scale = pitch
	var index := AudioServer.get_bus_index(_bus_name)
	var enabled := pitch >= pitch_bypass_below
	if index >= 0 and AudioServer.is_bus_effect_enabled(index, 0) != enabled:
		AudioServer.set_bus_effect_enabled(index, 0, enabled)
