class_name ProceduralAudio
extends RefCounted

## Synthesizes crisp 44.1 kHz 16-bit PCM WAV combat audio from layered filtered
## noise, ballistic pressure transients, mechanical bolt/latch clacks and
## resonant metallic/wood/earth bodies — zero 8-bit sine-wave beeps or sweeps.

const SAMPLE_RATE: int = 32000


static func build_bank() -> Dictionary:
	return {
		&"shot_rifle": _make_gunshot(0.42, 92.0, 1.0, 421, 0.90),
		&"shot_ak": _make_gunshot(0.48, 74.0, 1.0, 913, 1.15),
		&"shot_pistol": _make_gunshot(0.30, 148.0, 0.88, 137, 0.55),
		&"crack": _make_ballistic_crack(0.14, 551),
		&"ricochet": _make_ricochet_zip(0.24, 677),
		&"impact_concrete": _make_debris_impact(0.22, 0.85, 701, 0.28),
		&"impact_metal": _make_metal_thwack(0.22, 811),
		&"impact_wood": _make_debris_impact(0.16, 0.72, 619, 0.16),
		&"impact_flesh": _make_flesh_thud(0.13, 307),
		&"footstep": _make_footstep_grit(0.12, 211),
		&"dry_fire": _make_mech_latch(0.055, 0.48, 313),
		&"reload_out": _make_mag_scrape(0.16, false, 443),
		&"reload_in": _make_mag_scrape(0.15, true, 521),
		&"reload_bolt": _make_bolt_rack(0.24, 409),
		&"hitmarker": _make_flesh_tick(0.055, 977),
		&"kill_confirm": _make_helmet_thump(0.17, 613),
		&"explosion": _make_explosion(1.65, 71),
		&"artillery_whistle": _make_incoming_rush(1.35, 887),
	}


static func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v: int = int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		pcm.encode_s16(i * 2, v)
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	return stream


static func _next_rng(state: int) -> int:
	return (state * 1103515245 + 12345) & 0x7FFFFFFF


static func _white(state: int) -> float:
	return float(state) / 1073741824.0 - 1.0


static func _soft_clip(x: float) -> float:
	return x / (1.0 + absf(x))


