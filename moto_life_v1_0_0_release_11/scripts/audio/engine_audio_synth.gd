class_name EngineAudioSynth
extends Node
## Lightweight procedural 4-stroke single-cylinder exhaust synthesizer.
## Sound character, bass, harmonic rasp, and volume adapt to the installed
## exhaust system (0=Stock Quiet, 1=Open Pipe, 2=Drag Megaphone, 3=Titanium GP).

@export var player_path: NodePath
@export var exhaust_profile: int = 0

var _player: AudioStreamPlayer3D
var _playback: AudioStreamGeneratorPlayback
var _phase: float = 0.0
var _sub_phase: float = 0.0
var _third_phase: float = 0.0
var _sample_rate: float = 22050.0
var _target_rpm: float = 1650.0
var _throttle_load: float = 0.0
var _smooth_rpm: float = 1650.0


func _ready() -> void:
	if player_path != NodePath():
		_player = get_node_or_null(player_path) as AudioStreamPlayer3D
	if _player == null:
		_player = AudioStreamPlayer3D.new()
		_player.name = "ExhaustAudio3D"
		add_child(_player)

	var stream := AudioStreamGenerator.new()
	stream.mix_rate = _sample_rate
	stream.buffer_length = 0.08
	_player.stream = stream
	_player.unit_size = 6.0
	_player.max_db = 4.0
	_player.volume_db = -8.0
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func set_exhaust_profile(profile: int) -> void:
	exhaust_profile = clampi(profile, 0, 3)


func set_engine_state(rpm: float, throttle: float) -> void:
	_target_rpm = maxf(900.0, rpm)
	_throttle_load = clampf(throttle, 0.0, 1.0)


func _process(delta: float) -> void:
	if _playback == null:
		return

	_smooth_rpm = lerpf(_smooth_rpm, _target_rpm, clampf(18.0 * delta, 0.0, 1.0))
	var frames_available: int = _playback.get_frames_available()
	if frames_available <= 0:
		return

	var firing_hz: float = _smooth_rpm / 120.0
	var phase_inc: float = firing_hz / _sample_rate
	var sub_inc: float = (firing_hz * 2.0) / _sample_rate
	var third_inc: float = (firing_hz * 3.0) / _sample_rate

	# Exhaust tuning profiles
	var base_gain: float = 0.14
	var load_gain: float = 0.36
	var rasp_amt: float = 0.16
	var bass_amt: float = 0.55
	var third_amt: float = 0.08

	match exhaust_profile:
		0: # Stock quiet muffler
			base_gain = 0.12
			load_gain = 0.28
			rasp_amt = 0.10
			bass_amt = 0.62
			third_amt = 0.04
		1: # Street stainless open pipe
			base_gain = 0.20
			load_gain = 0.48
			rasp_amt = 0.28
			bass_amt = 0.66
			third_amt = 0.18
		2: # 201M Drag megaphone (deep punch + crackle)
			base_gain = 0.26
			load_gain = 0.60
			rasp_amt = 0.42
			bass_amt = 0.72
			third_amt = 0.26
		3: # Titanium Shorty GP (crisp high-harmonic scream)
			base_gain = 0.22
			load_gain = 0.54
			rasp_amt = 0.36
			bass_amt = 0.52
			third_amt = 0.38

	var amp: float = lerpf(base_gain, load_gain, _throttle_load)

	for i in range(frames_available):
		_phase = fposmod(_phase + phase_inc, 1.0)
		_sub_phase = fposmod(_sub_phase + sub_inc, 1.0)
		_third_phase = fposmod(_third_phase + third_inc, 1.0)

		var pulse: float = sin(_phase * TAU) * bass_amt
		pulse += sin(_sub_phase * TAU) * (0.26 + 0.24 * _throttle_load)
		pulse += sin(_third_phase * TAU) * (third_amt * (0.4 + 0.6 * _throttle_load))
		var bark: float = (1.0 - _phase * 2.0) * rasp_amt * (0.25 + 0.75 * _throttle_load)
		var sample: float = clampf((pulse + bark) * amp, -0.88, 0.88)
		_playback.push_frame(Vector2(sample, sample))
