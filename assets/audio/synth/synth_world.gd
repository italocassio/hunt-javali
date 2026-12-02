class_name SynthWorld
extends RefCounted
## Procedural fallback for world ambience, stings and UI sounds (used only when the recorded file is missing,
## see Sfx). Loops are built lazily (LAZY_IDS).

## Synthesized on first use (loops and the horde stings), never at startup. Every id here has a recorded MP3 too.
const LAZY_IDS: Array[StringName] = [&"amb_cerrado_loop", &"amb_pantanal_loop", &"amb_wind_loop", &"horde_wave_start", &"horde_wave_clear",
	&"ammo_pickup", &"revive_done", &"boar_boss_roar",
	# pantanal 1.0 (F2): the hazard sounds have recorded files (like every id); they stay lazy so a missing file never runs the whole startup group
	&"wasp_swarm", &"water_splash", &"mud_step", &"sting_hit",
	# pantanal 1.0 (F3): the caiman, same rule
	&"caiman_hiss", &"caiman_bite", &"caiman_death",
	# pantanal 1.0 (F4): the anaconda, same rule
	&"snake_hiss", &"snake_bite", &"snake_death",
	# pantanal 1.0 (F5): the protected critters, same rule
	&"capybara_call", &"jabiru_call", &"deer_snort"]
## Ids written by build().
const IDS: Array[StringName] = [&"bait_drop", &"victory_sting", &"defeat_sting", &"ui_click", &"ui_buy",
	&"ui_error", &"ui_coin"]


static func build(out: Dictionary) -> void:
	out[&"bait_drop"] = _bait()
	out[&"victory_sting"] = _victory()
	out[&"defeat_sting"] = _defeat()
	out[&"ui_click"] = _click()
	out[&"ui_buy"] = _buy()
	out[&"ui_error"] = _error()
	out[&"ui_coin"] = _coin()


static func build_lazy(id: StringName) -> AudioStreamWAV:
	match id:
		&"amb_cerrado_loop": return _cerrado()
		&"amb_pantanal_loop": return _pantanal()
		&"amb_wind_loop": return _wind()
		&"horde_wave_start": return _horde_wave_start()
		&"horde_wave_clear": return _horde_wave_clear()
		&"ammo_pickup": return _ammo_pickup()
		&"revive_done": return _revive_done()
		&"boar_boss_roar": return _boss_roar()
		&"wasp_swarm": return _wasp_swarm()
		&"water_splash": return _water_splash()
		&"mud_step": return _mud_step()
		&"sting_hit": return _sting_hit()
		&"caiman_hiss": return _caiman_hiss()
		&"caiman_bite": return _caiman_bite()
		&"caiman_death": return _caiman_death()
		&"snake_hiss": return _snake_hiss()
		&"snake_bite": return _snake_bite()
		&"snake_death": return _snake_death()
		&"capybara_call": return _capybara_call()
		&"jabiru_call": return _jabiru_call()
		&"deer_snort": return _deer_snort()
	return null


static func _bait() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.45)
	SynthDsp.noise(b, 0.0, 0.35, 0.8, 0.12, 0.3, 0.05, 0.01)
	SynthDsp.tone(b, 0.0, 0.2, 100.0, 55.0, 0.8, 0.06, SynthDsp.SHAPE_SINE, 0.002)
	for i in 5:
		SynthDsp.noise(b, 0.1 + i * 0.05, 0.03, 0.5, 0.01, 0.7, 0.2, 0.001)
	return SynthDsp.to_stream(b, 0.65)


## Ammo crate pickup, ~0.4 s: wooden lid knock, then a few brass cartridges rattling and settling.
static func _ammo_pickup() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.42)
	SynthDsp.noise(b, 0.0, 0.07, 0.7, 0.02, 0.35, 0.05, 0.001)
	SynthDsp.tone(b, 0.0, 0.1, 180.0, 110.0, 0.6, 0.04, SynthDsp.SHAPE_SINE, 0.002)
	var times: Array[float] = [0.09, 0.14, 0.18, 0.235, 0.27, 0.32]
	for i: int in times.size():
		var f: float = 2600.0 + float(i % 3) * 520.0
		SynthDsp.tone(b, times[i], 0.07, f, f * 0.93, 0.28, 0.02, SynthDsp.SHAPE_TRI, 0.001)
		SynthDsp.noise(b, times[i], 0.02, 0.3, 0.008, 0.9, 0.6, 0.001)
	return SynthDsp.to_stream(b, 0.65)