static func _make_gunshot(
	duration: float, body_hz: float, gain: float, seed_val: int, bass_wt: float
) -> AudioStreamWAV:
	var total_dur: float = duration + 0.34
	var count: int = int(total_dur * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp_mid: float = 0.0
	var lp_low: float = 0.0
	var prev_w: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev_w
		prev_w = w
		lp_mid = lerpf(lp_mid, w, 0.14 + 0.50 * exp(-t * 24.0))
		lp_low = lerpf(lp_low, w, 0.035 + 0.12 * exp(-t * 14.0))
		# Supersonic muzzle blast transient + chest sub punch + valley slapback echo
		var blast: float = (w * 0.72 + hp * 0.45) * exp(-t * 115.0) * 1.45
		var body_f: float = body_hz * (0.48 + 0.52 * exp(-t * 22.0))
		var thump: float = sin(TAU * body_f * t) * exp(-t * 26.0) * 0.65 * bass_wt
		var roar: float = lp_low * exp(-t * 10.5) * 1.15
		var crack_tail: float = lp_mid * exp(-t * 14.0) * 0.62
		var echo1: float = 0.0
		var echo2: float = 0.0
		if t > 0.14:
			echo1 = lp_low * exp(-(t - 0.14) * 7.8) * 0.38
		if t > 0.31:
			echo2 = lp_low * exp(-(t - 0.31) * 6.5) * 0.22
		# Subtle mechanical bolt carrier slap immediately after shot
		var bolt: float = hp * exp(-absf(t - 0.042) * 260.0) * 0.22
		var s: float = (blast + thump + roar + crack_tail + echo1 + echo2 + bolt) * gain
		out[i] = _soft_clip(s * 1.65)
	return _make_wav(out)


static func _make_ballistic_crack(duration: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		lp = lerpf(lp, w, 0.22)
		var snap: float = hp * exp(-t * 165.0) * 1.25
		var shock: float = lp * exp(-t * 28.0) * 0.72
		out[i] = _soft_clip((snap + shock) * 1.35)
	return _make_wav(out)


static func _make_ricochet_zip(duration: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var bp1: float = 0.0
	var bp2: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = clampf(t / duration, 0.0, 1.0)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		var coeff: float = lerpf(0.28, 0.07, u)
		bp1 = lerpf(bp1, hp, coeff)
		bp2 = lerpf(bp2, bp1, coeff * 1.4)
		var spark: float = hp * exp(-t * 110.0) * 0.75
		var whiz: float = bp2 * exp(-t * 9.5) * 1.95
		out[i] = _soft_clip((spark + whiz) * 1.2)
	return _make_wav(out)


static func _make_debris_impact(
	duration: float, gain: float, seed_val: int, cutoff: float
) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		lp = lerpf(lp, w, cutoff)
		var thud: float = lp * exp(-t * 42.0) * 1.2
		var crack: float = hp * exp(-t * 95.0) * 0.65
		var grit: float = 0.0
		if t > 0.045:
			grit = lp * exp(-(t - 0.045) * 26.0) * 0.42
		out[i] = _soft_clip((thud + crack + grit) * gain * 1.25)
	return _make_wav(out)


static func _make_metal_thwack(duration: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var bp: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		bp = lerpf(bp, hp, 0.24)
		var clank: float = bp * exp(-t * 28.0) * 1.15
		var strike: float = hp * exp(-t * 140.0) * 0.95
		out[i] = _soft_clip((clank + strike) * 1.2)
	return _make_wav(out)


static func _make_flesh_thud(duration: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		lp = lerpf(lp, _white(rng), 0.10)
		var wet_low: float = lp * exp(-t * 38.0) * 1.45
		out[i] = _soft_clip(wet_low * 1.3)
	return _make_wav(out)


static func _make_flesh_tick(duration: float, seed_val: int) -> AudioStreamWAV:
	# Short crisp dry cloth/plate impact tick — zero high-pitched beep
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		lp = lerpf(lp, w, 0.22)
		var tick: float = (hp * 0.55 + lp * 0.85) * exp(-t * 155.0)
		out[i] = _soft_clip(tick * 0.95)
	return _make_wav(out)


static func _make_helmet_thump(duration: float, seed_val: int) -> AudioStreamWAV:
	# Crisp tactical ballistic kill thump (dry snap + muted low chest drop)
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		lp = lerpf(lp, w, 0.08)
		var crack: float = hp * exp(-t * 170.0) * 0.65
		var drop: float = lp * exp(-t * 22.0) * 1.45
		out[i] = _soft_clip((crack + drop) * 1.15)
	return _make_wav(out)


static func _make_footstep_grit(duration: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		lp = lerpf(lp, _white(rng), 0.16)
		var heel: float = lp * exp(-absf(t - 0.018) * 120.0) * 0.72
		var scrape: float = lp * exp(-absf(t - 0.068) * 65.0) * 0.45
		out[i] = _soft_clip((heel + scrape) * 0.95)
	return _make_wav(out)


static func _make_mech_latch(duration: float, gain: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		lp = lerpf(lp, w, 0.25)
		var clack: float = (hp * 0.75 + lp * 0.65) * exp(-t * 190.0)
		out[i] = _soft_clip(clack * gain * 1.25)
	return _make_wav(out)


static func _make_mag_scrape(duration: float, insert: bool, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		lp = lerpf(lp, w, 0.19)
		var slide: float = lp * exp(-absf(t - 0.055) * 32.0) * 0.55
		var seat_t: float = 0.115 if insert else 0.025
		var click: float = (hp * 0.8 + lp * 0.6) * exp(-absf(t - seat_t) * 210.0) * 0.85
		out[i] = _soft_clip((slide + click) * 1.05)
	return _make_wav(out)


static func _make_bolt_rack(duration: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		lp = lerpf(lp, w, 0.24)
		var pull: float = (hp * 0.65 + lp * 0.70) * exp(-absf(t - 0.045) * 130.0) * 0.78
		var rail: float = hp * exp(-absf(t - 0.105) * 40.0) * 0.28
		var slam: float = (hp * 0.82 + lp * 0.90) * exp(-absf(t - 0.175) * 160.0) * 1.05
		out[i] = _soft_clip((pull + rail + slam) * 1.15)
	return _make_wav(out)


static func _make_explosion(duration: float, seed_val: int) -> AudioStreamWAV:
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	var lp_sub: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		lp = lerpf(lp, w, 0.07 + 0.30 * exp(-t * 6.5))
		lp_sub = lerpf(lp_sub, w, 0.015)
		var crack: float = hp * exp(-t * 42.0) * 0.95
		var punch: float = sin(TAU * (46.0 * exp(-t * 2.8) + 22.0) * t) * exp(-t * 4.2) * 0.85
		var rumble: float = lp_sub * exp(-t * 1.8) * 2.4
		var roar: float = lp * exp(-t * 2.4) * 1.25
		out[i] = _soft_clip((crack + punch + rumble + roar) * 1.55)
	return _make_wav(out)


static func _make_incoming_rush(duration: float, seed_val: int) -> AudioStreamWAV:
	# Realistic rushing air whoosh of falling artillery shell (filtered noise, no sine whistle)
	var count: int = int(duration * float(SAMPLE_RATE))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(count)
	var rng: int = seed_val
	var lp: float = 0.0
	var prev: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(SAMPLE_RATE)
		var u: float = clampf(t / duration, 0.0, 1.0)
		rng = _next_rng(rng)
		var w: float = _white(rng)
		var hp: float = w - prev
		prev = w
		lp = lerpf(lp, w, lerpf(0.06, 0.28, u * u))
		var env: float = u * u * sin(PI * clampf(u * 1.02, 0.0, 1.0))
		out[i] = _soft_clip((lp * 0.85 + hp * 0.25 * u) * env * 1.15)
	return _make_wav(out)
