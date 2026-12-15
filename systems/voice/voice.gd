extends Node
## Голосовой чат. Микрофон → шина Mic (AudioEffectCapture) → моно 16 кГц, PCM 16 бит, кадры
## по 20 мс → RPC всем на своём канале → VoiceSpeaker на голове говорящего.
## Opus в движке нет, поэтому PCM: ~32 КБ/с на говорящего, для Tailscale этого хватает.

## У всех, кто получил кадр, и у самого говорящего. Хук для хоррор-моба («слышит голос»).
signal speaking(peer_id: int, loudness: float)
## Кадр речи (PCM 16 бит) — свой отправленный или чужой принятый. Хоррор-моб запоминает фразы.
signal frame_heard(peer_id: int, packet: PackedByteArray)

const VOICE_CHANNEL: int = 2
const MAX_PACKET_BYTES: int = 4096
const MIC_BUS: StringName = &"Mic"
const TONE_AMPLITUDE: float = 0.3

@export var config: VoiceConfig

## Тестовый тон вместо микрофона, Гц (DevCli --voice-tone). 0 — микрофон.
var test_tone_hz: float = 0.0
## Уровень микрофона (RMS 0…1) по последнему кадру: индикатор в настройках.
var mic_level: float = 0.0

var _capture: AudioEffectCapture
var _speakers: Dictionary[int, VoiceSpeaker] = {}
## peer_id → время последнего кадра, с.
var _last_spoke: Dictionary[int, float] = {}
var _monitors: int = 0
# Пересчёт частоты: сколько входных сэмплов уже легло в текущий выходной и их сумма.
var _resample_sum: float = 0.0
var _resample_filled: float = 0.0
## Речь в 16 кГц, ещё не нарезанная на кадры.
var _pending: PackedFloat32Array = []
var _pre_roll: Array[PackedByteArray] = []
var _gate_timer: float = 0.0
var _tone_phase: float = 0.0
var _tone_debt: float = 0.0

@onready var _mic: AudioStreamPlayer = %Mic


func _ready() -> void:
	var bus := AudioServer.get_bus_index(MIC_BUS)
	if bus >= 0:
		_capture = AudioServer.get_bus_effect(bus, 0) as AudioEffectCapture


## Пока открыты настройки, микрофон слушаем и вне игры: показать уровень.
func set_monitoring(enabled: bool) -> void:
	_monitors = maxi(_monitors + (1 if enabled else -1), 0)


func register_speaker(peer_id: int, speaker: VoiceSpeaker) -> void:
	_speakers[peer_id] = speaker


func unregister_speaker(peer_id: int, speaker: VoiceSpeaker) -> void:
	if _speakers.get(peer_id) == speaker:
		_speakers.erase(peer_id)
	_last_spoke.erase(peer_id)


func is_speaking(peer_id: int) -> bool:
	return _now() - _last_spoke.get(peer_id, -100.0) < config.speaking_timeout


## Кто сейчас говорит (свой id — если идёт передача).
func get_speaking_peers() -> Array[int]:
	var result: Array[int] = []
	for peer_id in _last_spoke:
		if is_speaking(peer_id):
			result.append(peer_id)
	result.sort()
	return result


func _process(delta: float) -> void:
	var wants := _wants_mic()
	if wants != _mic.playing:
		_set_mic(wants)
	if test_tone_hz > 0.0:
		_generate_tone(delta)
	elif _mic.playing:
		_read_mic()
	else:
		mic_level = 0.0
		return
	var frame_size := config.get_frame_size()
	while _pending.size() >= frame_size:
		_handle_frame(_pending.slice(0, frame_size))
		_pending = _pending.slice(frame_size)


func _wants_mic() -> bool:
	if _capture == null or test_tone_hz > 0.0 or GameSettings.mic_mode == GameSettings.MicMode.OFF:
		return false
	# Без звуковой карты (headless) микрофона нет.
	if AudioServer.get_driver_name() == "Dummy":
		return false
	return Net.is_online() or _monitors > 0


