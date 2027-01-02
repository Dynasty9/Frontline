class_name SynthUnderFire
extends RefCounted
## What a man under fire hears of it, made here: rounds going past his head,
## what they throw up coming down on him, one striking him, and his own heart
## and breath (Sfx.pass_by, UnderFire). (Called on worker threads: typed values
## only, no whole-number / or %: see Sfx._make.)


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
