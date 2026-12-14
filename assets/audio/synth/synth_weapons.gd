class_name SynthWeapons
extends RefCounted
## Procedural fallback for gunshots, mechanics, impacts, player and HUD sounds (used only when the recorded
## file assets/audio/sfx/<id>.mp3 is missing, see Sfx).


const SHOT_IDS: Array[StringName] = [&"shot_22", &"shot_12", &"shot_308", &"shot_3006", &"shot_338", &"shot_dual"]
## Ids written by build() (the shots are built lazily, see SHOT_IDS).
const IDS: Array[StringName] = [&"dry_fire", &"reload_start", &"reload_end", &"bolt_cycle", &"pump_cycle",
	&"weapon_swap", &"scope_in", &"scope_out", &"impact_dirt", &"impact_wood", &"impact_flesh", &"step_grass",
	&"step_dirt", &"player_hurt", &"player_heal", &"player_death", &"heartbeat", &"binocular_in", &"hit_marker",
	&"kill_confirm", &"crop_alarm", &"drone_buzz"]


## Ids synthesized on first use only, when the recorded file is missing (all of them have an MP3), see build_lazy().
const LAZY_IDS: Array[StringName] = [&"breath_tired", &"energy_drink", &"knife_swing", &"bandage_wrap", &"drink_gulp",
	&"bait_throw", &"reload_round", &"reload_shell"]


static func build_lazy(id: StringName) -> AudioStreamWAV:
	match id:
		&"breath_tired": return _breath_tired()
		&"energy_drink": return _energy_drink()
		&"knife_swing": return _knife_swing()
		&"bandage_wrap": return _bandage_wrap()
		&"drink_gulp": return _drink_gulp()
		&"bait_throw": return _bait_throw()
		&"reload_round": return _click_pair(0.12, 0.0, 0.035, 2400.0, 0.5)
		&"reload_shell": return _click_pair(0.15, 0.0, 0.05, 950.0, 0.7)
	return null


## Gunshots are the most expensive sounds: built on first use, not at startup.
static func build_shot(id: StringName) -> AudioStreamWAV:
	match id:
		&"shot_22": return _shot(0.4, 1.0, 0.95, 0.03, 0.6, 280.0, 120.0, 0.4, 0.07, 0.15)
		&"shot_12": return _shot(0.7, 0.9, 0.7, 0.09, 0.3, 120.0, 38.0, 1.0, 0.16, 0.45)
		&"shot_308": return _shot(0.6, 1.0, 0.9, 0.05, 0.45, 150.0, 48.0, 0.9, 0.12, 0.3)
		&"shot_3006": return _shot(0.65, 1.0, 0.85, 0.06, 0.38, 125.0, 42.0, 1.0, 0.15, 0.35)
		&"shot_338": return _shot(0.9, 1.0, 0.8, 0.08, 0.3, 95.0, 30.0, 1.1, 0.22, 0.5)
		&"shot_dual": return _shot_dual()
	return null


## Short pistol report with a bright mechanical snap and a quickly dying low body.
## Its 0.20 s envelope ends before the next shot at the 0.22 s firing interval.
static func _shot_dual() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.2)
	SynthDsp.noise(b, 0.0, 0.065, 1.0, 0.012, 0.9, 0.2, 0.0005)
	SynthDsp.tone(b, 0.0, 0.11, 240.0, 95.0, 0.65, 0.028, SynthDsp.SHAPE_SINE, 0.0005)
	SynthDsp.tone(b, 0.006, 0.055, 3100.0, 1800.0, 0.22, 0.012, SynthDsp.SHAPE_TRI, 0.0005)
	SynthDsp.noise(b, 0.025, 0.175, 0.18, 0.035, 0.2, 0.0, 0.004)
	return SynthDsp.to_stream(b, 0.7)


