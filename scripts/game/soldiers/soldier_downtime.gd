class_name SoldierDowntime
extends RefCounted
## What a man does with a quiet moment (Soldier.sim calls tick every tick):
## when nothing has happened for a while he smokes, sits, stretches, checks his
## kit or chats and ribs a mate; and his small errands of the quiet - going to
## a friend killed beside him, feeding a village dog, a medic patching up a
## wounded enemy - run here as his task. Anything at all (an order, a shot, an
## enemy seen) and it's over. His state for it (calm_t, idle_act, chat_with...)
## lives on the Soldier, where his view and other men read it.


## Downtime chatter: each exchange alternates speakers; %s is the other man's name.
const BANTER := [[
	["%s, you snore like a diesel generator.", "Better than your singing in the shower."],
	["Who made this coffee? It's mud.", "That IS mud. Coffee ran out Tuesday."],
	["Two more weeks and I'm home.", "You said that two months ago, %s."],
	["Nice shooting yesterday, %s. You almost hit the ground.", "At least I hit something. You hit the sergeant's truck."],
	["Bet you a ration bar it rains tonight.", "You already owe me six ration bars."],
	["Hey %s, new haircut?", "It's called a helmet, genius."],
	["Remind me why I signed up?", "The free travel and the fancy hats."],
	["You hear that?", "...No.", "Exactly. Too quiet."],
	["%s, you've been chewing that gum for three days.", "It's for luck. Hasn't failed me yet."],
	["I could murder a cheeseburger right now.", "Keep dreaming. Beans again."],
	["Sarge says we move at dawn.", "Sarge says a lot of things."],
	["When this is over I'm sleeping for a week.", "When this is over you'll still be on watch, %s."],
	["Did you write your mom back?", "Did you write yours? She keeps writing to me."],
	["My boots have more holes than the enemy's plan.", "Your boots have more holes than your stories, %s."],
], [
	["%s, your aim is worse than your cooking.", "My cooking kept you alive all winter!"],
	["Who took my last cigarette?", "The wind, brother. The wind."],
	["When we win, I'm opening a tea shop.", "Who would buy your tea? It tastes like diesel."],
	["My cousin says the trucks come tonight.", "Your cousin said the war would be over last spring."],
	["%s, you run like a goat.", "A goat that's still alive."],
	["This rifle is older than my grandfather.", "And it still shoots straighter than you, %s."],
	["I miss my mother's bread.", "Everyone misses your mother's bread."],
	["They say the foreigners have hot showers.", "Then let's go and borrow one."],
	["Listen...", "What?", "Nothing. Good."],
	["Did you fix the radio, %s?", "I hit it. It works now."],
	["You've been cleaning that rifle all day.", "Unlike yours, I want it to fire."],
	["One day they'll write songs about us.", "Not with your singing, %s."],
]]


## A bored man's grumbles (when his own personality has none: Soldier.line).
const BORED := [["So quiet...", "I'm so bored.", "Wake me if something happens.", "Anyone got a deck of cards?", "My feet are killing me.",
		"How long have we been sitting here?", "I could eat a horse.", "Somebody say something.", "Is it always this slow?",
		"I'd kill for a coffee.", "Nothing. Still nothing.", "My socks are wet. Again."],
	["Too quiet.", "Wake me when they come.", "Anyone have tea?", "My back hurts.", "Still nothing.", "So cold today.",
		"When do we eat?", "Boring. Boring.", "Who has a cigarette?", "Nothing moves out there.", "I want to sleep."]]


## What he says to a dog [0] or a cat [1] as he feeds it.
const FEED_LINES := [
	["Here, boy. Easy.", "C'mere. You hungry?", "Here. Don't tell anyone.", "Sit. Good dog."],
	["Psst psst psst. Here, kitty.", "Here, cat. Go on.", "There you go, puss.", "Don't scratch me, I'm being nice."],
]


