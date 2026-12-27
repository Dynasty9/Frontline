class_name SynthUi
extends RefCounted
## The interface's synthesised sounds: the stats screens' whooshes, ticks,
## slams and medal, objective chimes, map pings, the siren, the radio
## squelch, clicks and the Geiger counter.


static func click_sound(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.04 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / Synth.RATE
		s[i] = sin(TAU * 1600.0 * t) * exp(-t * 120.0) * 0.5
	return Synth.wav(s)


## A Geiger counter's tick: the tube discharging, a hard click with a little
## ring to it - one for each particle it counts.
static func geiger(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.012 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / Synth.RATE
		s[i] = ((rng.randf() * 2.0 - 1.0) * 0.6 + sin(TAU * 3400.0 * t) * 0.4) * exp(-t * 900.0) * 0.8
	return Synth.wav(s)


## A radio keying up: a key click, a breath of band-limited hiss with the
## carrier's whine under it, and the hiss cut off - how a transmission opens
## on the command net.
static func squelch(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.16 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var hp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.35  # take the top off
		var band := lp - hp
		hp += (lp - hp) * 0.06  # and the bottom
		var env := minf(1.0, t * 400.0) * (1.0 - smoothstep(0.1, 0.16, t))
		var click := sin(TAU * 2400.0 * t) * exp(-t * 260.0) * 0.45
		s[i] = band * env * 0.55 + sin(TAU * 1150.0 * t) * env * 0.05 + click
	return Synth.wav(s)


## A panel sliding in: a short breath of air, rising then gone.
static func ui_whoosh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 0.34
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var k := t / dur
		var cut := 0.04 + 0.32 * sin(k * PI)
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * cut
		lp2 += (lp - lp2) * 0.5
		s[i] = (lp - lp2 * 0.6) * pow(sin(k * PI), 1.6) * 1.5
	return Synth.wav(s)


## One tick of a number counting up.
static func ui_tick(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.022 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / Synth.RATE
		s[i] = (sin(TAU * 2700.0 * t) * 0.6 + sin(TAU * 5400.0 * t) * 0.15 + (rng.randf() - 0.5) * 0.12) * exp(-t * 260.0) * 0.55
	return Synth.wav(s)


## The mark on a shooter's glass, heard: a short dry tick, high and hard
## enough to come through his own rifle. `pitch`: the head's is higher.
## `down`: the one that puts a man down, with a knock under it.
static func hit_mark(rng: RandomNumberGenerator, pitch: float, down: float) -> AudioStreamWAV:
	var n := int((0.06 + 0.12 * down) * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / Synth.RATE
		var snap := (rng.randf() * 2.0 - 1.0) * exp(-t * 900.0) * 0.8
		var tick := (sin(TAU * 2350.0 * pitch * t) + 0.55 * sin(TAU * 3920.0 * pitch * t)) * exp(-t * 95.0)
		# (a second tick a moment after the first, and the knock)
		var u := t - 0.045
		var again := sin(TAU * 1750.0 * pitch * u) * exp(-u * 60.0) * down if u > 0.0 else 0.0
		var knock := sin(TAU * (150.0 + 190.0 * exp(-t * 40.0)) * t) * exp(-t * 26.0) * down
		s[i] = snap + tick * 0.6 + again * 0.6 + knock * 0.9
	return Synth.wav(Synth.peak(s, 0.9))


## The end-of-battle banner landing: a sub drop under a hard transient, a
## metal ring, and a long dark tail. low: the defeat's, heavier and duller.
static func ui_slam(rng: RandomNumberGenerator, low: bool) -> AudioStreamWAV:
	var dur := 1.8
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	var tail := 0.0
	var f0 := 70.0 if low else 95.0
	var f1 := 30.0 if low else 40.0
	for i in n:
		var t := float(i) / Synth.RATE
		var f := f1 + (f0 - f1) * exp(-t * 6.0)
		ph += TAU * f / Synth.RATE
		var sub := sin(ph) * exp(-t * (2.6 if low else 3.4)) * 0.95
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * (0.35 if low else 0.55)
		var hit := lp * exp(-t * 22.0) * 0.9
		var ring := 0.0
		if not low:
			ring = (sin(TAU * 1830.0 * t) * 0.5 + sin(TAU * 2750.0 * t) * 0.35 + sin(TAU * 4120.0 * t) * 0.15) * exp(-t * 9.0) * 0.16
		tail += ((rng.randf() * 2.0 - 1.0) - tail) * 0.06
		var verb := tail * exp(-t * 2.2) * (1.0 - exp(-t * 30.0)) * 0.55
		s[i] = (sub + hit + ring + verb) * 0.64
	return Synth.wav(s)


## An honour landing: a bright little chord and a sparkle over it.
static func ui_medal(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 1.1
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var notes := [1046.5, 1568.0, 2093.0]
	for i in n:
		var t := float(i) / Synth.RATE
		var v := 0.0
		for j in notes.size():
			var lt := t - j * 0.045
			if lt < 0.0:
				continue
			var f: float = notes[j] * (1.0 + 0.003 * sin(TAU * 5.5 * lt))
			v += (sin(TAU * f * lt) * 0.7 + sin(TAU * f * 2.0 * lt) * 0.12) * minf(1.0, lt * 300.0) * exp(-lt * 4.2) * 0.22
		var sp := (rng.randf() - 0.5) * exp(-t * 14.0) * 0.12 * sin(TAU * 7300.0 * t)
		s[i] = v + sp
	return Synth.wav(s)


## A co-commander's ping: a few short, bright pips, clear of the radio chimes
## so it never reads as an objective.
static func pip(_rng: RandomNumberGenerator, notes: Array, step: float) -> AudioStreamWAV:
	var n := int((step * notes.size() + 0.16) * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / Synth.RATE
		var k := mini(int(t / step), notes.size() - 1)
		var lt := t - k * step
		var f: float = notes[k]
		var env := minf(1.0, lt * 500.0) * exp(-lt * (16.0 if k == notes.size() - 1 else 34.0))
		s[i] = (sin(TAU * f * t) * 0.85 + sin(TAU * f * 3.0 * t) * 0.07) * env * 0.3
	return Synth.wav(s)


## A wave coming on (Holdout): a hand-cranked air-raid siren winding up,
## holding and dying away, heard from across the base (a slap back off the
## walls behind it).
static func siren(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 3.2
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i: int in n:
		var t := float(i) / Synth.RATE
		var up := smoothstep(0.0, 1.1, t)
		var down := smoothstep(dur - 1.2, dur, t)
		var f := 220.0 + 430.0 * up - 300.0 * down
		ph += TAU * f / Synth.RATE
		# the rotor chopping the air: a little flutter on the tone
		var chop := 0.85 + 0.15 * sin(TAU * 31.0 * t)
		var env := minf(1.0, t * 6.0) * (1.0 - down * 0.95)
		s[i] = (sin(ph) + 0.38 * sin(ph * 2.0) + 0.16 * sin(ph * 3.0) + 0.06 * sin(ph * 5.0)) * chop * env * 0.22
	var back := int(0.17 * Synth.RATE)
	for i: int in range(n - 1, back - 1, -1):
		s[i] += s[i - back] * 0.3
	return Synth.wav(s)


## A mission's radio chime: a burst of squelch, then a short run of tones
## (rising for good news, falling for bad).
static func chime(_rng: RandomNumberGenerator, notes: Array) -> AudioStreamWAV:
	var step := 0.13
	var n := int((0.06 + step * notes.size() + 0.25) * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var seed_v := 12345
	for i in n:
		var t := float(i) / Synth.RATE
		var v := 0.0
		if t < 0.06:
			seed_v = (seed_v * 1103515245 + 12345) & 0x7fffffff
			v += (float(seed_v) / 0x7fffffff - 0.5) * 0.18 * (1.0 - t / 0.06)
		var k := int((t - 0.06) / step)
		if t >= 0.06 and k < notes.size():
			var lt := t - 0.06 - k * step
			var env := minf(1.0, lt * 200.0) * exp(-lt * (9.0 if k == notes.size() - 1 else 16.0))
			var f: float = notes[k]
			v += (sin(TAU * f * t) * 0.8 + sin(TAU * f * 2.0 * t) * 0.15) * env * 0.32
		elif t >= 0.06:
			var lt2 := t - 0.06 - (notes.size() - 1) * step
			var f2: float = notes[notes.size() - 1]
			v += sin(TAU * f2 * t) * exp(-lt2 * 9.0) * 0.32 * 0.8
		s[i] = v
	return Synth.wav(s)