static func build(out: Dictionary) -> void:
	out[&"dry_fire"] = _click_pair(0.1, 0.0, 0.0, 3200.0)
	out[&"reload_start"] = _click_pair(0.25, 0.0, 0.09, 1800.0)
	out[&"reload_end"] = _click_pair(0.28, 0.0, 0.12, 1300.0, 1.0)
	out[&"bolt_cycle"] = _bolt()
	out[&"pump_cycle"] = _pump()
	out[&"weapon_swap"] = _swap()
	out[&"scope_in"] = _whoosh(0.22, true)
	out[&"scope_out"] = _whoosh(0.2, false)
	out[&"impact_dirt"] = _impact_dirt()
	out[&"impact_wood"] = _impact_wood()
	out[&"impact_flesh"] = _impact_flesh()
	out[&"step_grass"] = _step(0.16, 0.35, 0.02)
	out[&"step_dirt"] = _step(0.14, 0.18, 0.15)
	out[&"player_hurt"] = _hurt()
	out[&"player_heal"] = _heal()
	out[&"player_death"] = _death()
	out[&"heartbeat"] = _heartbeat()
	out[&"binocular_in"] = _whoosh(0.28, true, 0.6)
	out[&"hit_marker"] = _tick()
	out[&"kill_confirm"] = _kill()
	out[&"crop_alarm"] = _alarm()
	out[&"drone_buzz"] = _drone()


static func _shot(dur: float, crack_amp: float, crack_lp: float, crack_tau: float, body_amp: float, f0: float, f1: float, thump_amp: float, body_tau: float, tail_amp: float) -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(dur)
	SynthDsp.noise(b, 0.0, 0.06, crack_amp, crack_tau, crack_lp, 0.15)
	SynthDsp.noise(b, 0.0, dur, body_amp, body_tau, 0.3, 0.0)
	SynthDsp.tone(b, 0.0, 0.3, f0, f1, thump_amp, body_tau * 0.8, SynthDsp.SHAPE_SINE, 0.001)
	SynthDsp.noise(b, 0.04, dur - 0.04, tail_amp, body_tau * 2.2, 0.07)
	SynthDsp.drive(b, 1.8)
	return SynthDsp.to_stream(b, 0.95)


static func _click_pair(dur: float, t_a: float, t_b: float, freq: float, vol: float = 0.8) -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(dur)
	SynthDsp.noise(b, t_a, 0.03, 0.8, 0.006, 0.9, 0.2, 0.0005)
	SynthDsp.tone(b, t_a, 0.04, freq, freq * 0.6, 0.5, 0.01, SynthDsp.SHAPE_SQUARE, 0.0005)
	if t_b > 0.0:
		SynthDsp.noise(b, t_b, 0.05, vol, 0.012, 0.7, 0.2, 0.0005)
		SynthDsp.tone(b, t_b, 0.06, freq * 0.7, freq * 0.4, 0.5, 0.015, SynthDsp.SHAPE_SQUARE, 0.0005)
	return SynthDsp.to_stream(b, 0.7)


static func _bolt() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.5)
	for t: float in [0.0, 0.09, 0.26, 0.37]:
		SynthDsp.noise(b, t, 0.04, 0.7, 0.01, 0.6, 0.2, 0.0005)
		SynthDsp.tone(b, t, 0.05, 1500.0 if t < 0.2 else 900.0, 600.0, 0.4, 0.012, SynthDsp.SHAPE_SQUARE, 0.0005)
	return SynthDsp.to_stream(b, 0.7)


static func _pump() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.4)
	SynthDsp.noise(b, 0.0, 0.06, 0.9, 0.02, 0.5, 0.1, 0.0005)
	SynthDsp.tone(b, 0.0, 0.08, 500.0, 260.0, 0.6, 0.03, SynthDsp.SHAPE_SQUARE, 0.0005)
	SynthDsp.noise(b, 0.2, 0.08, 1.0, 0.025, 0.5, 0.1, 0.0005)
	SynthDsp.tone(b, 0.2, 0.1, 380.0, 180.0, 0.7, 0.04, SynthDsp.SHAPE_SQUARE, 0.0005)
	return SynthDsp.to_stream(b, 0.75)


static func _swap() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.3)
	SynthDsp.noise(b, 0.0, 0.18, 0.5, 0.07, 0.2, 0.05, 0.03)
	SynthDsp.noise(b, 0.17, 0.05, 0.8, 0.012, 0.6, 0.2, 0.0005)
	SynthDsp.tone(b, 0.17, 0.06, 1100.0, 600.0, 0.4, 0.015, SynthDsp.SHAPE_SQUARE, 0.0005)
	return SynthDsp.to_stream(b, 0.65)


