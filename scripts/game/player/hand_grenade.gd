class_name HandGrenade
extends RefCounted
## A grenade in a player's hand, from the pouch to the throw. One press has him
## get it out and pull the pin; the lever flies and the fuze burns from then on.
## Let go by then, he throws it at once; held, he keeps it back for as long as his
## player dares, and if that's too long it goes off in his hand.
##
## The host keeps one for each soldier in a player's hands and throws by it; his
## player's own computer runs another, a moment ahead, for what his hands show.

enum Step { NONE, PIN, HELD, ARM, AFTER }

const PIN := 0.58  # got out, and the pin drawn (s)
const ARM := 0.3  # his arm back and over: it leaves his hand as this ends
const AFTER := 0.32  # and his arm coming down
const FUZE := 3.8  # from the lever flying to the burst
const WAIT := 0.2  # before he reaches for the next

const SPEED := 19.5  # how fast it leaves his hand along the line of his look (m/s)
const LOFT := 4.2  # and up, besides

var step := Step.NONE
var t := 0.0  # how long he's been at this step (s)
var burnt := 0.0  # how much of the fuze has gone (s)
var _down := false  # the key was down last time
var _wait := 0.0


func busy() -> bool:
	return step != Step.NONE


## The pin's out: it's going off, wherever it is.
func live() -> bool:
	return step == Step.HELD or step == Step.ARM


## The key as it is now: does he start on a grenade? Only a fresh press counts,
## and only if he `may`.
func asked(down: bool, may: bool) -> bool:
	var pressed := down and not _down
	_down = down
	if not pressed or not may or busy() or _wait > 0.0:
		return false
	begin()
	return true


func begin() -> void:
	step = Step.PIN
	t = 0.0
	burnt = 0.0


func drop() -> void:
	step = Step.NONE
	t = 0.0
	burnt = 0.0


## `dt` on, his player's key still `down` or not. True the moment it's out of
## his hand, thrown or (`burnt` is the whole fuze) gone off in it.
func run(dt: float, down: bool) -> bool:
	_wait = maxf(0.0, _wait - dt)
	if step == Step.NONE:
		return false
	t += dt
	if live():
		burnt += dt
	match step:
		Step.PIN:
			if t >= PIN:
				burnt = t - PIN
				_on(Step.HELD if down else Step.ARM, PIN)
		Step.HELD:
			if burnt >= FUZE:
				burnt = FUZE
				drop_spent()
				return true
			if not down:
				_on(Step.ARM, t)
		Step.ARM:
			if t >= ARM:
				_on(Step.AFTER, ARM)
				return true
		Step.AFTER:
			if t >= AFTER:
				step = Step.NONE
				t = 0.0
				_wait = WAIT
	return false


## It went off in his hand: nothing left to throw.
func drop_spent() -> void:
	step = Step.NONE
	t = 0.0
	_wait = WAIT


func _on(to: Step, after: float) -> void:
	step = to
	t -= after


## How it leaves him, looking along `dir`.
static func thrown(dir: Vector3) -> Vector3:
	return dir * SPEED + Vector3.UP * LOFT


## (host) A tick of it in his soldier's hands. True while it has them full.
static func tick(s: Soldier, inp: PilotInput, dt: float) -> bool:
	var down := inp.has(PilotInput.SMOKE)
	if s.ctl_frag == null:
		if not down:
			return false
		s.ctl_frag = HandGrenade.new()
	var it := s.ctl_frag
	if it.asked(down, s.frags > 0 and s.gun_override.is_empty() and (s.ctl_strike == null or not s.ctl_strike.busy())):
		# (whatever he was doing to his weapon he'll begin again)
		s.reload_t = 0.0
		s.load_step = ShellLoad.Step.NONE
		s.ctl_news = true
	if it.run(dt, down):
		_leaves(s, inp, it)
	return it.busy()


static func _leaves(s: Soldier, inp: PilotInput, it: HandGrenade) -> void:
	var world := s.world
	var dir := CommanderBody.aim_dir(inp)
	var left := FUZE - it.burnt
	s.frags -= 1
	s.ctl_news = true
	# (from in front of his eyes, but never through the wall he's up against)
	var from := CommanderBody.eye(s)
	var out := from + dir * 0.45
	var met: Dictionary = world.combat.ray(from, out + dir * 0.1)
	if not met.is_empty() or left <= 0.0:
		out = from
	world.spawn("projectile", {"ptype": ProjectileKind.FRAG, "team": s.team, "pos": out, "vel": thrown(dir) if left > 0.0 else Vector3.ZERO, "thrower": s.eid, "fuse": maxf(left, 0.0)})
	world.stat("commander_frag" if left > 0.0 else "commander_frag_kept")
