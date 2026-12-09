class_name Veterancy
## A squad that has been through it gets better at it. Experience comes from
## what its men do (an enemy put down, a vehicle knocked out) and from every
## fight it comes through; at enough of it the squad earns a rank, shown as
## chevrons on its card and in the order of battle. Each rank: its men shoot a
## little straighter, take a little more fire before they're pinned, and its
## morale sits higher and drains slower. The rank is the squad's, as the
## experience is: a replacement learns from the men round him. Nothing here is
## random, so the battle plays the same from the same seed.

## Experience for each rank (1, 2, 3); a squad starts at 0.
const XP_AT: Array[float] = [0.0, 60.0, 160.0, 320.0]
const NAMES := ["Green", "Blooded", "Veteran", "Elite"]
const TOP := 3

const XP_DOWN := 8.0  # an enemy put down by one of its men
const XP_VEHICLE := 30.0  # a vehicle knocked out by one of its men
const XP_FIGHT := 12.0  # a firefight come through with men still standing

## What a rank is worth, per rank: accuracy, the suppression it takes to pin a
## man, its morale's resting level, and how fast that drains under fire.
const ACC := 0.05
const PIN := 4.0
const MORALE := 3.0
const DRAIN := 0.1

const RANK_UP_LINES := [
	["We're getting good at this.", "Not bad, boys. Not bad at all.", "Keep this up and they'll make us sergeants.", "That's how it's done."],
	["We're getting good at this.", "God is with us today.", "They'll sing about this.", "Again. We can do it again."],
]


static func rank_for(xp: float) -> int:
	var r := 0
	for i in range(1, TOP + 1):
		if xp >= XP_AT[i]:
			r = i
	return r


static func acc_mult(rank: int) -> float:
	return 1.0 + ACC * rank


static func pin_bonus(rank: int) -> float:
	return PIN * rank


static func morale_bonus(rank: int) -> float:
	return MORALE * rank


static func drain_mult(rank: int) -> float:
	return 1.0 - DRAIN * rank


## How far a squad is into its next rank, 0..1 (1 at the top).
static func progress(xp: float) -> float:
	var r := rank_for(xp)
	if r >= TOP:
		return 1.0
	return clampf((xp - XP_AT[r]) / (XP_AT[r + 1] - XP_AT[r]), 0.0, 1.0)


## (host) Experience for a squad; a new rank is told to its side.
static func gain(q: Squad, xp: float) -> void:
	if q == null or xp <= 0.0 or q.team < 0:
		return
	var was := q.vet
	q.vet_xp += xp
	q.vet = rank_for(q.vet_xp)
	if q.vet == was:
		return
	q.world.stat("vet_up_%d" % q.vet)
	q.world.send_msg(q.team, "info", "%s is now %s." % [q.display_name(), NAMES[q.vet]])
	var ld: Soldier = q.leader if q.leader != null and is_instance_valid(q.leader) and not q.leader.gone and q.leader.life == Soldier.Life.ALIVE else null
	if ld != null:
		var lines: Array = RANK_UP_LINES[1 if q.team == 1 else 0]
		ld.say(String(lines[(q.sid + q.vet) % lines.size()]), true)