static func _whoosh(dur: float, rising: bool, amp: float = 1.0) -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(dur)
	var steps: int = 4
	for s in steps:
		var k: float = float(s) / float(steps)
		var lp: float = lerpf(0.06, 0.35, k) if rising else lerpf(0.35, 0.06, k)
		SynthDsp.noise(b, k * dur, dur / steps, 0.7 * amp, 1.0, lp, 0.02, 0.01)
	SynthDsp.tone(b, 0.0, dur, 300.0 if rising else 600.0, 700.0 if rising else 250.0, 0.12 * amp, 1.0, SynthDsp.SHAPE_SINE, 0.02)
	return SynthDsp.to_stream(b, 0.45)


static func _impact_dirt() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.25)
	SynthDsp.noise(b, 0.0, 0.2, 1.0, 0.04, 0.22, 0.0, 0.001)
	SynthDsp.tone(b, 0.0, 0.15, 110.0, 55.0, 0.8, 0.04, SynthDsp.SHAPE_SINE, 0.001)
	SynthDsp.noise(b, 0.0, 0.05, 0.4, 0.015, 0.8, 0.2, 0.0005)
	return SynthDsp.to_stream(b, 0.8)


static func _impact_wood() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.25)
	SynthDsp.tone(b, 0.0, 0.2, 420.0, 300.0, 0.8, 0.05, SynthDsp.SHAPE_TRI, 0.0008)
	SynthDsp.tone(b, 0.0, 0.15, 910.0, 700.0, 0.4, 0.03, SynthDsp.SHAPE_SINE, 0.0008)
	SynthDsp.noise(b, 0.0, 0.05, 0.7, 0.012, 0.6, 0.1, 0.0005)
	return SynthDsp.to_stream(b, 0.8)


static func _impact_flesh() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.25)
	SynthDsp.tone(b, 0.0, 0.18, 90.0, 45.0, 1.0, 0.045, SynthDsp.SHAPE_SINE, 0.001)
	SynthDsp.noise(b, 0.0, 0.18, 0.7, 0.035, 0.14, 0.0, 0.001)
	SynthDsp.noise(b, 0.0, 0.03, 0.3, 0.01, 0.5, 0.1, 0.0005)
	return SynthDsp.to_stream(b, 0.85)


static func _step(dur: float, lp: float, hp: float) -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(dur)
	SynthDsp.noise(b, 0.0, dur, 1.0, dur * 0.3, lp, hp, 0.004)
	SynthDsp.tone(b, 0.0, 0.08, 120.0, 70.0, 0.4, 0.03, SynthDsp.SHAPE_SINE, 0.002)
	return SynthDsp.to_stream(b, 0.45)


static func _hurt() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.35)
	SynthDsp.tone(b, 0.0, 0.3, 190.0, 120.0, 0.8, 0.12, SynthDsp.SHAPE_SAW, 0.01, 0.0, 0.0, 14.0, 0.05)
	SynthDsp.noise(b, 0.0, 0.1, 0.5, 0.03, 0.4, 0.0, 0.002)
	SynthDsp.drive(b, 1.5)
	return SynthDsp.to_stream(b, 0.7)


static func _heal() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.5)
	var i: int = 0
	for s: float in [0.0, 4.0, 7.0, 12.0]:
		var f: float = SynthDsp.note(s + 3.0)
		SynthDsp.tone(b, i * 0.07, 0.4 - i * 0.05, f, f, 0.6, 0.12, SynthDsp.SHAPE_SINE, 0.004)
		SynthDsp.tone(b, i * 0.07, 0.3, f * 2.0, f * 2.0, 0.15, 0.08, SynthDsp.SHAPE_SINE, 0.004)
		i += 1
	return SynthDsp.to_stream(b, 0.6)


