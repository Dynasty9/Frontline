class_name SoldierTemperament
extends RefCounted
## How who a man is (Personality) plays out in the fight: what a kill or a
## friend lost does to him, how the first quiet after a fight hardens or breaks
## him, a nervous man's hesitation under fire, and the things a bored man with
## a rifle does that the manual says he mustn't. Everything he says or does off
## his own random numbers (Soldier.vrand), never the battle's. His state for it
## (strain, temper, buddy_id...) lives on the Soldier.

static var _debug_incidents := OS.has_environment("FL_DEBUG_INCIDENTS")  # (to see them) far more often


## Bored men with rifles do things the manual says they mustn't. A man whose
## training hasn't stuck lets a round go by accident; a hunter takes a shot at
## game he could eat, a cold one at whatever moves, a reckless one for the fun
## of it. A disciplined man does neither. Off his own random numbers, never
## the battle's.
static func incident(s: Soldier) -> void:
	if s.pers == Personality.NONE or s.riding != null or s.ctl_peer != 0 or s.wdef.is_empty() or s.mag <= 1 or s.disc > 0.45:
		return
	var ti := 1 if s.team == 1 else 0
	var last: float = s.world.last_incident[ti]  # one every few minutes at most
	var roll := s.vrand() & 0x3FF
	if _debug_incidents:
		roll >>= 4
		last = -999.0
	if s.disc < -0.35 and roll < 4 and s.world.time - last > 300.0:
		s.world.last_incident[ti] = s.world.time
		negligent_discharge(s)
		return
	var chance := 0
	if s.temper == Personality.COLD:
		chance = 40
	elif Personality.hunter(s.bg, s.heart, s.disc):
		chance = 25
	elif s.temper == Personality.RECKLESS:
		chance = 12
	if roll >= chance or s.world.time - last < 150.0:
		return
	s.world.last_incident[ti] = s.world.time
	# what he shoots at is each player's own wildlife round him (it's only
	# drawn, never simulated): their game finds it, or he holds his fire
	s.mag -= 1
	s.last_shot_t = s.world.time
	var ld: Soldier = s.squad.leader if s.squad and is_instance_valid(s.squad.leader) and not s.squad.leader.gone else null
	var rebuker := ld.eid if ld != null and ld != s and ld.life == Soldier.Life.ALIVE and ld.disc > -0.2 else -1
	s.world.fx_event([Fx.QUARRY, s.eid, s.vrand(), rebuker])
	s.world.remember(s.team, Personality.M_QUARRY, s)
	s.world.stat("quarry_shot")


## A round let go by accident, into the dirt at his feet: a scare, a shout,
## and a sergeant's opinion of him.
static func negligent_discharge(s: Soldier) -> void:
	s.mag -= 1
	s.last_shot_t = s.world.time
	var fwd := Defs.dir_of(s.rotation.y)
	var at := s.position + fwd * 1.7
	at.y = s.world.ground_y(at)
	s.world.fx_event([Fx.SHOT, s.position + Vector3(0, 1.05, 0) + fwd * 0.5, at, Fx.HIT_DIRT, String(s.wdef.get("snd", "rifle")), s.eid])
	s.say(String(Personality.ND_LINES[Personality.below(s.vrand(), Personality.ND_LINES.size())]), true)
	var ld: Soldier = s.squad.leader if s.squad and is_instance_valid(s.squad.leader) and not s.squad.leader.gone else null
	if ld != null and ld != s and ld.life == Soldier.Life.ALIVE:
		ld.say(String(Personality.ND_REBUKES[Personality.below(s.vrand(), Personality.ND_REBUKES.size())]), true)
	s.world.remember(s.team, Personality.M_ND, s)
	s.world.stat("negligent_discharge")


## He put a man down. His first lands hard on anyone but a career soldier or
## a cold one: a word, and it stays with him.
static func on_kill(s: Soldier) -> void:
	s.kills += 1
	if s.pers == Personality.NONE:
		return
	if s.kills == 1 and s.bg != Personality.CAREER and s.temper != Personality.COLD:
		s.strain = minf(1.0, s.strain + 0.08 + 0.15 * maxf(s.heart, 0.0))
		s.remark(Personality.FIRST_KILL, [], true)
		s.world.emote(s, Personality.MOOD_SHAKEN)
		s.world.remember(s.team, Personality.M_FIRST_KILL, s)
		s.world.stat("first_kill")
		return
	var odds := 70 if s.temper == Personality.COLD or s.temper == Personality.RECKLESS else 35
	if (s.vrand() & 0xFF) < odds:
		s.remark(Personality.KILL)


