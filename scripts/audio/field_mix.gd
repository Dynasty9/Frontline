class_name FieldMix
extends RefCounted
## What the battle goes through on its way to the player's ears while he's on
## foot: the place he stands in, then the camera on his chest.
##
## The place: a room answers a shot at once and thickly, a street sends it back
## off the houses a moment later from the side they stand on, open ground hardly
## answers at all. One reverb and one echo do it for every sound together, set
## from what stands round him (`Surroundings`), and not one for each sound.
##
## The camera: its little microphone is set for a voice. A shot close by
## overloads it, its automatic gain shuts down, and what comes next (the echo,
## the brass, the birds) swells back up as the gain recovers. That swell is most
## of what makes real body camera footage sound the way it does.
##
## All of it is the engine's own effects on two buses, mixed on the audio
## thread, and switched off altogether when he isn't on foot.

## Sounds with a wall or a hill between them and him go through this bus.
const WALLS := &"Walls"
const WALLS_HZ := 850.0
const WALLS_DB := -5.0
## And a gun or a bang further off than this through this one: the crack of it is
## lost on the way, and what arrives is the thump and the country answering.
const DISTANCE := &"Distance"
const FAR_FROM := 110.0
const FAR_LOUD := 96.0  # (only what's loud enough to carry: Loudness.BASE)
const FAR_HZ := 2300.0
const SOUND_SPEED := 343.0

## How fast the place changes as he walks from one into another (1/s), and how
## fast an echo fades out before it may move (a moving echo would whine).
const EASE := 4.0
const ECHO_FADE := 5.0
const ECHO := 0.4  # an echo off a house across a street, of the sound itself

var roof := 0.0  # how much of the sky over him is covered (0 to 1), as it's heard now
var walls := 0.0  # how much of the way round him is closed in by buildings
var width := 40.0  # how far off those are, about (m)
var on := false
var mic := false

var _effects := -1
var _ambience := -1
var _first := 0  # where on each bus these effects start
var _first_amb := 0
var _echo := AudioEffectDelay.new()
var _reverb := AudioEffectReverb.new()
var _distance := -1
var _echo_k := [0.0, 0.0]  # left, right: how loud each echo is now
var _echo_m := [0.0, 0.0]  # and how far off the wall that sends it


## Puts the effects on the buses, all switched off (Sfx._setup_buses).
func fit() -> void:
	_effects = AudioServer.get_bus_index(&"Effects")
	_ambience = AudioServer.get_bus_index(&"Ambience")
	_first = AudioServer.get_bus_effect_count(_effects)
	_first_amb = AudioServer.get_bus_effect_count(_ambience)
	_echo.dry = 1.0
	_echo.feedback_active = false
	_echo.tap1_pan = -0.8
	_echo.tap2_pan = 0.8
	_echo.tap1_level_db = -60.0
	_echo.tap2_level_db = -60.0
	_reverb.dry = 1.0
	_reverb.spread = 1.0
	_reverb.hipass = 0.12
	_reverb.predelay_feedback = 0.0
	# the automatic gain: a moment late, so the crack of the shot gets through
	# before it clamps down, and slow to let go again
	var gain := AudioEffectCompressor.new()
	gain.threshold = -20.0
	gain.ratio = 2.8
	gain.attack_us = 10000.0
	gain.release_ms = 450.0
	gain.gain = 10.5
	# what got through overloads the capsule
	var overload := AudioEffectDistortion.new()
	overload.mode = AudioEffectDistortion.MODE_ATAN
	overload.drive = 0.25
	overload.keep_hf_hz = 12000.0
	overload.post_gain = 10.5
	# a small microphone behind a vest: little deep bass, a hard upper middle, no air
	var tone := AudioEffectEQ6.new()
	for band: Array in [[0, -8.0], [1, 0.0], [2, 1.5], [3, 0.0], [4, 3.0], [5, -9.0]]:
		tone.set_band_gain_db(int(band[0]), float(band[1]))
	for e: AudioEffect in [_echo, _reverb, gain, overload, tone]:
		AudioServer.add_bus_effect(_effects, e)
	# one microphone hears it all: the same shots push the wind and the birds down
	var swell := AudioEffectCompressor.new()
	swell.sidechain = &"Effects"
	swell.threshold = -30.0
	swell.ratio = 6.0
	swell.attack_us = 2000.0
	swell.release_ms = 900.0
	swell.gain = 4.0
	AudioServer.add_bus_effect(_ambience, swell)
	if AudioServer.get_bus_index(WALLS) < 0:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, WALLS)
		AudioServer.set_bus_send(i, &"Effects")
		AudioServer.set_bus_volume_db(i, WALLS_DB)
		var dull := AudioEffectLowPassFilter.new()
		dull.cutoff_hz = WALLS_HZ
		dull.resonance = 0.3
		dull.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(i, dull)
	_distance = AudioServer.get_bus_index(DISTANCE)
	if _distance < 0:
		_distance = AudioServer.bus_count
		AudioServer.add_bus(_distance)
		AudioServer.set_bus_name(_distance, DISTANCE)
		AudioServer.set_bus_send(_distance, &"Effects")
		var air := AudioEffectLowPassFilter.new()
		air.cutoff_hz = FAR_HZ
		air.resonance = 0.3
		air.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(_distance, air)
		var country := AudioEffectReverb.new()
		country.dry = 0.85
		country.wet = 0.35
		country.room_size = 0.9
		country.damping = 0.75
		country.predelay_msec = 110.0
		country.predelay_feedback = 0.0
		country.spread = 1.0
		AudioServer.add_bus_effect(_distance, country)
	_enable()