## When nothing has happened for a while men get bored: they chat and rib each
## other, smoke, sit down, stretch, check their kit. Anything at all - an order,
## a shot, an enemy seen - and it's over.
static func tick(s: Soldier, dt: float, moving: bool) -> void:
	var calm := not moving and not s._danger() and s._sector == Vector3.ZERO and s.reload_t <= 0.0 and s.world.time - s.last_shot_t > 12.0 and s.mounted == null and not s._target_valid(s.target)
	if not calm:
		s.calm_t = 0.0
		if s.idle_act != 0:
			end_idle(s)
		return
	s.calm_t += dt
	if s._fought and s.calm_t >= 20.0 and s.calm_t - dt < 20.0:
		SoldierTemperament.after_fight(s)
	if s.strain > 0.0:
		s.strain = maxf(0.0, s.strain - dt * 0.004)  # only quiet takes the fight out of a man
	if s.idle_act != 0:
		var partner_gone: bool = s.idle_act == Soldier.Act.IDLE_CHAT and (s.chat_with == null or not is_instance_valid(s.chat_with) or s.chat_with.gone or s.chat_with.chat_with != s or s.chat_with.life != Soldier.Life.ALIVE)
		if s.world.time > s.idle_until or partner_gone:
			end_idle(s)
			return
		s.act = s.idle_act
		s.posture = Soldier.Post.STAND
		if s.idle_act == Soldier.Act.IDLE_CHAT and s.chat_with != null:
			var to: Vector3 = Defs.flat(s.chat_with.position - s.position)
			if to.length() > 0.3:
				s._face(to.normalized(), dt, 4.0)
			banter_tick(s)
		return
	if s.calm_t < 12.0 or s.world.time < s.idle_next:
		return
	start_idle(s)


static func start_idle(s: Soldier) -> void:
	s.idle_next = s.world.time + s.world.rng.randf_range(6.0, 16.0)
	if s.mourn_id >= 0 and start_mourn(s):
		return
	if not s.mercy_done and start_aid(s):
		return
	var ti := 1 if s.team == 1 else 0
	if s.world.rng.randf() < 0.35 and s.world.time - float(s.world.last_chat[ti]) > 8.0:
		var mate := chat_mate(s)
		if mate:
			start_chat(s, mate)
			return
	var picks := [Soldier.Act.IDLE_SMOKE, Soldier.Act.IDLE_SIT, Soldier.Act.IDLE_STRETCH, Soldier.Act.IDLE_CHECK, Soldier.Act.IDLE_LOOK, Soldier.Act.IDLE_LOOK]
	s.idle_act = picks[s.world.rng.randi() % picks.size()]
	var dur := {Soldier.Act.IDLE_SMOKE: 16.0, Soldier.Act.IDLE_SIT: 24.0, Soldier.Act.IDLE_STRETCH: 3.2, Soldier.Act.IDLE_CHECK: 5.0, Soldier.Act.IDLE_LOOK: 6.0}
	s.idle_until = s.world.time + float(dur[s.idle_act]) * s.world.rng.randf_range(0.8, 1.3)
	if s.world.rng.randf() < 0.22:
		s.say(s.line(Personality.BORED, BORED[1 if s.team == 1 else 0]))
	SoldierTemperament.incident(s)


## In the first real quiet he goes to a friend killed beside him, kneels a
## moment and says goodbye. Anything at all (an order, a shot) and he's back
## to it.
static func start_mourn(s: Soldier) -> bool:
	var body := s.world.entity(s.mourn_id) as Soldier
	if body == null or body.gone or body.life != Soldier.Life.DEAD or s.ctl_peer != 0 or s.riding != null or s.mounted != null or s.squad == null \
			or Defs.flat(body.position - s.position).length() > 35.0:
		s.mourn_id = -1
		return false
	s._clear_task()
	s.task = SoldierTask.MOURN
	s.task_ent = body
	s.task_phase = 0
	s.mourn_order = s.squad.order_n
	s.go_to(body.position, "task", 0)
	return true


static func mourn_tick(s: Soldier, dt: float) -> void:
	var body := s.task_ent as Soldier
	if body == null or body.gone or s._danger() or s.squad == null or s.squad.order_n != s.mourn_order:
		s.mourn_id = -1
		s.task = ""
		s.stop_moving()
		return
	if s.task_phase == 0:
		if Defs.flat(body.position - s.position).length() < 1.3:
			s.task_phase = 1
			s.task_t = 6.0
			s.stop_moving()
			s.say(Personality.named(String(Personality.MOURN_LINES[Personality.below(s.vrand(), Personality.MOURN_LINES.size())]), body.sname), true)
			s.world.emote(s, Personality.MOOD_GRIEF)
			s.world.stat("mourn")
		else:
			if not s.is_moving():
				s.go_to(body.position, "task", 0)
			s._move_tick(dt, s._speed() * 0.7)
			s._choose_act(true)
		return
	s.act = Soldier.Act.HEAL  # closes his eyes, pulls something over his face
	s.posture = Soldier.Post.CROUCH
	s._face(Defs.flat(body.position - s.position), dt, 4.0)
	s.task_t -= dt
	if s.task_t <= 0.0:
		s.mourn_id = -1
		s.strain = maxf(0.0, s.strain - 0.05)  # it helps, a little
		s.task = ""