static func _death() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.9)
	SynthDsp.tone(b, 0.0, 0.8, 160.0, 45.0, 0.9, 0.35, SynthDsp.SHAPE_SAW, 0.01, 0.0, 0.0, 6.0, 0.04)
	SynthDsp.noise(b, 0.0, 0.8, 0.5, 0.3, 0.1, 0.0, 0.01)
	SynthDsp.tone(b, 0.0, 0.3, 70.0, 35.0, 1.0, 0.1, SynthDsp.SHAPE_SINE, 0.002)
	SynthDsp.drive(b, 1.5)
	return SynthDsp.to_stream(b, 0.7)


static func _heartbeat() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.7)
	SynthDsp.tone(b, 0.0, 0.2, 75.0, 45.0, 1.0, 0.06, SynthDsp.SHAPE_SINE, 0.004)
	SynthDsp.tone(b, 0.2, 0.25, 65.0, 40.0, 0.7, 0.07, SynthDsp.SHAPE_SINE, 0.004)
	SynthDsp.noise(b, 0.0, 0.1, 0.15, 0.03, 0.1, 0.0, 0.004)
	return SynthDsp.to_stream(b, 0.85)


## Tired hunter, ~0.9 s: a heavy open-mouth exhale (noise through two vocal-tract resonances plus a faint
## breathy voiced hum) followed by a quieter, shorter inhale. Starts and ends at silence so it loops cleanly.
static func _breath_tired() -> AudioStreamWAV:
	var dur: float = 0.9
	var b: PackedFloat32Array = SynthDsp.buf(dur)
	var n: int = b.size()
	var rate: float = float(SynthDsp.RATE)
	# Two-pole resonators (formants) fed by white noise.
	var forms: Array[Vector2] = [Vector2(650.0, 0.9), Vector2(1250.0, 0.55), Vector2(2300.0, 0.2)]
	var y1: Array[float] = [0.0, 0.0, 0.0]
	var y2: Array[float] = [0.0, 0.0, 0.0]
	var hp_z: float = 0.0
	var ph: float = 0.0
	for i in n:
		var t: float = float(i) / rate
		# Exhale 0.02..0.58 (fast swell, long fade), inhale 0.62..0.88 (soft swell, quick drop).
		var env: float = 0.0
		if t < 0.58:
			var u: float = clampf((t - 0.02) / 0.56, 0.0, 1.0)
			env = pow(sin(minf(u / 0.22, 1.0) * PI * 0.5), 1.5) * exp(-2.4 * maxf(u - 0.22, 0.0))
			env *= 1.0 - smoothstep(0.85, 1.0, u)
		else:
			var v: float = clampf((t - 0.62) / 0.26, 0.0, 1.0)
			env = 0.38 * sin(PI * pow(v, 0.7)) * (1.0 - 0.0 * v)
		# Slight irregular flutter so it is not a clean synthetic swell.
		env *= 0.9 + 0.1 * sin(TAU * 23.0 * t)
		var w: float = SynthDsp.rnd()
		var s: float = 0.0
		for k in 3:
			var f: float = forms[k].x * (1.0 if t < 0.6 else 0.85)
			var r: float = 0.965
			var c1: float = 2.0 * r * cos(TAU * f / rate)
			var yn: float = w * (1.0 - r) + c1 * y1[k] - r * r * y2[k]
			y2[k] = y1[k]
			y1[k] = yn
			s += yn * forms[k].y
		# Remove rumble below ~120 Hz so it never reads as wind.
		hp_z += 0.035 * (s - hp_z)
		s -= hp_z
		# Breathy voiced hum, exhale only.
		var f0: float = 135.0 - 25.0 * clampf(t / 0.6, 0.0, 1.0)
		ph += f0 / rate
		var voice: float = (sin(TAU * ph) + 0.5 * sin(TAU * ph * 2.0)) * 0.05
		if t >= 0.6:
			voice = 0.0
		b[i] = (s * 3.2 + voice) * env
	return SynthDsp.to_stream(b, 0.5)