## Revive finished, ~0.8 s: a short relieved breath and two soft rising notes.
static func _revive_done() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.85)
	SynthDsp.noise(b, 0.0, 0.3, 0.18, 0.12, 0.3, 0.0, 0.08)
	var notes: Array[float] = [-5.0, 0.0, 4.0]
	for i: int in notes.size():
		var f: float = SynthDsp.note(notes[i])
		SynthDsp.tone(b, 0.12 + float(i) * 0.15, 0.5, f, f, 0.38, 0.22, SynthDsp.SHAPE_TRI, 0.01)
		SynthDsp.tone(b, 0.12 + float(i) * 0.15, 0.4, f * 2.0, f * 2.0, 0.1, 0.15, SynthDsp.SHAPE_SINE, 0.01)
	return SynthDsp.to_stream(b, 0.6)


static func _chord(b: PackedFloat32Array, t: float, notes: Array, dur: float, amp: float, shape: int) -> void:
	for s: float in notes:
		var f: float = SynthDsp.note(s)
		SynthDsp.tone(b, t, dur, f, f, amp, dur * 0.5, shape, 0.01)


static func _victory() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(1.3)
	var seq: Array = [-9.0, -5.0, -2.0, 3.0]
	for i in 4:
		var f: float = SynthDsp.note(seq[i])
		SynthDsp.tone(b, i * 0.14, 0.5, f, f, 0.5, 0.2, SynthDsp.SHAPE_TRI, 0.006)
	_chord(b, 0.6, [3.0, 7.0, 10.0, 15.0], 0.7, 0.28, SynthDsp.SHAPE_TRI)
	return SynthDsp.to_stream(b, 0.6)


static func _defeat() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(1.3)
	var seq: Array = [0.0, -2.0, -5.0, -9.0]
	for i in 4:
		var f: float = SynthDsp.note(seq[i] - 12.0)
		SynthDsp.tone(b, i * 0.25, 0.7, f, f * 0.97, 0.5, 0.35, SynthDsp.SHAPE_SAW, 0.01)
	SynthDsp.drive(b, 1.3)
	return SynthDsp.to_stream(b, 0.55)


## Low horn (berrante), ~1.5 s: a short pickup note, then a long one that bends up a little.
static func _horde_wave_start() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(1.6)
	var low: float = SynthDsp.note(-26.0)   # ~98 Hz
	var high: float = SynthDsp.note(-21.0)
	SynthDsp.tone(b, 0.0, 0.32, low, low * 1.02, 0.6, 0.6, SynthDsp.SHAPE_SAW, 0.05, 0.0, 0.0, 5.5, 0.006)
	SynthDsp.tone(b, 0.0, 0.32, low * 2.0, low * 2.04, 0.25, 0.4, SynthDsp.SHAPE_TRI, 0.05)
	SynthDsp.tone(b, 0.38, 1.2, high * 0.96, high, 0.6, 0.9, SynthDsp.SHAPE_SAW, 0.07, 0.0, 0.0, 5.5, 0.008)
	SynthDsp.tone(b, 0.38, 1.2, high * 1.92, high * 2.0, 0.25, 0.7, SynthDsp.SHAPE_TRI, 0.07)
	SynthDsp.noise(b, 0.38, 1.0, 0.05, 0.6, 0.15, 0.0, 0.1)
	SynthDsp.drive(b, 1.4)
	return SynthDsp.to_stream(b, 0.65)


## Relief vinette, ~1 s: soft rising three-note arpeggio, lighter than the victory sting.
## Boss entrance roar, ~2.4 s: sub-bass growl with a ragged amplitude, a gravelly saw layer sliding down and a
## breathy noise tail. Low and long on purpose, it should be felt before it is heard.
static func _boss_roar() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(2.4)
	SynthDsp.tone(b, 0.0, 2.3, 62.0, 38.0, 0.7, 1.4, SynthDsp.SHAPE_SAW, 0.12, 23.0, 0.7, 6.0, 0.03)
	SynthDsp.tone(b, 0.05, 2.1, 95.0, 55.0, 0.5, 1.1, SynthDsp.SHAPE_SAW, 0.1, 31.0, 0.8, 9.0, 0.05)
	SynthDsp.tone(b, 0.1, 1.6, 190.0, 110.0, 0.22, 0.8, SynthDsp.SHAPE_SAW, 0.08, 47.0, 0.9, 11.0, 0.06)
	SynthDsp.tone(b, 0.0, 2.3, 31.0, 24.0, 0.55, 1.6, SynthDsp.SHAPE_SINE, 0.2)
	SynthDsp.noise(b, 0.0, 2.0, 0.28, 0.7, 0.25, 0.0, 0.1, 26.0, 0.8)
	SynthDsp.drive(b, 2.2)
	return SynthDsp.to_stream(b, 0.85)