func _set_mic(enabled: bool) -> void:
	if enabled:
		_mic.play()
	else:
		_mic.stop()
	_capture.clear_buffer()
	_pending.clear()
	_pre_roll.clear()
	_resample_sum = 0.0
	_resample_filled = 0.0
	_gate_timer = 0.0


func _read_mic() -> void:
	var available := _capture.get_frames_available()
	if available > 0:
		_resample(_capture.get_buffer(available), AudioServer.get_mix_rate())


## Свести стерео с частотой звуковой карты к моно sample_rate: каждый выходной сэмпл —
## среднее входных за свой отрезок времени (края отрезка — долями сэмпла).
func _resample(frames: PackedVector2Array, source_rate: float) -> void:
	var ratio := source_rate / float(config.sample_rate)
	for frame in frames:
		var sample := (frame.x + frame.y) * 0.5
		var room := ratio - _resample_filled
		if room >= 1.0:
			_resample_sum += sample
			_resample_filled += 1.0
		else:
			_pending.append((_resample_sum + sample * room) / ratio)
			_resample_sum = sample * (1.0 - room)
			_resample_filled = 1.0 - room


func _generate_tone(delta: float) -> void:
	_tone_debt += delta * config.sample_rate
	var count := int(_tone_debt)
	_tone_debt -= count
	var step := TAU * test_tone_hz / config.sample_rate
	for i in count:
		_pending.append(sin(_tone_phase) * TONE_AMPLITUDE)
		_tone_phase = fmod(_tone_phase + step, TAU)


## Кадр речи: решить, открыт ли микрофон, и отправить всем.
func _handle_frame(samples: PackedFloat32Array) -> void:
	var sum := 0.0
	var packet := PackedByteArray()
	packet.resize(samples.size() * 2)
	for i in samples.size():
		var sample := clampf(samples[i], -1.0, 1.0)
		sum += sample * sample
		packet.encode_s16(i * 2, int(sample * 32767.0))
	mic_level = sqrt(sum / samples.size())
	if not _is_gate_open():
		# Запас на начало слова нужен только при активации голосом.
		if GameSettings.mic_mode == GameSettings.MicMode.VOICE:
			_pre_roll.append(packet)
			if _pre_roll.size() > config.pre_roll_frames:
				_pre_roll.pop_front()
		else:
			_pre_roll.clear()
		return
	for old in _pre_roll:
		_receive.rpc(old)
	_pre_roll.clear()
	_receive.rpc(packet)
	_mark_speaking(multiplayer.get_unique_id(), mic_level)
	frame_heard.emit(multiplayer.get_unique_id(), packet)


func _is_gate_open() -> bool:
	if not Net.is_online():
		return false
	if test_tone_hz > 0.0:
		return true
	match GameSettings.mic_mode:
		GameSettings.MicMode.PUSH_TO_TALK:
			return Input.is_action_pressed("push_to_talk")
		GameSettings.MicMode.VOICE:
			if mic_level >= GameSettings.mic_threshold:
				_gate_timer = config.hold_time
			else:
				_gate_timer -= config.frame_ms / 1000.0
			return _gate_timer > 0.0
	return false


@rpc("any_peer", "call_remote", "unreliable_ordered", VOICE_CHANNEL)
func _receive(packet: PackedByteArray) -> void:
	var size := packet.size()
	if size < 2 or size > MAX_PACKET_BYTES or size % 2 != 0:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var frames := PackedVector2Array()
	@warning_ignore("integer_division")
	frames.resize(size / 2)
	var sum := 0.0
	for i in frames.size():
		var sample := packet.decode_s16(i * 2) / 32768.0
		sum += sample * sample
		frames[i] = Vector2(sample, sample)
	_mark_speaking(peer_id, sqrt(sum / frames.size()))
	frame_heard.emit(peer_id, packet)
	var speaker: VoiceSpeaker = _speakers.get(peer_id)
	if speaker:
		speaker.push_frames(frames)


func _mark_speaking(peer_id: int, loudness: float) -> void:
	_last_spoke[peer_id] = _now()
	speaking.emit(peer_id, loudness)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0