## Energy drink, ~0.8 s: can tab click, a short carbonation fizz, then two gulps (falling sine thumps with a
## little throat noise) and a soft "ahh" exhale.
static func _energy_drink() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.8)
	# Tab pop: metallic click plus a low body thump.
	SynthDsp.tone(b, 0.0, 0.05, 2600.0, 1500.0, 0.55, 0.012, SynthDsp.SHAPE_SINE, 0.0005)
	SynthDsp.tone(b, 0.012, 0.07, 3900.0, 3100.0, 0.25, 0.02, SynthDsp.SHAPE_SINE, 0.0005)
	SynthDsp.tone(b, 0.0, 0.09, 220.0, 120.0, 0.45, 0.03, SynthDsp.SHAPE_SINE, 0.001)
	SynthDsp.noise(b, 0.0, 0.03, 0.4, 0.008, 0.8, 0.3, 0.0005)
	# Carbonation fizz, bright and decaying.
	SynthDsp.noise(b, 0.04, 0.3, 0.3, 0.1, 1.0, 0.75, 0.01, 38.0, 0.5)
	# Two gulps.
	for g: float in [0.38, 0.56]:
		SynthDsp.tone(b, g, 0.13, 210.0, 95.0, 0.6, 0.05, SynthDsp.SHAPE_SINE, 0.012)
		SynthDsp.noise(b, g, 0.1, 0.12, 0.04, 0.12, 0.0, 0.01)
	# Satisfied exhale.
	SynthDsp.noise(b, 0.7, 0.1, 0.1, 0.04, 0.35, 0.2, 0.02)
	return SynthDsp.to_stream(b, 0.8)


## Knife swing, ~0.25 s: a blade cutting the air. White noise through a narrow two-pole band-pass whose centre
## sweeps up and back down (the Doppler-like "shhhk"), with a bell envelope peaking at 40% and a faint thin ring.
static func _knife_swing() -> AudioStreamWAV:
	var dur: float = 0.25
	var b: PackedFloat32Array = SynthDsp.buf(dur)
	var n: int = b.size()
	var rate: float = float(SynthDsp.RATE)
	var y1: float = 0.0
	var y2: float = 0.0
	var ph: float = 0.0
	for i in n:
		var t: float = float(i) / rate
		var u: float = t / dur
		var env: float = pow(sin(PI * pow(u, 0.75)), 2.0)
		var f: float = 1500.0 + 3300.0 * sin(PI * pow(u, 0.8))
		var r: float = 0.93
		var c1: float = 2.0 * r * cos(TAU * f / rate)
		var yn: float = SynthDsp.rnd() * (1.0 - r) + c1 * y1 - r * r * y2
		y2 = y1
		y1 = yn
		ph += (5200.0 + 1200.0 * u) / rate
		b[i] = (yn * 3.0 + sin(TAU * ph) * 0.03) * env
	return SynthDsp.to_stream(b, 0.55)


static func _tick() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.07)
	SynthDsp.tone(b, 0.0, 0.06, 1800.0, 1400.0, 0.8, 0.02, SynthDsp.SHAPE_SINE, 0.0005)
	SynthDsp.noise(b, 0.0, 0.02, 0.3, 0.006, 0.7, 0.2, 0.0003)
	return SynthDsp.to_stream(b, 0.6)


static func _kill() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.35)
	SynthDsp.tone(b, 0.0, 0.12, SynthDsp.note(3.0), SynthDsp.note(3.0), 0.7, 0.07, SynthDsp.SHAPE_SQUARE, 0.002)
	SynthDsp.tone(b, 0.09, 0.26, SynthDsp.note(10.0), SynthDsp.note(10.0), 0.7, 0.12, SynthDsp.SHAPE_SQUARE, 0.002)
	SynthDsp.tone(b, 0.09, 0.26, SynthDsp.note(22.0), SynthDsp.note(22.0), 0.25, 0.08, SynthDsp.SHAPE_SINE, 0.002)
	return SynthDsp.to_stream(b, 0.55)


static func _alarm() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.7)
	for i in 4:
		var f: float = 880.0 if i % 2 == 0 else 660.0
		SynthDsp.tone(b, i * 0.17, 0.15, f, f, 0.7, 0.5, SynthDsp.SHAPE_SQUARE, 0.003)
	return SynthDsp.to_stream(b, 0.5)