static func _horde_wave_clear() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(1.1)
	var seq: Array = [-5.0, -1.0, 2.0]
	for i in 3:
		var f: float = SynthDsp.note(seq[i])
		SynthDsp.tone(b, i * 0.16, 0.5, f, f, 0.45, 0.18, SynthDsp.SHAPE_SINE, 0.008)
	_chord(b, 0.5, [2.0, 7.0, 11.0], 0.55, 0.25, SynthDsp.SHAPE_SINE)
	return SynthDsp.to_stream(b, 0.5)


static func _click() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.07)
	SynthDsp.tone(b, 0.0, 0.06, 900.0, 600.0, 0.8, 0.02, SynthDsp.SHAPE_SINE, 0.0005)
	SynthDsp.noise(b, 0.0, 0.015, 0.25, 0.005, 0.6, 0.2, 0.0003)
	return SynthDsp.to_stream(b, 0.5)


static func _coin() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.35)
	SynthDsp.tone(b, 0.0, 0.08, 1568.0, 1568.0, 0.7, 0.05, SynthDsp.SHAPE_SQUARE, 0.001)
	SynthDsp.tone(b, 0.07, 0.28, 2093.0, 2093.0, 0.7, 0.1, SynthDsp.SHAPE_SQUARE, 0.001)
	return SynthDsp.to_stream(b, 0.45)


static func _buy() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.3)
	SynthDsp.tone(b, 0.0, 0.1, SynthDsp.note(0.0), SynthDsp.note(0.0), 0.6, 0.06, SynthDsp.SHAPE_TRI, 0.002)
	SynthDsp.tone(b, 0.08, 0.1, SynthDsp.note(4.0), SynthDsp.note(4.0), 0.6, 0.06, SynthDsp.SHAPE_TRI, 0.002)
	SynthDsp.tone(b, 0.16, 0.14, SynthDsp.note(7.0), SynthDsp.note(7.0), 0.7, 0.08, SynthDsp.SHAPE_TRI, 0.002)
	return SynthDsp.to_stream(b, 0.5)


static func _error() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.25)
	SynthDsp.tone(b, 0.0, 0.1, 220.0, 220.0, 0.7, 0.2, SynthDsp.SHAPE_SQUARE, 0.002)
	SynthDsp.tone(b, 0.11, 0.13, 165.0, 165.0, 0.7, 0.2, SynthDsp.SHAPE_SQUARE, 0.002)
	return SynthDsp.to_stream(b, 0.45)


## 3 s of wind, cicadas and a few bird calls. Seamless loop.
static func _cerrado() -> AudioStreamWAV:
	var total: float = 3.3
	var b: PackedFloat32Array = SynthDsp.buf(total)
	SynthDsp.noise(b, 0.0, total, 0.22, 100.0, 0.05, 0.0, 0.05, 0.4, 0.5)
	# cicadas: high noise gated at ~38 Hz in slow swells
	SynthDsp.noise(b, 0.0, total, 0.09, 100.0, 0.9, 0.55, 0.05, 38.0, 0.9)
	SynthDsp.tone(b, 0.0, total, 4300.0, 4300.0, 0.03, 100.0, SynthDsp.SHAPE_SINE, 0.05, 45.0, 0.9)
	# birds
	for t: float in [0.6, 0.72, 0.84, 2.1, 2.25]:
		SynthDsp.tone(b, t, 0.09, 2400.0, 3300.0, 0.18, 0.05, SynthDsp.SHAPE_SINE, 0.005)
	SynthDsp.tone(b, 1.5, 0.35, 1400.0, 900.0, 0.12, 0.2, SynthDsp.SHAPE_SINE, 0.02, 0.0, 0.0, 9.0, 0.06)
	return SynthDsp.to_stream(SynthDsp.make_loop(b, 0.3), 0.6, true)


