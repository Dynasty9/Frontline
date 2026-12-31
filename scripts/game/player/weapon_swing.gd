class_name WeaponSwing
## How the weapon in his hands moves with the rest of him: swung hard across
## him by his shoulders as he sprints, canted as it comes up to his eye and
## seated in his shoulder there, hauled along a reach at a time as he crawls,
## and leaned over on its side as he goes down onto his hip in a slide.
##
## Each gives how far that puts the weapon off where he holds it, [where (m),
## turn (rad)], for CommanderHands.pose to add up. A foot comes down each time
## his stride's phase `step` passes a multiple of PI, left and right in turn.

## A sprint: how far his shoulders throw it from side to side, down onto each
## foot and up between, and the turn that goes with it. The turns come a moment
## after the throw: the weapon trails his hands.
const RUN_ACROSS := 0.052
const RUN_DOWN := 0.028
const RUN_FORE := 0.014
const RUN_TURN := Vector3(0.07, 0.12, 0.15)

## Coming up to his eye: it swings in low and canted, and rolls upright as the
## sights arrive.
const UP_AT := Vector3(0.008, -0.022, 0.018)
const UP_TURN := Vector3(0.055, 0.03, -0.15)

## Crawling: how he drags it, laid over by his forearms, and what each reach
## of an elbow adds.
const CRAWL := [Vector3(-0.03, -0.035, 0.03), Vector3(0.1, 0.32, 0.42)]
const REACH_AT := Vector3(0.035, 0.02, -0.05)
const REACH_TURN := Vector3(0.05, 0.1, 0.13)

## On his hip in a slide: leaned over to the left and drawn in to him, shaking
## over the ground.
const SLIDE := [Vector3(-0.045, 0.012, 0.03), Vector3(0.03, 0.1, 0.36)]
const SHAKE := 0.0035


static func run(step: float, much: float) -> Array[Vector3]:
	var down := cos(2.0 * (step - 0.35))
	var at := Vector3(sin(step) * RUN_ACROSS, -down * RUN_DOWN, cos(2.0 * step) * RUN_FORE)
	var turn := Vector3(-cos(2.0 * (step - 0.75)) * RUN_TURN.x, -sin(step - 0.3) * RUN_TURN.y, -sin(step - 0.55) * RUN_TURN.z)
	return [at * much, turn * much]


## `aim`: 0 at the hip to 1 at his eye.
static func shouldered(aim: float) -> Array[Vector3]:
	var on_the_way := sin(PI * clampf(aim, 0.0, 1.0))
	return [UP_AT * on_the_way, UP_TURN * on_the_way]


static func crawl(step: float, much: float) -> Array[Vector3]:
	# (a reach is quick and the haul after it slow, so the wave leans)
	var s := sin(step + 0.4 * sin(step))
	var at: Vector3 = CRAWL[0] + Vector3(s * REACH_AT.x, absf(s) * REACH_AT.y, s * REACH_AT.z)
	var turn: Vector3 = CRAWL[1] + Vector3(absf(s) * REACH_TURN.x, s * REACH_TURN.y, s * REACH_TURN.z)
	return [at * much, turn * much]


## `clock`: any clock that runs (s); the shake is made of it.
static func slide(clock: float, much: float) -> Array[Vector3]:
	var shake := Vector3(sin(clock * 61.0), sin(clock * 83.0 + 1.0), 0.0) * SHAKE
	return [(SLIDE[0] + shake) * much, (SLIDE[1] + Vector3(shake.y, 0.0, shake.x) * 3.0) * much]