## A friend killed beside him: it weighs on every man there but a cold one,
## the more the more he cares; the first to speak says so.
static func on_buddy_killed(s: Soldier, dead: Soldier, spoken: bool) -> bool:
	if s.pers == Personality.NONE:
		return false
	var friend := dead.eid == s.buddy_id
	if s.temper != Personality.COLD:
		s.strain = minf(1.0, s.strain + 0.06 + 0.12 * maxf(s.heart, 0.0) + (0.15 if friend else 0.0))
		s.lost_in_fight += 1
	if friend or (s.heart > 0.45 and s.mourn_id < 0 and (s.vrand() & 0xFF) < 90):
		s.mourn_id = dead.eid  # he'll go to him when it's quiet
	if friend:
		s.buddy_id = -1
		if s.temper != Personality.COLD:
			# his mate: he says so whoever spoke first
			s.say(Personality.named(String(Personality.FRIEND_LOST[Personality.below(s.vrand(), Personality.FRIEND_LOST.size())]), dead.sname), true)
			s.world.emote(s, Personality.MOOD_GRIEF)
			s.world.stat("friend_lost")
			return true
	if spoken:
		return false
	s.remark(Personality.BUDDY, [], true, dead.sname)
	if s.heart > 0.2:
		s.world.emote(s, Personality.MOOD_GRIEF)
	return true


## The first quiet after a fight he came through: it changes a man. Come
## through it in one piece and he's steadier for it, and a little more of a
## soldier; lose friends beside him and come out of it worn to the bone, and
## something gives. His temper is read again off what he's become.
static func after_fight(s: Soldier) -> void:
	s._fought = false
	s.fights += 1
	if s.pers == Personality.NONE:
		s.lost_in_fight = 0
		return
	var was := s.temper
	if s.lost_in_fight > 0 and s.strain > 0.45 and s.heart > -0.45:
		s.nerve = maxf(-1.0, s.nerve - 0.08 - 0.04 * s.lost_in_fight)
	elif s.strain < 0.5:
		s.nerve = minf(1.0, s.nerve + 0.07 * (1.0 - s.nerve))
		s.disc = minf(1.0, s.disc + 0.03 * (1.0 - s.disc))
	s.lost_in_fight = 0
	s.pers = Personality.pack(s.bg, s.nerve, s.drive, s.heart, s.disc)
	s.nerve = Personality.axis(s.pers, 0)
	s.disc = Personality.axis(s.pers, 3)
	s.temper = Personality.temper_of(s.nerve, s.drive, s.heart, s.disc)
	s.world.push_props(s, {"pers": s.pers})
	if s.temper == was:
		return
	var steadier := s.temper == Personality.STEADY or s.temper == Personality.BRAVE
	var said: Array = Personality.HARDEN_LINES if steadier else Personality.BREAK_LINES
	s.say(String(said[Personality.below(s.vrand(), said.size())]), true)
	s.world.emote(s, Personality.MOOD_RESOLVE if steadier else Personality.MOOD_SHAKEN)
	s.world.remember(s.team, Personality.M_HARDENED if steadier else Personality.M_BROKE, s)
	s.world.stat("temper_hardened" if steadier else "temper_broke")


## A nervous man told to move out under heavy fire: half a beat before he
## goes, and you hear it. Not again for a while.
static func maybe_hesitate(s: Soldier) -> void:
	if s.pers == Personality.NONE or s.ctl_peer != 0 or s.life != Soldier.Life.ALIVE or s.suppression < 55.0 or s.world.time < s.hesit_next:
		return
	if s.temper != Personality.NERVOUS and s.nerve_now() > -0.35:
		return
	s.hesit_next = s.world.time + 20.0
	var r := s.vrand()
	s._hesit_t = 0.3 + 0.2 * float(r & 0xFF) / 255.0
	s.say(String(Personality.HESITATE_LINES[Personality.below(r >> 8, Personality.HESITATE_LINES.size())]), true)
	s.world.emote(s, Personality.MOOD_FEAR)
	s.world.stat("hesitate")
