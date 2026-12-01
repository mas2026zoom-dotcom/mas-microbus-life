class_name Synth
extends RefCounted
## Procedural sound effects. No audio files are shipped: every effect is
## synthesised here, so the game is fully offline and licence-free.

const RATE := 22050

static func _make(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

static func horn() -> AudioStreamWAV:
	var n: int = int(RATE * 0.5)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t: float = float(i) / RATE
		var a: float = 0.0
		for h in range(1, 6):
			a += sin(TAU * 410.0 * h * t) / h + sin(TAU * 520.0 * h * t) / h
		s[i] = clampf(a * 0.22, -0.9, 0.9)
	return _make(s, true)

static func tick() -> AudioStreamWAV:
	var n: int = int(RATE * 0.03)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var env: float = exp(-float(i) / (n * 0.22))
		s[i] = sin(TAU * 1800.0 * float(i) / RATE) * env * 0.5
	return _make(s, false)

static func door() -> AudioStreamWAV:
	var n: int = int(RATE * 0.35)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lp: float = 0.0
	for i in range(n):
		var env: float = exp(-float(i) / (n * 0.18))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		s[i] = (lp * 1.6 + sin(TAU * 70.0 * float(i) / RATE)) * env * 0.5
	return _make(s, false)

static func crash() -> AudioStreamWAV:
	var n: int = int(RATE * 0.6)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lp: float = 0.0
	for i in range(n):
		var env: float = exp(-float(i) / (n * 0.25))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
		s[i] = lp * env * 0.9
	return _make(s, false)

static func brake_squeal() -> AudioStreamWAV:
	var n: int = RATE
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in range(n):
		var t: float = float(i) / RATE
		s[i] = (sin(TAU * 2300.0 * t) * 0.25 + sin(TAU * 3100.0 * t) * 0.15 + rng.randf_range(-0.12, 0.12)) * 0.6
	return _make(s, true)

static func starter() -> AudioStreamWAV:
	var n: int = int(RATE * 1.1)
	var s := PackedFloat32Array()
	s.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in range(n):
		var t: float = float(i) / RATE
		var pulse: float = 0.5 + 0.5 * sin(TAU * 9.0 * t)
		var f: float = 40.0 + 60.0 * (t / 1.1)
		var env: float = minf(t * 20.0, 1.0) * (1.0 - smoothstep(0.9, 1.1, t))
		s[i] = (sin(TAU * f * t) * 0.6 + rng.randf_range(-0.3, 0.3)) * pulse * env * 0.7
	return _make(s, false)