## A dog or a cat sat at his feet in a quiet moment, looking up at him (Pet):
## a man with any heart in him gives it something from his rations now and
## then. Enough of that and it follows him about (Pet.fed_by).
static func maybe_feed(s: Soldier, best: Pet) -> bool:
	if s.pers == Personality.NONE or s.ctl_peer != 0 or s.riding != null or s.mounted != null or s.heart < -0.3 or s.task != "" or s.life != Soldier.Life.ALIVE:
		return false
	if best.friend_id >= 0 and best.friend_id != s.eid:
		return false
	# the soft-hearted and the farm boys feed it; the rest now and then
	var odds := 70 + int(80.0 * maxf(s.heart, 0.0)) + (40 if s.bg == Personality.FARM else 0) + (60 if best.friend_id == s.eid else 0)
	if (s.vrand() & 0xFF) >= odds:
		return false
	s._clear_task()
	s.task = SoldierTask.FEED
	s.task_ent = best
	s.task_phase = 0
	s.go_to(best.position, "task", 0)
	return true


static func feed_tick(s: Soldier, dt: float) -> void:
	var p := s.task_ent as Pet
	if p == null or p.gone or p.st == Pet.ST_FLEE or s._danger():
		s.task = ""
		s.stop_moving()
		return
	if s.task_phase == 0:
		if Defs.flat(p.position - s.position).length() < 1.5:
			s.task_phase = 1
			s.task_t = 3.5
			s.stop_moving()
			var lines: Array = FEED_LINES[p.species]
			s.say(String(lines[Personality.below(s.vrand(), lines.size())]), true)
		else:
			if not s.is_moving() or Defs.flat(p.position - s.goal).length() > 2.0:
				s.go_to(p.position, "task", 0)
			s._move_tick(dt, s._speed() * 0.6)
			s._choose_act(true)
		return
	s.act = Soldier.Act.HEAL  # down on his heels, holding it out
	s.posture = Soldier.Post.CROUCH
	s._face(Defs.flat(p.position - s.position), dt, 4.0)
	s.task_t -= dt
	if s.task_t <= 0.0:
		p.fed_by(s)
		s.task = ""
		s.task_ent = null


## A medic with a heart, once the shooting's stopped, goes over to a wounded
## man of the other side and patches him up. The man stops bleeding out and
## holds his fire; sometimes he thanks him.
static func start_aid(s: Soldier) -> bool:
	if s.pers == Personality.NONE or s.ctl_peer != 0 or s.riding != null or s.mounted != null or not s.udef.get("medic", false) or s.heart < 0.0 or s.disc < -0.4:
		return false
	for o: Soldier in s.world.soldiers_near(s.position, 30.0):
		if o.team == s.team or o.team < 0 or o.life != Soldier.Life.DOWNED or o.dragged_by != null or not o.carried_by.is_empty() or o.aid_by != null:
			continue
		if (s.vrand() & 0xFF) >= 170:
			return false
		s._clear_task()
		s.task = SoldierTask.AID
		s.task_ent = o
		s.task_phase = 0
		o.aid_by = s
		s.go_to(o.position, "task", 0)
		return true
	return false


static func aid_tick(s: Soldier, dt: float) -> void:
	var w := s.task_ent as Soldier
	if w == null or w.gone or w.life != Soldier.Life.DOWNED or w.aid_by != s or s._danger():
		if w != null and w.aid_by == s and s.task_phase < 2:
			w.aid_by = null
		s.task = ""
		s.stop_moving()
		return
	if s.task_phase == 0:
		if Defs.flat(w.position - s.position).length() < 1.4:
			s.task_phase = 1
			s.task_t = SoldierCasualtyCare.heal_time(s) * 0.8
			s.stop_moving()
			s.say(String(Personality.MERCY_LINES[Personality.below(s.vrand(), Personality.MERCY_LINES.size())]), true)
			s.world.emote(s, Personality.MOOD_MERCY)
		else:
			if not s.is_moving():
				s.go_to(w.position, "task", 0)
			s._move_tick(dt, s._speed())
			s._choose_act(true)
		return
	s.act = Soldier.Act.HEAL
	s.posture = Soldier.Post.CROUCH
	s._face(Defs.flat(w.position - s.position), dt, 8.0)
	s.task_t -= dt
	if s.task_t <= 0.0:
		s.task_phase = 2
		w.bleed = w.bleed_max
		s.mercy_done = true
		if (s.vrand() & 0xFF) < 150:
			w.say(String(Personality.MERCY_THANKS[Personality.below(s.vrand(), Personality.MERCY_THANKS.size())]), true)
		s.world.stat("mercy")
		s.task = ""
		s.task_ent = null