## On foot (`standing`) or not, and heard through the body camera or by ear.
func switch(standing: bool, camera: bool) -> void:
	camera = camera and standing
	if standing == on and camera == mic:
		return
	on = standing
	mic = camera
	_enable()


func _enable() -> void:
	AudioServer.set_bus_effect_enabled(_distance, 1, on)
	for i in 2:
		AudioServer.set_bus_effect_enabled(_effects, _first + i, on)
	for i in 3:
		AudioServer.set_bus_effect_enabled(_effects, _first + 2 + i, mic)
	AudioServer.set_bus_effect_enabled(_ambience, _first_amb, mic)


## The place he's in now: `roof_to` and `walls_to` 0 to 1, `width_to` how far
## the walls stand, `left` and `right` how far off the nearest house on each
## side is (INF: none). Eased in over `dt`; `at_once` for a man who has just
## got there.
func place(roof_to: float, walls_to: float, width_to: float, left: float, right: float, dt: float, at_once := false) -> void:
	var k := 1.0 if at_once else 1.0 - exp(-EASE * dt)
	roof = lerpf(roof, roof_to, k)
	walls = lerpf(walls, walls_to, k)
	width = lerpf(width, width_to, k)
	var room := roof * walls
	var street := (1.0 - roof) * walls
	var open := 1.0 - room - street
	_reverb.wet = 0.05 * open + 0.34 * room + 0.2 * street
	_reverb.room_size = 0.8 * open + clampf(0.28 + width * 0.05, 0.3, 0.85) * room + clampf(0.55 + width * 0.01, 0.6, 0.85) * street
	_reverb.damping = 0.85 * open + 0.35 * room + 0.5 * street
	_reverb.predelay_msec = clampf(2000.0 * width / SOUND_SPEED, 6.0, 140.0)
	_echo.tap1_level_db = _side(0, left, dt, at_once)
	_echo.tap2_level_db = _side(1, right, dt, at_once)


## One side's echo, as its level in dB. The wall it comes off changes as he
## walks: the old echo fades out before the new one comes in.
func _side(i: int, far: float, dt: float, at_once: bool) -> float:
	var want := echo_level(far) * (1.0 - roof)
	var moved := far != INF and absf(far - float(_echo_m[i])) > maxf(1.5, float(_echo_m[i]) * 0.12)
	var k: float = _echo_k[i]
	if moved and (k <= 0.001 or at_once):
		_echo_m[i] = far
		var late := clampf(2000.0 * far / SOUND_SPEED, 1.0, 1500.0)
		if i == 0:
			_echo.tap1_delay_ms = late
		else:
			_echo.tap2_delay_ms = late
		moved = false
	k = want if at_once else move_toward(k, 0.0 if moved else want, ECHO_FADE * ECHO * dt)
	_echo_k[i] = k
	return linear_to_db(maxf(k, 0.001))


## How loud the echo off a wall `far` metres away is, of the sound itself. Too
## near and it's part of the sound; further off it has spread out on its way.
static func echo_level(far: float) -> float:
	if far == INF:
		return 0.0
	return ECHO * smoothstep(4.0, 9.0, far) * minf(1.0, 14.0 / far)