## Pantanal wetland ambience, 4.4 s loop: slow water lapping on the margin, a dense bed of insects (cicadas and
## crickets gated at different rates), frogs croaking in short pulses and a few wading birds calling.
static func _pantanal() -> AudioStreamWAV:
	var total: float = 4.4
	var b: PackedFloat32Array = SynthDsp.buf(total)
	# water: low rumble and a softer hiss, both swelling like small waves
	SynthDsp.noise(b, 0.0, total, 0.2, 100.0, 0.06, 0.0, 0.05, 0.45, 0.7)
	SynthDsp.noise(b, 0.0, total, 0.1, 100.0, 0.35, 0.12, 0.05, 0.9, 0.8)
	# insects: cicada bed (fast gating) plus crickets (a pure tone chirping in bursts)
	SynthDsp.noise(b, 0.0, total, 0.07, 100.0, 0.9, 0.6, 0.05, 41.0, 0.9)
	SynthDsp.tone(b, 0.0, total, 4800.0, 4800.0, 0.035, 100.0, SynthDsp.SHAPE_SINE, 0.05, 28.0, 0.95)
	SynthDsp.tone(b, 0.0, total, 3600.0, 3600.0, 0.025, 100.0, SynthDsp.SHAPE_SINE, 0.05, 7.0, 0.95)
	# frogs: low croaks in pairs and triplets
	for t: float in [0.5, 0.68, 1.9, 2.07, 2.24, 3.4, 3.55]:
		SynthDsp.tone(b, t, 0.1, 220.0, 150.0, 0.2, 0.06, SynthDsp.SHAPE_SQUARE, 0.004, 55.0, 0.6)
	# birds: a rising whistle pair and a falling call
	SynthDsp.tone(b, 1.1, 0.16, 1900.0, 2700.0, 0.16, 0.08, SynthDsp.SHAPE_SINE, 0.008)
	SynthDsp.tone(b, 1.3, 0.16, 2100.0, 2900.0, 0.16, 0.08, SynthDsp.SHAPE_SINE, 0.008)
	SynthDsp.tone(b, 3.0, 0.4, 1500.0, 800.0, 0.12, 0.25, SynthDsp.SHAPE_SINE, 0.02, 0.0, 0.0, 8.0, 0.06)
	return SynthDsp.to_stream(SynthDsp.make_loop(b, 0.3), 0.6, true)


static func _wind() -> AudioStreamWAV:
	var total: float = 3.4
	var b: PackedFloat32Array = SynthDsp.buf(total)
	SynthDsp.noise(b, 0.0, total, 0.7, 100.0, 0.07, 0.0, 0.05, 0.5, 0.6)
	SynthDsp.noise(b, 0.0, total, 0.25, 100.0, 0.2, 0.05, 0.05, 0.9, 0.7)
	return SynthDsp.to_stream(SynthDsp.make_loop(b, 0.4), 0.6, true)


## Wading step, ~0.4 s: a low plop, a dull body of water and a few late drops.
static func _water_splash() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.4)
	SynthDsp.tone(b, 0.0, 0.14, 210.0, 90.0, 0.7, 0.05, SynthDsp.SHAPE_SINE, 0.002)
	SynthDsp.noise(b, 0.0, 0.3, 0.6, 0.09, 0.25, 0.04, 0.004)
	SynthDsp.noise(b, 0.02, 0.12, 0.25, 0.04, 0.8, 0.5, 0.003)
	for t: float in [0.17, 0.23, 0.31]:
		SynthDsp.tone(b, t, 0.05, 700.0 + t * 900.0, 380.0, 0.16, 0.02, SynthDsp.SHAPE_SINE, 0.001)
	return SynthDsp.to_stream(b, 0.7)


## Mud suction step, ~0.5 s: a dull thud, a slow wet squelch that slides down and a late sucking pop.
static func _mud_step() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.5)
	SynthDsp.tone(b, 0.0, 0.16, 90.0, 55.0, 0.8, 0.07, SynthDsp.SHAPE_SINE, 0.004)
	SynthDsp.noise(b, 0.0, 0.25, 0.5, 0.1, 0.12, 0.0, 0.01)
	SynthDsp.tone(b, 0.12, 0.28, 240.0, 120.0, 0.25, 0.12, SynthDsp.SHAPE_TRI, 0.03, 0.0, 0.0, 17.0, 0.12)
	SynthDsp.noise(b, 0.12, 0.25, 0.2, 0.1, 0.3, 0.0, 0.04, 22.0, 0.7)
	SynthDsp.tone(b, 0.36, 0.07, 160.0, 420.0, 0.35, 0.03, SynthDsp.SHAPE_SINE, 0.003)
	return SynthDsp.to_stream(b, 0.7)


