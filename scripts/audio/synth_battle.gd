class_name SynthBattle
extends RefCounted
## The battle's synthesised sounds: guns near and far, bursts and booms,
## rounds striking, aircraft, rotors and engines, weather, fire, footsteps,
## doors and grenades. Each takes the sound's own RandomNumberGenerator
## (Sfx._recipes names them) and runs on a worker thread.


static func gun(rng: RandomNumberGenerator, dur: float, vol: float, crack_hz: float, body: float) -> AudioStreamWAV:
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var a := clampf(crack_hz / Synth.RATE * 6.0, 0.05, 0.9)
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * a
		var crack := lp * exp(-t * 38.0)
		var thump := sin(TAU * 95.0 * t) * exp(-t * 28.0) * body
		s[i] = (crack * 1.4 + thump) * vol
	return Synth.wav(s)


## A sniper's magnum: the supersonic crack and the blast behind it, then the
## report rolling back off the ground for a second and more - the one shot in
## a firefight that's heard apart from the rest.
static func sniper(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 1.7
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var body := 0.0
	var roll := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.6
		body += (noise - body) * 0.07
		roll += (body - roll) * 0.018
		var crack := lp * exp(-t * 70.0) * 1.5
		var blast := (body * 2.6 + sin(TAU * 68.0 * t) * 0.7) * exp(-t * 13.0)
		var tail := roll * 10.0 * exp(-t / 0.5) * (1.0 - exp(-t * 18.0))
		s[i] = (crack + blast + tail) * 0.85
	# (the slap coming back off a treeline, a hill, a house: a few dull returns)
	var dry := s.duplicate()
	for e: Vector2 in [Vector2(0.21, 0.32), Vector2(0.38, 0.2), Vector2(0.66, 0.12)]:
		var off := int(e.x * Synth.RATE)
		var f := 0.0
		for i in range(off, n):
			f += (dry[i - off] - f) * 0.12
			s[i] += f * e.y
	return Synth.wav(s)


## A pressure crack, turbulent body and scattered ground returns. Integrating
## the falling pitch avoids the old sine sweep reversing into a synthetic hum.
static func bang(rng: RandomNumberGenerator, dur: float, vol: float, base_hz: float) -> AudioStreamWAV:
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var body := 0.0
	var rumble := 0.0
	var crack := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf_range(-1.0, 1.0)
		crack += (noise - crack) * 0.62
		body += (noise - body) * lerpf(0.025, 0.20, exp(-t * 12.0))
		rumble += (body - rumble) * 0.025
		phase += TAU * base_hz * (0.75 + 0.9 * exp(-t * 18.0)) / Synth.RATE
		var attack := 1.0 - exp(-t * 1800.0)
		var report := (crack - body) * exp(-t * 55.0)
		var punch := (body * 3.2 + sin(phase) * 0.55) * exp(-t * 8.0)
		var tail := rumble * 15.0 * exp(-t / (dur * 0.34)) * (1.0 - exp(-t * 35.0))
		s[i] = (report + punch + tail) * attack
	# Irregular, filtered ground returns keep the report broad without a
	# regular delay train or an indoor reverb washing over the battlefield.
	var direct := s.duplicate()
	for delay: float in [0.071, 0.137, 0.223]:
		var offset := int((delay + rng.randf_range(-0.012, 0.012)) * Synth.RATE)
		var echo := 0.0
		for i in range(offset, n):
			echo += (direct[i - offset] - echo) * 0.12
			s[i] += echo * 0.24
	# Sparse grit follows the report, rather than a continuous white-noise hiss.
	for hit in int(6.0 + dur * 4.0):
		var at := rng.randf_range(0.12, dur * 0.8)
		var start := int(at * Synth.RATE)
		var level := rng.randf_range(0.035, 0.11) * exp(-at / dur * 2.5)
		var grit := 0.0
		for i in range(start, mini(n, start + int(0.055 * Synth.RATE))):
			var t := float(i - start) / Synth.RATE
			grit += (rng.randf_range(-1.0, 1.0) - grit) * 0.35
			s[i] += grit * level * exp(-t * 85.0) * minf(t * 2000.0, 1.0)
	var peak := 0.001
	for i in n:
		s[i] *= smoothstep(0.0, 0.08, float(n - 1 - i) / Synth.RATE)
		peak = maxf(peak, absf(s[i]))
	for i in n:
		s[i] *= 0.92 * vol / peak
	return Synth.wav(s)


static func ricochet(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.19 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var previous := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var grit := rng.randf_range(-1.0, 1.0)
		# A short scrape and two damped metal modes leave room for the strike.
		var scrape := (grit - previous) * 0.16 * exp(-t * 46.0)
		var ring := sin(TAU * 724.0 * t) * 0.14 + sin(TAU * 1183.0 * t) * 0.08
		s[i] = (scrape + ring * exp(-t * 37.0)) * minf(t * 1800.0, 1.0)
		previous = grit
	return Synth.wav(s)


static func drone_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.5 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var ph2 := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		ph += TAU * (196.0 + sin(TAU * 4.0 * t) * 6.0) / Synth.RATE
		ph2 += TAU * 392.0 / Synth.RATE
		var saw := fmod(ph / TAU, 1.0) * 2.0 - 1.0
		var saw2 := fmod(ph2 / TAU, 1.0) * 2.0 - 1.0
		s[i] = (saw * 0.35 + saw2 * 0.15 + (rng.randf() - 0.5) * 0.08) * 0.8
	return Synth.wav(s, true)


static func whoosh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.7 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var a := 0.05 + t * 0.4
		lp += ((rng.randf() * 2.0 - 1.0) - lp) * a
		s[i] = lp * exp(-t * 3.0) * (1.0 - exp(-t * 60.0)) * 1.6
	return Synth.wav(s)


## Jet pass: rising roar, a doppler drop as it goes over, rumble trailing off.
static func jet(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(5.0 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var t_pass := 2.2
		var near := 1.0 / (1.0 + pow((t - t_pass) * 1.6, 2.0))
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * (0.08 + near * 0.25)
		lp2 += (lp - lp2) * 0.2
		var f := 900.0 if t < t_pass else 900.0 - minf(1.0, (t - t_pass) * 2.0) * 380.0
		ph += TAU * f / Synth.RATE
		var whine := sin(ph) * 0.12 * near
		var env := clampf(t / 1.2, 0.0, 1.0) * clampf((5.0 - t) / 1.5, 0.0, 1.0)
		s[i] = (lp2 * 2.6 * (0.35 + near) + whine) * env
	return Synth.wav(s)


## Continuous air sounds travel with their on-screen source. The engine has a
## low exhaust rumble; a falling object has only the uneven rush around it.
static func airflow_loop(rng: RandomNumberGenerator, engine: bool) -> AudioStreamWAV:
	var fade := int(0.12 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(3 * Synth.RATE + fade)
	var bass := 0.0
	var body := 0.0
	var air := 0.0
	var gust := 0.0
	var exhaust := 0.0
	var resonance := 0.0
	for i in s.size():
		var noise := rng.randf_range(-1.0, 1.0)
		bass += 0.016 * (noise - bass)
		body += 0.11 * (noise - body)
		air += 0.46 * (noise - air)
		gust += 0.0008 * (rng.randf_range(-1.0, 1.0) - gust)
		var breath := clampf(1.0 + 7.0 * gust, 0.55, 1.45)
		if engine:
			# Broad exhaust resonance gives the flypast weight on small speakers.
			exhaust += 0.042 * resonance
			resonance += 0.042 * (noise - exhaust - 0.55 * resonance)
			s[i] = tanh(3.1 * exhaust + 2.5 * bass + 0.92 * body) * breath + 0.15 * (air - body)
		else:
			s[i] = (air - body + 0.4 * (body - bass)) * breath
	return Synth.wav(Synth.normalize(Synth.seamless(s, fade), -14.0 if engine else -19.0), true)


## Two close mechanical sounds distinguish the release from the air rushing past.
static func rack_release(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	s.resize(int(0.16 * Synth.RATE))
	var body := 0.0
	for i in s.size():
		var t := float(i) / Synth.RATE
		var noise := rng.randf_range(-1.0, 1.0)
		body += 0.14 * (noise - body)
		var catch := 0.0
		if t >= 0.035:
			var age := t - 0.035
			catch = (0.42 * (noise - body) + 0.4 * sin(TAU * 710.0 * age)) * exp(-age * 80.0)
		s[i] = (2.2 * body + 0.48 * sin(TAU * 190.0 * t)) * exp(-t * 52.0) + catch
	return Synth.wav(s)


## Helicopter rotor: low thudding blade slap over turbine whine.
static func rotor_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.0 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.12
		var slap := pow(maxf(0.0, sin(TAU * 5.0 * t)), 8.0)
		ph += TAU * 1450.0 / Synth.RATE
		s[i] = (lp * (0.4 + 2.2 * slap) + sin(ph) * 0.05) * 0.8
	return Synth.wav(s, true)


## Wind: air rushing past (noise from a few hundred hertz up) and a hollow
## howl whose pitch rises as it blows harder, in gusts that come and go
## irregularly. The gusts are slow swells whose periods divide the loop, so it
## repeats seamlessly and only every ten seconds. Nothing much below 200 Hz:
## low noise that swells and fades sounds like surf on a beach, not wind.
static func wind_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var secs := 10.0
	var n := int(secs * Synth.RATE)
	var fade := int(0.5 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n + fade)
	var parts := []
	for k: int in [1, 2, 3, 5, 8]:
		parts.append([float(k), rng.randf() * TAU, rng.randf_range(0.5, 1.0) / pow(float(k), 0.6)])
	var top := 0.0
	for p: Variant in parts:
		top += float(p[2])
	var g := 0.0
	var f := 0.0
	var low := 0.0
	var band := 0.0
	var lp := 0.0
	var hp := 0.0
	for i in n + fade:
		if i % 32 == 0:
			var t := float(i) / Synth.RATE
			var v := 0.0
			for p: Variant in parts:
				v += float(p[2]) * sin(TAU * float(p[0]) * t / secs + float(p[1]))
			g = 0.5 + 0.5 * v / top
			f = 2.0 * sin(PI * (230.0 + 420.0 * g) / Synth.RATE)
		var w := rng.randf() * 2.0 - 1.0
		# the howl: noise through a resonant band-pass (a state-variable filter)
		low += f * band
		band += f * (w - low - 0.45 * band)
		# the rush: noise between ~250 Hz and ~1.5 kHz
		lp += (w - lp) * 0.28
		hp += (lp - hp) * 0.07
		# (the rush swells only a little with the gusts: a deep swell of broad
		# noise, coming and going every few seconds, is what surf sounds like)
		s[i] = band * 0.22 * (0.55 + 0.45 * g) + (lp - hp) * 0.35 * (0.7 + 0.3 * g)
	return Synth.wav(Synth.normalize(Synth.seamless(s, fade), -20.0), true)


## The battle somewhere else, a gun at a time: one far-off thump, muffled by
## the kilometres between (nothing much above a few hundred hertz), with a long
## rolling tail as it echoes off the hills; some guns fire a pair or a ripple.
## Each recipe name seeds its own, so the five variants differ. Played now and
## then by Atmosphere (more often the hotter the battle), never as a loop: a
## loop's pattern of thumps came round every eight seconds, and its bed of low
## noise between them sounded like surf.
static func far_gun(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var secs := rng.randf_range(2.6, 3.6)
	var n := int(secs * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var shots := 1 if rng.randf() < 0.6 else rng.randi_range(2, 3)
	var at := 0.0
	for j in shots:
		var k0 := int(at * Synth.RATE)
		var amp := rng.randf_range(0.6, 1.0) * (1.0 if j == 0 else 0.7)
		var f0 := rng.randf_range(40.0, 60.0)
		var a := 0.0
		var b := 0.0
		for i in range(k0, n):
			var t := float(i - k0) / Synth.RATE
			a += ((rng.randf() * 2.0 - 1.0) - a) * 0.07
			b += (a - b) * 0.07
			# a soft onset (the crack is lost at this range), then the roll
			var env := (1.0 - exp(-t * 40.0)) * (exp(-t * 3.2) + 0.25 * exp(-t * 0.9))
			s[i] += (b * 6.0 + sin(TAU * f0 * t) * 0.35 * exp(-t * 4.0)) * env * amp
		at += rng.randf_range(0.35, 0.9)
	# take out what's below hearing (it only reads as pressure), and fade the end
	var h := 0.0
	for i in n:
		h += (s[i] - h) * 0.01
		s[i] -= h
		s[i] *= clampf(float(n - i) / (0.3 * Synth.RATE), 0.0, 1.0)
	return Synth.wav(Synth.normalize(s, -18.0))


## One big bang a long way off: the far gun's thump without its ripple (the
## crack is lost at this range, nothing much above a few hundred hertz is left),
## then the roll as it echoes back off the ground and the hills.
static func far_boom(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var secs := rng.randf_range(2.2, 3.0)
	var n := int(secs * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f0 := rng.randf_range(36.0, 55.0)
	var a := 0.0
	var b := 0.0
	var echo := int(rng.randf_range(0.25, 0.6) * Synth.RATE)
	for i in n:
		var t := float(i) / Synth.RATE
		a += ((rng.randf() * 2.0 - 1.0) - a) * 0.08
		b += (a - b) * 0.08
		var env := (1.0 - exp(-t * 55.0)) * (exp(-t * 3.6) + 0.22 * exp(-t * 0.8))
		s[i] += (b * 6.0 + sin(TAU * f0 * t) * 0.45 * exp(-t * 5.0)) * env
		if i >= echo:
			s[i] += s[i - echo] * 0.28  # (the hills answer)
	var h := 0.0
	for i in n:
		h += (s[i] - h) * 0.01
		s[i] -= h
		s[i] *= clampf(float(n - i) / (0.3 * Synth.RATE), 0.0, 1.0)
	return Synth.wav(Synth.peak(s, 0.85))


## The pressure of a heavy shell, felt as much as heard: a deep thump falling
## fast in pitch under the bang (blast_layers), with no crack of its own.
static func boom_sub(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := rng.randf_range(1.2, 1.5)
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f_end := rng.randf_range(30.0, 38.0)
	var phase := 0.0
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		phase += TAU * (f_end + 55.0 * exp(-t * 9.0)) / Synth.RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.03
		lp2 += (lp - lp2) * 0.03
		var env := (1.0 - exp(-t * 400.0)) * (0.85 * exp(-t * 3.2) + 0.15 * exp(-t * 1.1))
		# (a little rounded off at the top, as a speaker pushed hard does)
		s[i] = tanh((sin(phase) + lp2 * 9.0) * env * 1.6)
	for i in n:
		s[i] *= clampf(float(n - 1 - i) / (0.15 * Synth.RATE), 0.0, 1.0)
	return Synth.wav(Synth.peak(s, 0.95))


## The ringing in a man's ears after a blast close by: a thin high tone,
## two near pitches beating slowly against each other, there at once and
## fading over four seconds.
static func ear_ring(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 4.5
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := rng.randf_range(3300.0, 3900.0)
	var beat := rng.randf_range(4.0, 7.0)
	for i in n:
		var t := float(i) / Synth.RATE
		var env := (1.0 - exp(-t * 60.0)) * exp(-t * 0.75) * clampf((dur - t) / 0.4, 0.0, 1.0)
		s[i] = (sin(TAU * f * t) + 0.6 * sin(TAU * (f + beat) * t)) * env
	return Synth.wav(Synth.peak(s, 0.5))


## The earth a shell threw coming back down round you: a patter of clods
## and grit, thickest a moment after the bang and thinning over a couple of
## seconds, over the soft hiss of sand and dust settling.
static func debris_rain(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var dur := 2.6
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var hiss := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		hiss += (rng.randf_range(-1.0, 1.0) - hiss) * 0.25
		s[i] = hiss * 0.05 * smoothstep(0.0, 0.35, t) * exp(-maxf(0.0, t - 0.5) * 1.6)
	for h in 90:
		# (most land early, a few stragglers late)
		var at := 0.04 + pow(rng.randf(), 1.7) * 2.2
		var start := int(at * Synth.RATE)
		var big := rng.randf() < 0.22
		var len_s := rng.randf_range(0.03, 0.07) if big else rng.randf_range(0.006, 0.02)
		var level := rng.randf_range(0.25, 1.0) * (1.0 if big else 0.45) * exp(-at * 0.9)
		var tone := rng.randf_range(90.0, 220.0)
		var dark := rng.randf_range(0.08, 0.2) if big else rng.randf_range(0.25, 0.6)
		var lp := 0.0
		for i in range(start, mini(n, start + int(len_s * Synth.RATE))):
			var t := float(i - start) / Synth.RATE
			lp += (rng.randf_range(-1.0, 1.0) - lp) * dark
			var knock := sin(TAU * tone * t) * 0.6 if big else 0.0
			s[i] += (lp + knock) * level * exp(-t / len_s * 4.0) * minf(t * 3000.0, 1.0)
	for i in n:
		s[i] *= clampf(float(n - 1 - i) / (0.2 * Synth.RATE), 0.0, 1.0)
	return Synth.wav(Synth.peak(s, 0.8))


## A rifle round going past close: a supersonic bullet drags a shock wave, heard
## as a sharp crack (an N-shaped jump in pressure, there and gone in a few
## thousandths of a second) and a thin tearing hiss as it goes, with the crack
## slapping back off the ground a moment later.
static func snap(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.14 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var wave := rng.randf_range(0.0018, 0.0028)
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var crack := 0.0
		if t < wave:
			crack = 1.0 - 2.0 * t / wave
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.55
		var hiss := (noise - lp) * exp(-t * 32.0) * (1.0 - exp(-t * 900.0))
		s[i] = crack * 0.95 + hiss * 0.45
	var slap := int(rng.randf_range(0.006, 0.012) * Synth.RATE)
	for i in range(n - 1, slap - 1, -1):
		s[i] += s[i - slap] * 0.3
	return Synth.wav(Synth.peak(s, 0.9))


## A round passing right by a man's head: the shock wave is a slap, with weight
## under it, and comes again off the ground and off his own helmet.
static func crack(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.22 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var wave := rng.randf_range(0.0011, 0.0016)
	var body := rng.randf_range(150.0, 210.0)
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.35
		var front := 1.0 - 2.0 * t / wave if t < wave else 0.0
		var tear := (noise - lp) * exp(-t * 95.0) * 0.85
		var slap := sin(TAU * body * t * (1.0 - t * 1.5)) * exp(-t * 55.0) * 0.5
		var air := (noise - lp) * exp(-t * 20.0) * 0.1
		s[i] = front + tear + slap + air
	for bounce: Array in [[rng.randf_range(0.004, 0.007), 0.45], [rng.randf_range(0.013, 0.021), 0.28]]:
		var back := int(float(bounce[0]) * Synth.RATE)
		var k: float = bounce[1]
		for i in range(n - 1, back - 1, -1):
			s[i] += s[i - back] * k
	for i in n:
		s[i] = tanh(s[i] * 1.5) * clampf(float(n - 1 - i) / (0.04 * Synth.RATE), 0.0, 1.0)
	return Synth.wav(Synth.peak(s, 0.95))


## The air a round tore, going away from him: a narrow hiss, up in a moment and
## gone in a third of a second, its pitch falling as it leaves.
static func whiz(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.42 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var from := rng.randf_range(3600.0, 4600.0)
	var to := rng.randf_range(900.0, 1300.0)
	var flutter := rng.randf_range(55.0, 90.0)  # (it wobbles on its way)
	var low := 0.0
	var band := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var f := to + (from - to) * exp(-t * 9.0)
		var g := 2.0 * sin(PI * f / Synth.RATE)
		var high := rng.randf() * 2.0 - 1.0 - low - 0.22 * band
		band += g * high
		low += g * band
		s[i] = band * (1.0 - exp(-t * 110.0)) * exp(-t * 11.0) * (1.0 + 0.3 * sin(TAU * flutter * t)) * clampf(float(n - 1 - i) / (0.06 * Synth.RATE), 0.0, 1.0)
	return Synth.wav(Synth.peak(s, 0.8))


## What a round throws up by him coming down on his helmet and sleeves: a
## spatter of grains, thickest at first.
static func patter(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.7 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for q in 46:
		var at := rng.randf() * rng.randf() * 0.6
		var level := rng.randf_range(0.12, 1.0) * (1.0 - at)
		var heavy := rng.randf()
		var knock := rng.randf_range(260.0, 900.0)
		var lp := 0.0
		var k0 := int(at * Synth.RATE)
		for i in range(k0, mini(n, k0 + int(0.03 * Synth.RATE))):
			var t := float(i - k0) / Synth.RATE
			lp += ((rng.randf() * 2.0 - 1.0) - lp) * (0.65 - 0.45 * heavy)
			s[i] += (lp + sin(TAU * knock * t) * heavy * 0.5) * level * exp(-t * lerpf(420.0, 170.0, heavy))
	return Synth.wav(Synth.peak(s, 0.7))


## A round striking his own plate or his own body: a punch he hears through
## his bones, all weight, with the slap of cloth on top.
static func hit_body(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.35 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var phase := 0.0
	var a := 0.0
	var b := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		phase += TAU * (52.0 + 95.0 * exp(-t * 38.0)) / Synth.RATE
		a += ((rng.randf() * 2.0 - 1.0) - a) * 0.22
		b += (a - b) * 0.3
		s[i] = tanh((sin(phase) * exp(-t * 15.0) * 1.2 + b * exp(-t * 60.0) * 6.0 + a * exp(-maxf(0.0, t - 0.03) * 32.0) * 0.5) * 1.6)
		s[i] *= clampf(float(n - 1 - i) / (0.08 * Synth.RATE), 0.0, 1.0)
	return Synth.wav(Synth.peak(s, 0.95))


## One beat of his own heart, as he hears it in his ears: the two knocks of
## it, the second lighter.
static func heart(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.42 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for knock: Array in [[0.0, 1.0, 58.0], [0.17, 0.62, 71.0]]:
		var k0 := int(float(knock[0]) * Synth.RATE)
		var level: float = knock[1]
		var f: float = knock[2]
		for i in range(k0, n):
			var t := float(i - k0) / Synth.RATE
			s[i] += (sin(TAU * f * t) + 0.35 * sin(TAU * f * 2.1 * t)) * (1.0 - exp(-t * 170.0)) * exp(-t * 24.0) * level
	for i in n:
		s[i] *= clampf(float(n - 1 - i) / (0.06 * Synth.RATE), 0.0, 1.0)
	return Synth.wav(Synth.peak(s, 0.9))


## A hard breath in and out through his mouth: air, shaped by it (in, high and
## thin; out, lower and fuller).
static func breath(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.05 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var out_at := rng.randf_range(0.42, 0.48)
	var shift := rng.randf_range(0.93, 1.07)
	var low1 := 0.0
	var band1 := 0.0
	var low2 := 0.0
	var band2 := 0.0
	var rough := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var inward := t < out_at
		var f1 := (1250.0 if inward else 720.0) * shift
		var f2 := (2900.0 if inward else 1750.0) * shift
		var noise := rng.randf() * 2.0 - 1.0
		rough += (rng.randf() * 2.0 - 1.0 - rough) * 0.004
		var g1 := 2.0 * sin(PI * f1 / Synth.RATE)
		band1 += g1 * (noise - low1 - 0.55 * band1)
		low1 += g1 * band1
		var g2 := 2.0 * sin(PI * f2 / Synth.RATE)
		band2 += g2 * (noise - low2 - 0.6 * band2)
		low2 += g2 * band2
		var env := 0.0
		if inward:
			env = 0.55 * pow(sin(PI * clampf(t / (out_at - 0.03), 0.0, 1.0)), 1.3)
		else:
			var u := (t - out_at) / (1.05 - out_at)
			env = (1.0 - exp(-u * 16.0)) * pow(1.0 - u, 1.7)
		s[i] = (band1 + band2 * 0.5 + noise * 0.12) * env * (1.0 + 6.0 * rough)
	return Synth.wav(Synth.peak(s, 0.7))


## A machine gun firing a long way off: a short burst of dull taps.
static func far_mg(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var rate := rng.randf_range(8.0, 12.0)
	var taps := rng.randi_range(4, 10)
	var n := int((float(taps) / rate + 0.3) * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for q in taps:
		var k0 := int((float(q) / rate + rng.randf_range(0.0, 0.012)) * Synth.RATE)
		var a := 0.0
		var b := 0.0
		for i in range(k0, mini(n, k0 + int(0.12 * Synth.RATE))):
			a += ((rng.randf() * 2.0 - 1.0) - a) * 0.3
			b += (a - b) * 0.3
			s[i] += b * exp(-float(i - k0) / Synth.RATE * 45.0) * rng.randf_range(0.8, 1.0)
	return Synth.wav(Synth.normalize(s, -22.0))


## Rain: dense hiss with patter (seamless 3 s loop).
static func rain_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(3.0 * Synth.RATE)
	var fade := int(0.3 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n + fade)
	var lp := 0.0
	var hp := 0.0
	for i in n + fade:
		var w := rng.randf() * 2.0 - 1.0
		lp += (w - lp) * 0.35
		hp += (lp - hp) * 0.05
		var v := (lp - hp) * 0.5
		if rng.randf() < 0.004:
			v += (rng.randf() - 0.5) * 0.6
		s[i] = v
	return Synth.wav(Synth.seamless(s, fade), true)


## A fire close to: the breathing roar of the flames under a run of crackles
## and the odd sharp pop of sap or a round cooking off. The roar sits between
## ~150 and ~500 Hz: below that, noise that swells reads as surf, like the old
## wind did. Its breathing repeats twice and five times a loop, so it's seamless.
static func fire_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(4.0 * Synth.RATE)
	var fade := int(0.3 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n + fade)
	var a := 0.0
	var b := 0.0
	var hp := 0.0
	var ck := 0.0
	var ck_lp := 0.0
	for i in n + fade:
		var t := float(i) / Synth.RATE
		var w := rng.randf() * 2.0 - 1.0
		a += (w - a) * 0.12
		b += (a - b) * 0.12
		hp += (b - hp) * 0.04
		var roar := (b - hp) * (0.7 + 0.18 * sin(t * TAU * 0.5) + 0.12 * sin(t * TAU * 1.25 + 1.0))
		if rng.randf() < 0.0016:
			ck = rng.randf_range(0.25, 0.8)
		elif rng.randf() < 0.00006:
			ck = 1.0
		ck *= 0.988
		ck_lp += (rng.randf() * 2.0 - 1.0 - ck_lp) * 0.55
		s[i] = roar * 0.65 + ck_lp * ck * 0.5
	return Synth.wav(Synth.seamless(s, fade), true)


## Thunder: a crack followed by a long rolling rumble.
static func thunder(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(5.0 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var w := rng.randf() * 2.0 - 1.0
		lp += (w - lp) * 0.04
		lp2 += (lp - lp2) * 0.05
		var roll := (0.6 + 0.4 * sin(TAU * 1.3 * t) * sin(TAU * 0.7 * t + 2.0)) * exp(-t * 0.7)
		var crack := w * exp(-t * 14.0) * 0.6
		s[i] = (lp2 * 9.0 * roll + crack) * minf(1.0, t * 30.0)
	return Synth.wav(s)


## Masonry coming down: a deep crunch as the wall gives, then a long
## grinding rumble of brick and stone tumbling on itself, the odd chunk
## knocking loose in it, dying away as the heap settles.
static func collapse(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(3.2 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var grit := 0.0
	var knock := 0.0
	var kf := 90.0
	var ph := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var w := rng.randf() * 2.0 - 1.0
		lp += (w - lp) * 0.06
		lp2 += (lp - lp2) * 0.08
		grit += (w - grit) * 0.4
		# chunks knocking loose: more of them early, while it's still falling
		if rng.randf() < 0.0009 * exp(-t * 0.9):
			knock = rng.randf_range(0.4, 1.0)
			kf = rng.randf_range(60.0, 160.0)
		knock *= 0.9993
		ph += TAU * kf / Synth.RATE
		var give := exp(-t * 6.0) * (lp2 * 14.0 + w * 0.25)
		var roll := lp2 * 10.0 * (0.7 + 0.3 * sin(TAU * 2.1 * t)) * exp(-t * 1.1) * minf(1.0, t * 8.0)
		var rubble := (grit - lp) * 0.22 * exp(-t * 1.4)
		s[i] = (give + roll + rubble + sin(ph) * knock * 0.35 * exp(-t * 0.6)) * minf(1.0, t * 400.0)
	return Synth.wav(s)


## A round cooking off in a burning hull: a flat, sharp crack (no barrel to
## make a report of it), the rattle of the hull round it.
static func cook_off(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.45 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var hp := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var w := rng.randf() * 2.0 - 1.0
		lp += (w - lp) * 0.08
		hp = w - lp
		var crack := hp * exp(-t * 70.0) * 1.1
		var thump := lp * 6.0 * exp(-t * 18.0)
		var rattle := sin(TAU * 410.0 * t) * sin(TAU * 1270.0 * t) * 0.18 * exp(-t * 22.0)
		s[i] = (crack + thump + rattle) * minf(1.0, t * 4000.0)
	return Synth.wav(s)


static func whistle(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.4 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var f := 1500.0 - t * 600.0 + sin(TAU * 5.0 * t) * 20.0
		ph += TAU * f / Synth.RATE
		s[i] = sin(ph) * 0.35 * minf(1.0, t * 1.5) * (1.0 - exp(-(1.4 - t) * 30.0))
	return Synth.wav(s)


## A round going into the earth: a dull, heavy punch with the soil it threw
## up pattering back down after it.
static func hit_dirt(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.32 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := rng.randf_range(70.0, 95.0)
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.18
		var punch := sin(TAU * f * t * (1.0 - t * 0.8)) * exp(-t * 28.0)
		var burst := lp * 2.2 * exp(-t * 40.0)
		var patter := 0.0
		if rng.randf() < 0.012 * exp(-t * 9.0):
			patter = rng.randf_range(-0.5, 0.5)
		s[i] = (punch * 0.9 + burst + patter * 0.4) * minf(t * 4000.0, 1.0)
	return Synth.wav(Synth.peak(s, 0.9))


## A round striking stone or brick: a hard, bright crack and the grit of
## the chips flying off it.
static func hit_stone(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.2 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := rng.randf_range(1700.0, 2600.0)
	var prev := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		var crack := (noise - prev) * exp(-t * 110.0)
		var ring := sin(TAU * f * t) * 0.25 * exp(-t * 70.0)
		var grit := noise * 0.18 * exp(-t * 22.0)
		var body := sin(TAU * 160.0 * t) * 0.4 * exp(-t * 60.0)
		s[i] = (crack * 0.9 + ring + grit + body) * minf(t * 6000.0, 1.0)
		prev = noise
	return Synth.wav(Synth.peak(s, 0.85))


## A round striking steel: a sharp clang with the plate ringing on after it.
static func hit_metal(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.45 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f0 := rng.randf_range(900.0, 1400.0)
	var prev := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		var hit := (noise - prev) * exp(-t * 150.0)
		var ring := (sin(TAU * f0 * t) * 0.35 + sin(TAU * f0 * 2.76 * t) * 0.22 + sin(TAU * f0 * 5.4 * t) * 0.12) * exp(-t * 11.0)
		s[i] = (hit * 0.8 + ring) * minf(t * 8000.0, 1.0)
		prev = noise
	return Synth.wav(Synth.peak(s, 0.8))


## A round going into timber: a hollow knock and the crack of splinters.
static func hit_wood(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.2 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var f := rng.randf_range(220.0, 300.0)
	var prev := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		var knock := (sin(TAU * f * t) * 0.7 + sin(TAU * f * 2.3 * t) * 0.3) * exp(-t * 45.0)
		var splinter := (noise - prev) * 0.5 * exp(-t * 70.0)
		s[i] = (knock + splinter) * minf(t * 5000.0, 1.0)
		prev = noise
	return Synth.wav(Synth.peak(s, 0.85))


## A round striking a man: a short, wet, dull slap.
static func hit_flesh(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.14 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.3
		s[i] = (sin(TAU * 140.0 * t) * 0.7 * exp(-t * 50.0) + lp * 1.4 * exp(-t * 60.0)) * minf(t * 5000.0, 1.0)
	return Synth.wav(Synth.peak(s, 0.8))


static func thud(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.18 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / Synth.RATE
		s[i] = (sin(TAU * 110.0 * t) * 0.8 + (rng.randf() - 0.5) * 0.3) * exp(-t * 30.0)
	return Synth.wav(s)


## A grenade coming down on the ground: half a kilo of steel, a dull knock
## with a short ring in it.
static func grenade_bounce(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.16 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / Synth.RATE
		var knock := sin(TAU * 185.0 * t) * exp(-t * 55.0) * 0.8
		var ring := (sin(TAU * 2140.0 * t) * 0.16 + sin(TAU * 3370.0 * t) * 0.09) * exp(-t * 70.0)
		var grit := (rng.randf() - 0.5) * 0.35 * exp(-t * 120.0)
		s[i] = (knock + ring + grit) * minf(t * 3000.0, 1.0)
	return Synth.wav(s)


## The safety lever springing off as a grenade leaves the hand: a light
## metallic ping.
static func spoon(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.14 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / Synth.RATE
		s[i] = (sin(TAU * 3120.0 * t) * 0.3 + sin(TAU * 4710.0 * t) * 0.18 + sin(TAU * 6890.0 * t) * 0.08) * exp(-t * 42.0) * minf(t * 4000.0, 1.0)
	return Synth.wav(s)


## A smoke grenade starting to burn: the fuze's pop, then the hiss of the
## smoke forced out of its vents, dying down as the cloud builds.
static func smoke_pop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(2.4 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * 0.35
		var pop := (sin(TAU * 240.0 * t) * 0.7 + white * 0.5) * exp(-t * 60.0)
		var hiss := (white - low) * 0.34 * minf(t * 14.0, 1.0) * exp(-t * 1.5) * (0.85 + 0.15 * sin(TAU * 9.0 * t))
		s[i] = pop + hiss
	return Synth.wav(s)


## A boot coming down on earth: the dull weight of the heel, the grit and
## grass crushed under the sole, and (`heavy` 1, landing from a jump) the
## whole man's weight and the rattle of his kit with it.
static func step(rng: RandomNumberGenerator, heavy: float) -> AudioStreamWAV:
	var n := int((0.16 + heavy * 0.2) * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var low := 0.0
	var f0 := rng.randf_range(70.0, 95.0) * (1.0 - heavy * 0.25)
	for i in n:
		var t := float(i) / Synth.RATE
		var white := rng.randf_range(-1.0, 1.0)
		low += (white - low) * 0.22
		var heel := sin(TAU * f0 * t) * exp(-t * (38.0 - heavy * 18.0)) * (0.7 + heavy * 0.3)
		# the crunch a few milliseconds after the heel, as the sole rolls
		var crunch := (white - low) * 0.42 * exp(-maxf(t - 0.012, 0.0) * 45.0) * minf(t * 400.0, 1.0)
		crunch *= 0.6 + 0.4 * absf(sin(TAU * 31.0 * t))
		var kit := 0.0
		if heavy > 0.0:
			kit = (sin(TAU * 2310.0 * t) * 0.08 + sin(TAU * 3470.0 * t) * 0.05) * exp(-maxf(t - 0.03, 0.0) * 30.0) * minf(maxf(t - 0.03, 0.0) * 800.0, 1.0)
		s[i] = (heel + crunch + kit) * minf(t * 2500.0, 1.0)
	return Synth.wav(Synth.normalize(s, -16.0 + heavy * 4.0))


## A rifle's magazine: pressed out of the well (a click and the slide of it
## coming free) or seated (a hard clack, then the bolt let go home).
static func mag(rng: RandomNumberGenerator, seat: bool) -> AudioStreamWAV:
	var n := int((0.32 if seat else 0.18) * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var hits := PackedFloat32Array([0.0, 0.09] if seat else [0.0])
	for i in n:
		var t := float(i) / Synth.RATE
		var v := 0.0
		for k in hits.size():
			var h: float = hits[k]
			if t < h:
				continue
			var u := t - h
			var hard := 1.0 if k == 0 else 1.4
			v += (sin(TAU * 1850.0 * hard * u) * 0.35 + sin(TAU * 620.0 * u) * 0.3 + rng.randf_range(-0.3, 0.3)) * exp(-u * 85.0)
		if not seat:
			# the magazine sliding out against the well
			v += rng.randf_range(-1.0, 1.0) * 0.08 * clampf((t - 0.02) * 20.0, 0.0, 1.0) * exp(-maxf(t - 0.04, 0.0) * 24.0)
		s[i] = v
	return Synth.wav(Synth.normalize(s, -18.0))


## A boot through a door: the crack of the lock giving, a deep boom from
## the panel, and the slam of it hitting the wall inside.
static func door_kick(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.5 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var crack := (rng.randf() - 0.5) * exp(-t * 90.0) * 1.1
		var boom := sin(TAU * 85.0 * t + sin(TAU * 31.0 * t)) * exp(-t * 16.0) * 0.9
		var t2 := t - 0.21
		var slam := 0.0
		if t2 > 0.0:
			lp += ((rng.randf() - 0.5) - lp) * 0.35
			slam = (sin(TAU * 140.0 * t2) * 0.6 + lp * 1.4) * exp(-t2 * 26.0) * 0.8
		s[i] = clampf(crack + boom + slam, -1.0, 1.0)
	return Synth.wav(s)


## Old hinges: a door pushed open.
static func creak(_rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.7 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var f := 420.0 + 160.0 * sin(TAU * 2.3 * t) + 60.0 * sin(TAU * 7.0 * t)
		ph += f / Synth.RATE
		var saw := fmod(ph, 1.0) * 2.0 - 1.0
		var env := sin(PI * clampf(t / 0.7, 0.0, 1.0)) * (0.7 + 0.3 * sin(TAU * 31.0 * t))
		s[i] = saw * env * 0.22
	return Synth.wav(s)


static func build_knock(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(0.1 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / Synth.RATE
		s[i] = (sin(TAU * 520.0 * t) * 0.5 + (rng.randf() - 0.5) * 0.4) * exp(-t * 55.0)
	return Synth.wav(s)


## Automatic cannon: a train of sharp reports `rate` per second (65 = the A-10's
## GAU-8, a tearing BRRRT; 30 = the gunship's 25 mm buzz).
static func burst_fire(rng: RandomNumberGenerator, dur: float, rate: float, bright: float, bass: float, hold: float) -> AudioStreamWAV:
	var n := int(dur * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	var echo := PackedFloat32Array()
	echo.resize(int(0.09 * Synth.RATE))
	var ei := 0
	var reflected := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var on := 1.0 if t < hold else exp(-(t - hold) * 9.0)
		var ph := fmod(t * rate, 1.0)
		var pulse := exp(-ph * 7.0)
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * bright
		lp2 += (lp - lp2) * 0.3
		var saw := (1.0 - ph * 2.0) * 0.4 * bass
		var v := (lp2 * 3.2 * (0.35 + pulse) + saw * pulse) * on * minf(1.0, t * 30.0)
		# a short slap-back off the ground
		reflected += (echo[ei] - reflected) * 0.22
		v += reflected * 0.64
		echo[ei] = v
		ei += 1
		if ei == echo.size():
			ei = 0
		s[i] = clampf(v * 0.8, -1.0, 1.0) * smoothstep(0.0, 0.07, float(n - 1 - i) / Synth.RATE)
	return Synth.wav(s)


## Four turboprops droning in a slow orbit (loops).
static func prop_loop(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(2.0 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.04
		var hum := sin(TAU * 72.0 * t) * 0.3 + sin(TAU * 74.5 * t) * 0.3 + sin(TAU * 144.0 * t) * 0.12 + sin(TAU * 216.0 * t) * 0.05
		var beat := 0.75 + 0.25 * sin(TAU * 2.5 * t)
		s[i] = (hum * beat + lp * 1.6) * 0.5
	return Synth.wav(s, true)


## A heavy shell coming in: a falling tearing whistle.
static func incoming(rng: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(2.0 * Synth.RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var f := 900.0 - t * 380.0
		ph += TAU * f / Synth.RATE
		var noise := rng.randf() * 2.0 - 1.0
		lp += (noise - lp) * 0.2
		var env := minf(1.0, t * 1.2) * (1.0 - exp(-(2.0 - t) * 25.0))
		s[i] = (sin(ph) * 0.22 + lp * 0.5) * env
	return Synth.wav(s)
