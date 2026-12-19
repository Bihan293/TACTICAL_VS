class_name ProceduralAudio
extends RefCounted

## Synthesizes lightweight 16-bit PCM WAV streams at startup so all weapon,
## impact, crack, ricochet, footstep and explosion audio works offline with
## zero missing asset dependencies.

const SAMPLE_RATE: int = 22050


static func build_bank() -> Dictionary:
	return {
		&"shot_rifle": _make_gunshot(0.32, 145.0, 0.95, 421),
		&"shot_ak": _make_gunshot(0.36, 118.0, 1.0, 913),
		&"shot_pistol": _make_gunshot(0.22, 210.0, 0.80, 137),
		&"crack": _make_snap(0.11, 2400.0, 0.92, 551),
		&"ricochet": _make_ricochet(0.26, 2900.0, 0.65),
		&"impact_concrete": _make_impact(0.14, 240.0, 0.72, 701),
		&"impact_metal": _make_metal_ping(0.18, 1650.0, 0.75, 811),
		&"impact_wood": _make_impact(0.12, 180.0, 0.62, 619),
		&"impact_flesh": _make_impact(0.09, 130.0, 0.68, 307),
		&"footstep": _make_impact(0.08, 110.0, 0.40, 211),
		&"dry_fire": _make_click(0.035, 1900.0, 0.45),
		&"reload_out": _make_click(0.075, 760.0, 0.55),
		&"reload_in": _make_click(0.085, 980.0, 0.65),
		&"reload_bolt": _make_bolt_rack(0.16),
		&"hitmarker": _make_click(0.04, 3400.0, 0.55),
		&"kill_confirm": _make_kill_thump(0.14),
		&"explosion": _make_explosion(1.15, 71),
		&"artillery_whistle": _make_whistle(1.35),
	}


static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var byte_count: int = samples.size() * 2
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(byte_count)
	for i in range(samples.size()):
		var clamped: float = clampf(samples[i], -1.0, 1.0)
		var value: int = int(clamped * 32767.0)
		pcm.encode_s16(i * 2, value)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	return stream


static func _next_noise(state: int) -> int:
	return (state * 1103515245 + 12345) & 0x7FFFFFFF


static func _noise_float(state: int) -> float:
	return float(state) / 1073741824.0 - 1.0


static func _make_gunshot(
	duration: float, body_hz: float, gain: float, seed_val: int
) -> AudioStreamWAV:
	var total_dur: float = duration + 0.16
	var count: int = int(total_dur * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_noise(rng)
		var white: float = _noise_float(rng)
		lp = lerpf(lp, white, 0.22 + 0.55 * exp(-t * 28.0))
		var crack: float = white * exp(-t * 95.0) * 1.15
		var body_freq: float = body_hz * (0.45 + 0.55 * exp(-t * 18.0))
		var punch: float = sin(TAU * body_freq * t) * exp(-t * 22.0) * 0.88
		var tail: float = lp * exp(-t * 8.5) * 0.65
		var slap: float = 0.0
		if t > 0.11:
			var te: float = t - 0.11
			slap = lp * exp(-te * 11.0) * 0.34
		var sample: float = (crack + punch + tail + slap) * gain
		out[i] = _soft_clip(sample * 1.45)
	return _make_wav(out)


static func _make_snap(duration: float, freq: float, gain: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_noise(rng)
		var whip: float = sin(TAU * (freq * exp(-t * 16.0)) * t) * exp(-t * 65.0)
		var air: float = _noise_float(rng) * exp(-t * 48.0) * 0.75
		out[i] = clampf((whip * 0.7 + air) * gain, -1.0, 1.0)
	return _make_wav(out)


static func _make_ricochet(duration: float, start_hz: float, gain: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var hz: float = lerpf(start_hz, 820.0, clampf(t / duration, 0.0, 1.0))
		phase += TAU * hz / float(SAMPLE_RATE)
		var env: float = exp(-t * 11.5)
		out[i] = (sin(phase) * 0.7 + sin(phase * 1.97) * 0.3) * env * gain
	return _make_wav(out)


static func _make_impact(
	duration: float, base_hz: float, gain: float, seed_val: int
) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_noise(rng)
		lp = lerpf(lp, _noise_float(rng), 0.35)
		var thud: float = sin(TAU * base_hz * exp(-t * 20.0) * t) * exp(-t * 36.0)
		var grit: float = lp * exp(-t * 32.0) * 0.85
		out[i] = _soft_clip((thud * 0.65 + grit) * gain * 1.2)
	return _make_wav(out)


static func _make_metal_ping(
	duration: float, freq: float, gain: float, seed_val: int
) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_noise(rng)
		var ring: float = sin(TAU * freq * t) * 0.5 + sin(TAU * freq * 1.41 * t) * 0.3
		var spark: float = _noise_float(rng) * exp(-t * 75.0) * 0.5
		out[i] = (ring * exp(-t * 16.0) + spark) * gain
	return _make_wav(out)


static func _make_click(duration: float, freq: float, gain: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 110.0)
		out[i] = sin(TAU * freq * t) * env * gain
	return _make_wav(out)


static func _make_bolt_rack(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = 409
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_noise(rng)
		var first: float = exp(-absf(t - 0.025) * 180.0) * 0.65
		var second: float = exp(-absf(t - 0.115) * 140.0) * 0.85
		var scrape: float = _noise_float(rng) * 0.35 * (first + second)
		var clack: float = sin(TAU * 1120.0 * t) * first + sin(TAU * 760.0 * t) * second
		out[i] = clampf(clack * 0.45 + scrape, -1.0, 1.0)
	return _make_wav(out)


static func _make_kill_thump(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var low: float = sin(TAU * 180.0 * exp(-t * 14.0) * t) * exp(-t * 28.0)
		var tick: float = sin(TAU * 2800.0 * t) * exp(-t * 130.0) * 0.4
		out[i] = clampf(low * 0.72 + tick, -1.0, 1.0)
	return _make_wav(out)


static func _make_explosion(duration: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_noise(rng)
		var white: float = _noise_float(rng)
		lp = lerpf(lp, white, 0.08 + 0.35 * exp(-t * 7.0))
		var boom: float = sin(TAU * (52.0 * exp(-t * 3.2) + 26.0) * t) * exp(-t * 3.8)
		var blast: float = lp * exp(-t * 2.7) * 1.25
		var crack: float = white * exp(-t * 35.0) * 0.8
		out[i] = _soft_clip((boom * 0.95 + blast + crack) * 1.45)
	return _make_wav(out)


static func _soft_clip(value: float) -> float:
	return value / (1.0 + absf(value))


static func _make_whistle(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = clampf(t / duration, 0.0, 1.0)
		var hz: float = lerpf(1650.0, 420.0, u * u)
		phase += TAU * hz / float(SAMPLE_RATE)
		var env: float = sin(PI * clampf(u * 1.05, 0.0, 1.0)) * 0.45
		out[i] = sin(phase) * env
	return _make_wav(out)