## Sting, ~0.2 s: a dry sharp prick, a bright falling chirp over a tiny click.
static func _sting_hit() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.22)
	SynthDsp.noise(b, 0.0, 0.03, 0.7, 0.008, 0.9, 0.7, 0.0005)
	SynthDsp.tone(b, 0.0, 0.16, 3400.0, 1500.0, 0.55, 0.05, SynthDsp.SHAPE_TRI, 0.001)
	SynthDsp.tone(b, 0.0, 0.1, 5200.0, 2600.0, 0.2, 0.03, SynthDsp.SHAPE_SINE, 0.001)
	return SynthDsp.to_stream(b, 0.7)


## Wasp swarm, 1.4 s loop: several detuned saws near 220 Hz with fast wobble and ragged amplitude,
## over a thin high noise band. Nervous and edgy, it should sit in the upper mids.
static func _wasp_swarm() -> AudioStreamWAV:
	var total: float = 1.7
	var b: PackedFloat32Array = SynthDsp.buf(total)
	var freqs: Array[float] = [196.0, 213.0, 231.0, 254.0, 277.0]
	for i: int in freqs.size():
		var f: float = freqs[i]
		SynthDsp.tone(b, 0.0, total, f, f * 1.03, 0.2, 100.0, SynthDsp.SHAPE_SAW, 0.02, 11.0 + float(i) * 4.3, 0.55, 13.0 + float(i) * 2.1, 0.05)
	SynthDsp.tone(b, 0.0, total, 880.0, 920.0, 0.05, 100.0, SynthDsp.SHAPE_TRI, 0.02, 19.0, 0.8, 9.0, 0.04)
	SynthDsp.noise(b, 0.0, total, 0.12, 100.0, 0.7, 0.5, 0.02, 27.0, 0.8)
	SynthDsp.drive(b, 1.5)
	return SynthDsp.to_stream(SynthDsp.make_loop(b, 0.3), 0.55, true)


## Caiman hiss, ~1.1 s: forced airy breath swelling and fading (band noise) over a low throaty rattle, a jaw click at the end.
static func _caiman_hiss() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(1.15)
	SynthDsp.noise(b, 0.0, 1.0, 0.55, 0.45, 0.85, 0.45, 0.25)
	SynthDsp.noise(b, 0.0, 1.0, 0.25, 0.5, 0.2, 0.0, 0.2, 28.0, 0.8)
	SynthDsp.tone(b, 0.05, 0.9, 85.0, 70.0, 0.18, 0.5, SynthDsp.SHAPE_SAW, 0.2, 24.0, 0.7, 5.0, 0.04)
	SynthDsp.noise(b, 1.04, 0.03, 0.5, 0.008, 0.9, 0.5, 0.0005)
	return SynthDsp.to_stream(b, 0.7)


## Caiman bite, ~0.6 s: splash burst, a hard double clack of teeth and a short gulp.
static func _caiman_bite() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.65)
	SynthDsp.noise(b, 0.0, 0.3, 0.6, 0.1, 0.4, 0.05, 0.003)
	SynthDsp.tone(b, 0.0, 0.14, 140.0, 70.0, 0.55, 0.05, SynthDsp.SHAPE_SINE, 0.002)
	SynthDsp.noise(b, 0.14, 0.035, 0.9, 0.01, 0.95, 0.6, 0.0005)
	SynthDsp.tone(b, 0.14, 0.05, 1900.0, 900.0, 0.35, 0.015, SynthDsp.SHAPE_TRI, 0.0005)
	SynthDsp.noise(b, 0.2, 0.03, 0.6, 0.008, 0.9, 0.6, 0.0005)
	SynthDsp.tone(b, 0.34, 0.15, 160.0, 90.0, 0.3, 0.06, SynthDsp.SHAPE_SINE, 0.02)
	return SynthDsp.to_stream(b, 0.8)


