extends Node
## Engine sound: a generated waveform whose pitch follows RPM and whose
## loudness follows throttle. Also owns the one-shot effects.

const MIX_RATE := 22050.0

var rpm: float = 800.0
var throttle: float = 0.0
var running: bool = false

var _engine_player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _phase: float = 0.0
var _lp: float = 0.0
var _rng := RandomNumberGenerator.new()
var _horn: AudioStreamPlayer
var _squeal: AudioStreamPlayer
var _fx := {}     # name -> AudioStreamPlayer

func _ready() -> void:
	_rng.seed = 21
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.15
	_engine_player = AudioStreamPlayer.new()
	_engine_player.stream = gen
	_engine_player.volume_db = -6.0
	add_child(_engine_player)
	_engine_player.play()
	_playback = _engine_player.get_stream_playback() as AudioStreamGeneratorPlayback
	_horn = _player(Synth.horn(), -4.0)
	_squeal = _player(Synth.brake_squeal(), -14.0)
	_fx["tick"] = _player(Synth.tick(), -8.0)
	_fx["door"] = _player(Synth.door(), -4.0)
	_fx["crash"] = _player(Synth.crash(), -2.0)
	_fx["start"] = _player(Synth.starter(), -6.0)

func _player(stream: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p

func set_master_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(v, 0.0001, 1.0)))

func play_fx(name: String) -> void:
	if _fx.has(name):
		(_fx[name] as AudioStreamPlayer).play()

func set_horn(on: bool) -> void:
	if on and not _horn.playing:
		_horn.play()
	elif not on and _horn.playing:
		_horn.stop()

func set_squeal(amount: float) -> void:
	if amount > 0.05:
		_squeal.volume_db = linear_to_db(clampf(amount, 0.02, 1.0)) - 8.0
		if not _squeal.playing:
			_squeal.play()
	elif _squeal.playing:
		_squeal.stop()

func _process(_dt: float) -> void:
	if _playback == null:
		return
	var avail: int = _playback.get_frames_available()
	if avail <= 0:
		return
	var n: int = mini(avail, 1500)
	var level: float = (0.28 + 0.55 * throttle) if running else 0.0
	var f: float = rpm / 60.0 * 2.0       # four-cylinder: two firings per revolution
	var step: float = f / MIX_RATE
	for i in range(n):
		_phase += step
		if _phase >= 1.0:
			_phase -= 1.0
		var p: float = _phase * TAU
		var v: float = sin(p) + 0.55 * sin(2.0 * p) + 0.35 * sin(3.0 * p) + 0.2 * sin(5.0 * p)
		v += _rng.randf_range(-0.25, 0.25)
		_lp = lerpf(_lp, v, 0.35)
		var s: float = _lp * 0.35 * level
		_playback.push_frame(Vector2(s, s))
