class_name ShellLoad
extends RefCounted
## Loading a gun fed by a tube, one shell at a time (the shotgun), as the host
## works it (Soldier._finish_reload) and as the player's own hands show it
## (CommanderHands), so the two go through the same steps in the same time.
##
## Empty, its action is standing open: the first shell is dropped straight in
## through the port and the slide slammed home on it (PORT). Then the gun is
## rolled over (RAISE), shells are thumbed up into the tube till it's full or he
## stops (SHELL, once each), and it comes back to his shoulder (LOWER). He can
## stop after any shell and shoot with what's in it.

enum Step { NONE, PORT, RAISE, SHELL, LOWER }

const TIME := {Step.NONE: 0.0, Step.PORT: 1.3, Step.RAISE: 0.34, Step.SHELL: 0.56, Step.LOWER: 0.34}
## The last shot's empty has to be out before there's a port to drop one in (s).
const AFTER_SHOT := 0.42
## His own computer goes on by itself between the host's words; if the two
## disagree for this long, the host is right (s).
const DISAGREE := 0.35

var step := Step.NONE
var u := 0.0  # how far through it (0 to 1)
var _apart := 0.0


static func first(loaded: int) -> Step:
	return Step.PORT if loaded <= 0 else Step.RAISE


## Does this step put a shell in?
static func adds(now: Step) -> bool:
	return now == Step.PORT or now == Step.SHELL


## What follows `now`, with `loaded` of `full` in it and `spare` in his
## pouches once it's done; `stop`: he'd rather shoot.
static func next(now: Step, loaded: int, full: int, spare: int, stop: bool) -> Step:
	var more := loaded < full and spare > 0 and not stop
	match now:
		Step.PORT:
			return Step.RAISE if more else Step.NONE
		Step.RAISE:
			return Step.SHELL if more else Step.LOWER
		Step.SHELL:
			return Step.SHELL if more else Step.LOWER
	return Step.NONE


## This frame on the player's own computer: `told` and `told_u` are the host's
## last word of it, the rest as `next` takes it.
func follow(dt: float, told: Step, told_u: float, loaded: int, full: int, spare: int, stop: bool) -> void:
	if step == Step.NONE:
		step = told
		u = told_u
		_apart = 0.0
		return
	u += dt / float(TIME[step])
	if told == step and absf(told_u - u) < 0.4:
		u += (told_u - u) * minf(dt * 5.0, 1.0)
		_apart = 0.0
	else:
		_apart += dt
		if _apart > DISAGREE:
			step = told
			u = told_u
			_apart = 0.0
			return
	if u >= 1.0:
		var was := step
		if told == was and told_u > 0.4:
			step = next(was, loaded + (1 if adds(was) else 0), full, spare - (1 if adds(was) else 0), stop)
		elif told != was:
			step = told  # (the host is on to the next already)
		u = 0.0 if step == Step.NONE else (u - 1.0) * float(TIME[was]) / float(TIME[step])
