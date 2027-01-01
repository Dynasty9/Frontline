class_name ButtStroke
extends RefCounted
## A blow with whatever he's carrying at a man within arm's reach: a rifle hauled
## back and its butt swung round into him, a pistol's grip hammered at him. One
## press, one blow; his weapon is no use for anything else till it's back.
##
## The host keeps one for each soldier in a player's hands and strikes by it;
## his player's own computer runs another, a moment ahead, for what he sees.

const LANDS := 0.2  # from the press to the blow (s)
const LASTS := 0.62  # and to having his weapon ready again

const EASE := RifleReload.EASE
const BLOW := RifleReload.BLOW
const AWAY := RifleReload.AWAY

## The rifle, off where he holds it at the hip: [when (s), how far it's moved,
## how it's turned (pitch, yaw, roll), how it gets there].
const RIFLE := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.1, Vector3(0.03, 0.07, 0.13), Vector3(0.42, 0.4, -0.3), AWAY],
	[LANDS, Vector3(-0.22, 0.155, -0.165), Vector3(0.32, 1.45, -0.28), BLOW],
	[0.25, Vector3(-0.245, 0.145, -0.155), Vector3(0.28, 1.47, -0.32), AWAY],
	[0.38, Vector3(-0.15, 0.08, -0.13), Vector3(0.36, 0.95, -0.28), EASE],
	[0.54, Vector3(0.0, 0.01, 0.01), Vector3(0.03, -0.02, 0.02), EASE],
	[LASTS, Vector3.ZERO, Vector3.ZERO, EASE],
]
const PISTOL := [
	[0.0, Vector3.ZERO, Vector3.ZERO, EASE],
	[0.1, Vector3(0.12, 0.13, 0.09), Vector3(0.95, -0.35, -0.6), AWAY],
	[LANDS, Vector3(-0.08, 0.12, -0.02), Vector3(0.25, 0.55, 0.62), BLOW],
	[0.25, Vector3(-0.11, 0.095, -0.02), Vector3(0.12, 0.62, 0.72), AWAY],
	[0.38, Vector3(-0.09, -0.03, -0.06), Vector3(0.05, 0.4, 0.4), EASE],
	[0.54, Vector3(0.0, -0.004, 0.0), Vector3(0.02, 0.0, 0.0), EASE],
	[LASTS, Vector3.ZERO, Vector3.ZERO, EASE],
]

var t := -1.0  # how long since the press (s; -1: he isn't at it)
var _down := false  # the key was down last time


func busy() -> bool:
	return t >= 0.0


## The key as it is now: does he strike? Only a fresh press counts, and only if
## he `may`.
func asked(down: bool, may: bool) -> bool:
	var pressed := down and not _down
	_down = down
	if not pressed or not may or busy():
		return false
	t = 0.0
	return true


func drop() -> void:
	t = -1.0


## `dt` on. True the moment the blow lands.
func run(dt: float) -> bool:
	if t < 0.0:
		return false
	var was := t
	t += dt
	if t >= LASTS:
		t = -1.0
	return was < LANDS and (t >= LANDS or t < 0.0)


## How much of him is at it, for what else his hands were doing (0 to 1).
static func much(at: float) -> float:
	return 0.0 if at < 0.0 else smoothstep(0.0, 0.08, at) * (1.0 - smoothstep(0.4, LASTS, at))


## How the weapon is moved and turned for it, `at` seconds in (-1: he isn't).
static func turn(at: float, pistol: bool) -> Array:
	if at < 0.0:
		return [Vector3.ZERO, Vector3.ZERO]
	var way: Array = PISTOL if pistol else RIFLE
	var i := RifleReload.step_of(way, at)
	var u := RifleReload.along(way, i, at)
	return [(way[i - 1][1] as Vector3).lerp(way[i][1], u), (way[i - 1][2] as Vector3).lerp(way[i][2], u)]


## (host) A tick of it in his soldier's hands, if they're `free` for it. True
## while it has them full.
static func tick(s: Soldier, inp: PilotInput, dt: float, free: bool) -> bool:
	var down := inp.has(PilotInput.MELEE)
	if s.ctl_strike == null:
		if not down:
			return false
		s.ctl_strike = ButtStroke.new()
	var it := s.ctl_strike
	if it.asked(down, free and not s.cur_weapon().is_empty()):
		# (whatever he was doing to his weapon he'll begin again)
		s.reload_t = 0.0
		s.load_step = ShellLoad.Step.NONE
		s.ctl_news = true
		s.world.stat("commander_melee")
	if it.run(dt):
		# whoever's in front of him as it lands: the air, if there's no one
		s.world.combat.melee_hit(s, CommanderBody.melee_mark(s.position, inp.aim_yaw, s.team, s.world.soldiers_near(s.position, CommanderBody.MELEE_REACH + 0.5)))
	return it.busy()
