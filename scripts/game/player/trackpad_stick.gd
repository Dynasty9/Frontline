class_name TrackpadStick
extends RefCounted
## A trackpad as a vehicle's or a man's controls, for a Mac played with no
## keyboard (Settings > Trackpad tools): two fingers slid up the pad open the
## throttle and it stays open, like a ship's telegraph or a car's cruise
## control, until they slide back down through the stop; slid sideways they
## steer (or sidestep), and that comes back to the middle as soon as the
## fingers rest, as a wheel does when it's let go. A pinch magnifies the
## sight; a hard pinch in, the fingers drawn together, brings up what the
## other keys do as buttons, the way back to the map first (HudHandActions).

## Throttle and steering for a unit of scroll (macOS gives a few units for a
## short flick, a few dozen for a long slide).
const PER_UNIT := 0.035
## Below this the throttle, left alone, is taken as the stop.
const DEAD := 0.12
## How long the fingers may rest before the steering comes back.
const REST := 0.12
## A pinch this far in (the fingers' spread shrunk to this share) in one go
## brings up the actions.
const TOGETHER_AT := 0.55
## How much pinch makes one step of the sight's magnification.
const ZOOM_STEP := 0.18
## What `pinch` returns for that.
const TOGETHER := 1000

var throttle := 0.0  # -1 (full astern) to 1 (full ahead): held
var steer := 0.0  # -1 (left) to 1 (right): springs back
var _rest := 0.0  # seconds since the last slide
var _pinch := 0.0  # the pinch so far, as a log of the spread
var _pinch_rest := 0.0
var _zoomed := 0.0  # how much of `_pinch` has gone into zoom steps


## Two fingers slid: `delta` as the engine gives it, the way the view would
## scroll (so with macOS's "natural" scrolling the fingers moved against it).
func slide(delta: Vector2) -> void:
	throttle = clampf(throttle + delta.y * PER_UNIT, -1.0, 1.0)
	steer = clampf(steer - delta.x * PER_UNIT * 1.5, -1.0, 1.0)
	_rest = 0.0


## A pinch, as the engine's factor (above 1 spread, below 1 drawn in). Returns
## the steps of magnification it makes (positive: in), or `TOGETHER` when the
## fingers have come together hard enough for the actions.
func pinch(factor: float) -> int:
	if factor <= 0.0:
		return 0
	_pinch += log(factor)
	_pinch_rest = 0.0
	if _pinch <= log(TOGETHER_AT):
		reset()
		return TOGETHER
	var steps := int((_pinch - _zoomed) / ZOOM_STEP)
	_zoomed += steps * ZOOM_STEP
	return steps


## Whether a pinch is under way.
func pinching() -> bool:
	return _pinch != 0.0


## Time passing: the steering comes back once the fingers rest, a throttle
## left near the stop settles on it, and a pinch that's ended is forgotten.
func tick(dt: float) -> void:
	_rest += dt
	if _rest > REST:
		steer = move_toward(steer, 0.0, dt * 4.0)
		if absf(throttle) < DEAD:
			throttle = 0.0
	_pinch_rest += dt
	if _pinch_rest > 0.35:
		_pinch = 0.0
		_zoomed = 0.0


func reset() -> void:
	throttle = 0.0
	steer = 0.0
	_pinch = 0.0
	_zoomed = 0.0


## Whether the trackpad drives (the setting).
static func on() -> bool:
	return bool(Settings.get_v("trackpad_tools"))
