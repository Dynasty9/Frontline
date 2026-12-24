class_name Synth
extends RefCounted
## The sound synthesis's own tools: a buffer of samples into a WAV, a loop
## made seamless, a sound brought to a peak or a loudness. (Called on
## worker threads: typed values only, no whole-number / or %.)

const RATE := 22050


static func wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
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


## Makes a loop without a seam: `s` runs `fade` samples past the loop's end,
## and that overrun is faded into the start (equal power, for noise), so the
## end flows straight on into the beginning.
static func seamless(s: PackedFloat32Array, fade: int) -> PackedFloat32Array:
	var n := s.size() - fade
	for i in fade:
		var k := float(i) / fade
		s[i] = s[i] * sqrt(k) + s[n + i] * sqrt(1.0 - k)
	s.resize(n)
	return s


## Scales `s` to an RMS level (dBFS), so how loud a loop plays is set by its
## player's volume, not by how the synthesis happened to come out.
## Scales a sound so its loudest sample is `top`: for a crack or a thump, whose
## level is all in its first instant, where matching the average would clip it.
static func peak(s: PackedFloat32Array, top: float) -> PackedFloat32Array:
	var m := 0.0
	for x in s:
		m = maxf(m, absf(x))
	var k := top / maxf(1e-6, m)
	for i in s.size():
		s[i] *= k
	return s


static func normalize(s: PackedFloat32Array, rms_db: float) -> PackedFloat32Array:
	var sum := 0.0
	for x in s:
		sum += x * x
	var k := db_to_linear(rms_db) / maxf(1e-6, sqrt(sum / maxf(1.0, s.size())))
	for i in s.size():
		s[i] *= k
	return s