## Caiman death, ~1.8 s: a weak falling throat exhale, a slow wet rattle, a last body splash.
static func _caiman_death() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(1.9)
	SynthDsp.tone(b, 0.0, 0.9, 95.0, 45.0, 0.45, 0.4, SynthDsp.SHAPE_SAW, 0.05, 0.0, 0.0, 6.0, 0.05)
	SynthDsp.noise(b, 0.0, 0.8, 0.3, 0.35, 0.45, 0.05, 0.08)
	SynthDsp.noise(b, 0.7, 0.6, 0.18, 0.25, 0.25, 0.0, 0.1, 14.0, 0.8)
	SynthDsp.noise(b, 1.3, 0.45, 0.55, 0.15, 0.4, 0.05, 0.004)
	SynthDsp.tone(b, 1.3, 0.2, 130.0, 60.0, 0.5, 0.07, SynthDsp.SHAPE_SINE, 0.003)
	return SynthDsp.to_stream(b, 0.75)


## Snake hiss, ~1.3 s: a steady sibilant rush of air, a faint dry rasp of scales at the start. Reptile only, no rattle.
static func _snake_hiss() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(1.3)
	SynthDsp.noise(b, 0.0, 1.2, 0.5, 0.12, 0.8, 0.5, 0.25)
	SynthDsp.noise(b, 0.0, 0.2, 0.2, 0.02, 0.55, 0.2, 0.05, 40.0, 0.7)
	return SynthDsp.to_stream(b, 0.65)


## Snake bite, ~0.9 s: a fast rush of scales through reeds, a soft heavy thud, one wet snap and a short tightening creak.
static func _snake_bite() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.95)
	SynthDsp.noise(b, 0.0, 0.25, 0.4, 0.06, 0.8, 0.4, 0.02)
	SynthDsp.tone(b, 0.2, 0.15, 110.0, 55.0, 0.5, 0.06, SynthDsp.SHAPE_SINE, 0.004)
	SynthDsp.noise(b, 0.3, 0.03, 0.6, 0.01, 0.9, 0.5, 0.0005)
	SynthDsp.tone(b, 0.45, 0.35, 190.0, 140.0, 0.12, 0.15, SynthDsp.SHAPE_SAW, 0.05, 20.0, 0.5, 4.0, 0.02)
	return SynthDsp.to_stream(b, 0.75)


## Snake death, ~1.8 s: one long weakening hiss, loose coils slumping onto mud, a last dry rasp.
static func _snake_death() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(1.85)
	SynthDsp.noise(b, 0.0, 1.0, 0.45, 0.1, 0.7, 0.45, 0.15)
	SynthDsp.noise(b, 0.9, 0.3, 0.5, 0.15, 0.4, 0.05, 0.003)
	SynthDsp.tone(b, 0.9, 0.2, 100.0, 50.0, 0.45, 0.07, SynthDsp.SHAPE_SINE, 0.004)
	SynthDsp.noise(b, 1.35, 0.35, 0.15, 0.04, 0.5, 0.1, 0.05, 30.0, 0.8)
	return SynthDsp.to_stream(b, 0.7)


## Capybara call, ~0.35 s: a short guttural bark (low saw with a noisy rasp) and a dry click at the end.
static func _capybara_call() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.4)
	SynthDsp.tone(b, 0.0, 0.2, 260.0, 150.0, 0.5, 0.1, SynthDsp.SHAPE_SAW, 0.01)
	SynthDsp.noise(b, 0.0, 0.18, 0.3, 0.2, 0.5, 0.1, 0.01)
	SynthDsp.noise(b, 0.27, 0.025, 0.5, 0.01, 0.9, 0.5, 0.0005)
	return SynthDsp.to_stream(b, 0.7)


## Jabiru bill clatter, ~0.7 s: a burst of four dry hollow clacks, slightly irregular.
static func _jabiru_call() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.75)
	for t: float in [0.0, 0.11, 0.2, 0.34]:
		SynthDsp.noise(b, t, 0.03, 0.8, 0.01, 0.9, 0.6, 0.0005)
		SynthDsp.tone(b, t, 0.04, 1500.0, 700.0, 0.3, 0.015, SynthDsp.SHAPE_TRI, 0.0005)
	return SynthDsp.to_stream(b, 0.7)


## Marsh deer snort, ~0.4 s: a short explosive blow through the nose, a bit of low chest thump under it.
static func _deer_snort() -> AudioStreamWAV:
	var b: PackedFloat32Array = SynthDsp.buf(0.45)
	SynthDsp.noise(b, 0.0, 0.3, 0.8, 0.5, 0.8, 0.05, 0.01)
	SynthDsp.tone(b, 0.0, 0.12, 120.0, 70.0, 0.3, 0.05, SynthDsp.SHAPE_SINE, 0.005)
	return SynthDsp.to_stream(b, 0.75)
