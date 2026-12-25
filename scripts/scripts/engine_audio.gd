class_name EngineAudio
extends AudioStreamPlayer

var playback: AudioStreamGeneratorPlayback
var sample_hz: float = 22050.0
var phase: float = 0.0
var sub_phase: float = 0.0

var current_rpm: float = 1600.0
var throttle_load: float = 0.0
var tone_multiplier: float = 1.0
var is_stalled: bool = false

func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = sample_hz
	gen.buffer_length = 0.08
	stream = gen
	volume_db = -8.0
	play()
	playback = get_stream_playback()

func set_engine_state(rpm: float, throttle: float, tone: float, stalled: bool) -> void:
	current_rpm = rpm
	throttle_load = throttle
	tone_multiplier = tone
	is_stalled = stalled

func _process(_delta: float) -> void:
	if playback == null:
		return
	var frames_available := playback.get_frames_available()
	if frames_available <= 0:
		return

	if is_stalled:
		for i in range(frames_available):
			playback.push_frame(Vector2.ZERO)
		return

	# Частота вспышек цилиндра в зависимости от RPM
	var base_freq := clampf((current_rpm / 60.0) * 0.85 * tone_multiplier, 18.0, 260.0)
	var step := base_freq / sample_hz
	var amp := lerpf(0.14, 0.36, clampf(throttle_load, 0.0, 1.0))

	for i in range(frames_available):
		phase = fmod(phase + step, 1.0)
		sub_phase = fmod(sub_phase + step * 0.5, 1.0)

		# Комбинация пилы и низкочастотного импульса выхлопа
		var pulse := sin(phase * TAU) * 0.55 + (1.0 - 2.0 * phase) * 0.30
		var rumble := sin(sub_phase * TAU) * 0.35
		var raw := tanh((pulse + rumble) * (1.8 + throttle_load * 1.4)) * amp
		playback.push_frame(Vector2(raw, raw))