static func _drone() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.5)
	SynthDsp.tone(b, 0.0, 0.5, 150.0, 150.0, 0.6, 5.0, SynthDsp.SHAPE_SAW, 0.02, 90.0, 0.4)
	SynthDsp.noise(b, 0.0, 0.5, 0.15, 5.0, 0.5, 0.2, 0.02)
	return SynthDsp.to_stream(b, 0.4)


## Bandage wrap, ~0.75 s: cloth rasping as the strip is wound twice around the forearm (two rough scrapes with a
## rising band), a short tug, then the final tightening squeak and a soft pat.
static func _bandage_wrap() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.75)
	# two winding passes: cloth friction, amplitude-modulated like fibres catching
	SynthDsp.noise(b, 0.0, 0.26, 0.45, 0.22, 0.35, 0.25, 0.04, 23.0, 0.55)
	SynthDsp.noise(b, 0.27, 0.24, 0.5, 0.2, 0.45, 0.3, 0.03, 29.0, 0.55)
	# tug: the strip goes taut
	SynthDsp.noise(b, 0.54, 0.07, 0.4, 0.03, 0.6, 0.4, 0.004)
	SynthDsp.tone(b, 0.54, 0.08, 520.0, 380.0, 0.12, 0.03, SynthDsp.SHAPE_TRI, 0.004)
	# final tightening pat on the arm
	SynthDsp.tone(b, 0.63, 0.1, 170.0, 90.0, 0.55, 0.04, SynthDsp.SHAPE_SINE, 0.001)
	SynthDsp.noise(b, 0.63, 0.05, 0.25, 0.015, 0.25, 0.0, 0.001)
	return SynthDsp.to_stream(b, 0.7)


## Two gulps, ~0.5 s: each a falling thump with a throat click and a little liquid noise, the second lower and longer.
static func _drink_gulp() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.5)
	var starts: Array[float] = [0.02, 0.27]
	for i: int in starts.size():
		var t: float = starts[i]
		var low: float = 1.0 - 0.15 * float(i)
		SynthDsp.tone(b, t, 0.16, 240.0 * low, 90.0 * low, 0.65, 0.06, SynthDsp.SHAPE_SINE, 0.015)
		SynthDsp.tone(b, t + 0.03, 0.08, 520.0 * low, 280.0 * low, 0.2, 0.03, SynthDsp.SHAPE_SINE, 0.008)
		SynthDsp.noise(b, t, 0.12, 0.2, 0.04, 0.15, 0.0, 0.01, 18.0, 0.4)
		SynthDsp.noise(b, t + 0.1, 0.03, 0.18, 0.01, 0.7, 0.4, 0.001)
	SynthDsp.noise(b, 0.44, 0.06, 0.07, 0.025, 0.3, 0.2, 0.01)
	return SynthDsp.to_stream(b, 0.75)


## Bait throw, ~0.6 s: a short underarm whoosh, then kernels hitting dry ground in a loose scatter.
static func _bait_throw() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.6)
	# whoosh: bell-shaped noise, a little tonal air sweep
	SynthDsp.noise(b, 0.0, 0.2, 0.35, 0.12, 0.3, 0.1, 0.07)
	SynthDsp.tone(b, 0.02, 0.17, 300.0, 520.0, 0.07, 0.1, SynthDsp.SHAPE_SINE, 0.06)
	# kernels landing: tiny dry ticks, uneven spacing, falling pitch
	var times: Array[float] = [0.24, 0.27, 0.3, 0.325, 0.36, 0.38, 0.425, 0.46, 0.51]
	for i: int in times.size():
		var f: float = 1900.0 - float(i) * 110.0 + float(i % 3) * 260.0
		SynthDsp.tone(b, times[i], 0.04, f, f * 0.8, 0.22 - float(i) * 0.012, 0.01, SynthDsp.SHAPE_TRI, 0.0007)
		SynthDsp.noise(b, times[i], 0.02, 0.16, 0.006, 0.8, 0.5, 0.0005)
	# a soft thud of the heap
	SynthDsp.tone(b, 0.24, 0.12, 130.0, 70.0, 0.3, 0.04, SynthDsp.SHAPE_SINE, 0.002)
	return SynthDsp.to_stream(b, 0.7)