static func chat_mate(s: Soldier) -> Soldier:
	for o: Soldier in s.world.soldiers_near(s.position, 6.0):
		if o == s or o.team != s.team or o.life != Soldier.Life.ALIVE or o.chat_with != null or o.calm_t < 5.0 or o.task != "" or o.is_moving():
			continue
		return o
	return null


static func start_chat(s: Soldier, mate: Soldier) -> void:
	var lines: Array = BANTER[1 if s.team == 1 else 0]
	var ex: Array = lines[s.world.rng.randi() % lines.size()]
	# what's happened today comes up more than the old jokes do
	var talk := memory_talk(s, mate)
	if not talk.is_empty():
		ex = talk
	# two men who talk in the quiet become mates
	if s.buddy_id < 0 and mate.buddy_id < 0 and mate.squad == s.squad and s.squad != null and s.pers != Personality.NONE and (s.vrand() & 0xFF) < 128:
		s.buddy_id = mate.eid
		mate.buddy_id = s.eid
		s.world.stat("buddies")
	var dur := 3.5 + ex.size() * 2.8
	for man: Variant in [s, mate]:
		man.chat_with = mate if man == s else s
		man.idle_act = Soldier.Act.IDLE_CHAT
		man.idle_until = s.world.time + dur
		man.idle_next = s.world.time + dur + s.world.rng.randf_range(25.0, 60.0)
		man.banter_due.clear()
	for i: int in ex.size():
		var who: Soldier = s if i % 2 == 0 else mate
		var other: Soldier = mate if i % 2 == 0 else s
		var txt: String = ex[i]
		if txt.contains("%s"):
			txt = txt % other.sname
		who.banter_due.append([s.world.time + 0.3 + i * 2.8, txt])
	# the one who didn't get the last word laughs it off
	var listener: Soldier = mate if ex.size() % 2 == 1 else s
	listener.banter_due.append([s.world.time + ex.size() * 2.8 - 0.6, "!laugh"])
	s.world.stat("banter")
	s.world.last_chat[1 if s.team == 1 else 0] = s.world.time


## Something from today worth talking about: the newest thing his side
## remembers that's had a moment to sink in and hasn't been talked to death.
static func memory_talk(s: Soldier, mate: Soldier) -> Array:
	if s.pers == Personality.NONE or (s.vrand() & 0xFF) >= 110:
		return []
	var mem: Array = s.world.memories[1 if s.team == 1 else 0]
	for i: int in range(mem.size() - 1, -1, -1):
		var m: Array = mem[i]
		var age: float = s.world.time - float(m[0])
		if age < 20.0 or age > 900.0 or int(m[5]) >= 2:
			continue
		var ex := Personality.memory_talk(m, s, mate, s.vrand())
		if ex.is_empty():
			continue
		m[5] = int(m[5]) + 1
		s.world.stat("memory_talk")
		return ex
	return []


static func banter_tick(s: Soldier) -> void:
	while not s.banter_due.is_empty() and s.world.time >= float(s.banter_due[0][0]):
		var e: Array = s.banter_due.pop_front()
		if String(e[1]) == "!laugh":
			s.laugh_until = s.world.time + 1.8
			if s.world.rng.randf() < 0.6:
				s.say(s._pick(Barks.LAUGHS), true)
		else:
			s.say(String(e[1]), true)
	if s.world.time < s.laugh_until:
		s.act = Soldier.Act.IDLE_LAUGH


static func end_idle(s: Soldier) -> void:
	s.idle_act = 0
	s.banter_due.clear()
	s.laugh_until = 0.0
	if s.chat_with != null and is_instance_valid(s.chat_with) and s.chat_with.chat_with == s:
		s.chat_with.chat_with = null
	s.chat_with = null
	s.idle_next = s.world.time + s.world.rng.randf_range(5.0, 12.0)
