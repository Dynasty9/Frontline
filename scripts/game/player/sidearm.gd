class_name Sidearm
extends RefCounted
## The pistol every player's soldier has on his hip besides what he picked in
## the barracks. His player's hands say which of the two he wants out
## (`PilotInput.SIDEARM`, held for as long as it's the pistol) and the host has
## him change over: whichever is out is his weapon as any other is
## (`Soldier.wdef`, `mag`, `reserve`), the other's rounds kept by till it's his
## turn again.

const KEY := "sidearm"  # (Defs.WEAPONS)
## How long it takes him to put the one away and have the other up (s): a pistol
## comes out quicker than a rifle comes round.
const PUT_BY := 0.18
const DRAW := 0.3
const SHOULDER := 0.42
## A pull of the trigger is kept this long if it comes before the last round's
## slide is home: every press is a shot (s).
const PULL_KEPT := 0.14


## Before he can fire what he's just taken in hand.
static func takes(out: bool) -> float:
	return PUT_BY + (DRAW if out else SHOULDER)


## (host) Has him change to his pistol, or back, if that isn't what he has in hand.
static func wanted(s: Soldier, out: bool) -> void:
	if s.side_out == out or s.wdef.is_empty() or s.gun_override.size() > 0:
		return
	s.reload_t = 0.0
	s.load_step = ShellLoad.Step.NONE
	put(s, out)
	s.fire_t = maxf(s.fire_t, takes(out))
	s.ctl_ads = 0.0
	s.ctl_pull_t = 0.0
	s.ctl_news = true
	s.world.push_props(s, {"side": out})
	s.world.stat("commander_sidearm" if out else "commander_rifle")


## The pistol in his hand or not, and the rounds of each where they belong.
static func put(s: Soldier, out: bool) -> void:
	if s.side_out == out:
		return
	var now := Vector2i(s.mag, s.reserve)
	s.side_out = out
	s.wdef = Defs.WEAPONS[KEY] if out else s.own_weapon()
	s.mag = s.side_rounds.x
	s.reserve = s.side_rounds.y
	s.side_rounds = now
	# (a host that is also someone's own game is sent nothing: what's seen of him changes here)
	if s.model != null:
		s.model.draw_sidearm(out)


## (host) His pistol out of his hand, if that's where it is: he's been given his own weapon back.
static func put_by(s: Soldier) -> void:
	if s.side_out:
		put(s, false)
		s.world.push_props(s, {"side": false})


## What he's born with in it.
static func loaded() -> Vector2i:
	var w: Dictionary = Defs.WEAPONS[KEY]
	return Vector2i(int(w.mag), int(w.ammo) - int(w.mag))
