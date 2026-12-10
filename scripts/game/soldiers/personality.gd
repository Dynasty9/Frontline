class_name Personality
extends RefCounted
## Who each man is: where he comes from, and the temper that's made of it.
##
## One model, not a pile of dice. A man's background (farm boy, city kid,
## college grad, career soldier, tradesman, reservist with a family; on the
## Rebels' side shepherd, street kid, student, old fighter, shopkeeper,
## villager) sets where his four inclinations start; a little chance about that
## makes him himself:
##   nerve       how fear takes him: how fast fire pins him, how fast he shakes
##               it off, when he gives up;
##   drive       how much risk he'll take: popping up under fire, going first
##               through a door, running out for a wounded man;
##   heart       how much the men round him matter to him: whether he goes for
##               the wounded, how a friend's death and his own first kill hit
##               him (a man with very little is "cold": unmoved by the dead,
##               the one who shoots at animals for the fun of it);
##   discipline  how well his training holds: fire control (no stray rounds at
##               the wildlife, no negligent discharges), how fast he rallies.
## His temper (steady, brave, reckless, cautious, nervous, cold) isn't rolled:
## it's read off those four, so what he says and what he does always agree,
## and both agree with where he's from. And a long fight wears on anyone: his
## strain rises as he's hit and as friends fall round him, and wears off only
## in quiet; while it lasts it eats into his nerve.
##
## It all costs next to nothing. A man's personality is one int, made once from
## the battle's seed and his entity id (it never draws on the battle's random
## numbers), unpacked into four floats when he spawns. It's read only where a
## decision is already being made (a multiply where suppression is added, a
## threshold where a rescuer or a breacher is picked) and where a line is
## spoken, never every tick on its own; its incidents ride on the downtime
## timer that's already there.

enum {STEADY, BRAVE, RECKLESS, CAUTIOUS, NERVOUS, COLD}
const TEMPER_NAMES := ["Steady", "Brave", "Reckless", "Cautious", "Nervous", "Cold"]

enum {FARM, CITY, SCHOOL, CAREER, TRADE, FAMILY}
const BG_NAMES := [["Farm boy", "City kid", "College grad", "Career soldier", "Tradesman", "Reservist"],
	["Shepherd", "Street kid", "Student", "Old fighter", "Shopkeeper", "Villager"]]
## How common each background is on each side (of every 17 men).
const BG_WEIGHT := [[3, 4, 2, 3, 3, 2], [5, 4, 2, 2, 3, 1]]
## Where each background starts the four inclinations, -1..1: [nerve, drive,
## heart, discipline]. The Coalition's men are trained to a standard; the
## Rebels' old fighters are hardened, their street kids and students hot.
const BG_MEAN := [
	[[0.15, 0.0, 0.1, 0.1], [0.0, 0.25, -0.05, -0.2], [-0.15, -0.15, 0.25, 0.1], [0.3, 0.05, -0.1, 0.35], [0.05, 0.0, 0.05, 0.15], [-0.05, -0.2, 0.3, 0.05]],
	[[0.1, 0.0, 0.05, -0.05], [0.0, 0.3, -0.1, -0.3], [-0.2, 0.1, 0.2, -0.1], [0.35, 0.05, -0.2, 0.25], [-0.05, -0.1, 0.1, 0.0], [-0.15, -0.3, 0.25, -0.1]],
]
## How far a man strays from his background's mean (a triangle this wide).
const SPREAD := 0.55

## A personality of a man with no background (an average man).
const NONE := 0
## (measuring) FL_NO_PERSONALITY=1: every man average, to tell the cost of
## the code from the cost of the fight going another way.
static var off := OS.has_environment("FL_NO_PERSONALITY")


# --- making one ---------------------------------------------------------------------

static func _mix(x: int) -> int:
	x &= 0xFFFFFFFF
	x ^= (x << 13) & 0xFFFFFFFF
	x ^= x >> 17
	x ^= (x << 5) & 0xFFFFFFFF
	return x


## A whole number in [0, n) from a 32-bit hash (no division, see AGENTS.md).
static func below(h: int, n: int) -> int:
	return ((h & 0xFFFF) * n) >> 16


## A man's personality from the battle's seed, his entity id and his side:
## his background, then each inclination about its mean. Packed in one int
## (background in the low 4 bits, then a byte for each inclination).
static func roll(battle_seed: int, eid: int, team: int) -> int:
	var side := 1 if team == 1 else 0
	var h := _mix(battle_seed * 7919 + eid * 2654435761 + side + 0x5bd1e995)
	h = _mix(h + 0x9e3779b9)
	var weights: Array = BG_WEIGHT[side]
	var total := 0
	for w: int in weights:
		total += w
	var pick := below(h, total)
	var bg := 0
	while pick >= int(weights[bg]):
		pick -= int(weights[bg])
		bg += 1
	var p := bg
	for i in 4:
		h = _mix(h + 0x7f4a7c15)
		var a := ((h & 0xFFF) / 4095.0 + ((h >> 12) & 0xFFF) / 4095.0 - 1.0) * SPREAD  # a triangle about 0
		var v := clampf(float(BG_MEAN[side][bg][i]) + a, -1.0, 1.0)
		p |= clampi(roundi((v + 1.0) * 127.0), 0, 254) << (4 + 8 * i)
	return p | (1 << 40)  # (set: a man with a personality, never 0)


static func bg_of(p: int) -> int:
	return p & 0xF


## One of the four inclinations, -1..1 (0 for a man without a personality).
static func axis(p: int, i: int) -> float:
	if p == NONE:
		return 0.0
	return ((p >> (4 + 8 * i)) & 0xFF) / 127.0 - 1.0


## His temper, read off his inclinations (the most telling first).
static func temper_of(nerve: float, drive: float, heart: float, disc: float) -> int:
	if heart < -0.45:
		return COLD
	if nerve < -0.35:
		return NERVOUS
	if drive > 0.3 and disc < 0.0:
		return RECKLESS
	if drive > 0.2 and nerve > 0.1:
		return BRAVE
	if drive < -0.25:
		return CAUTIOUS
	return STEADY


static func describe(p: int, team: int) -> String:
	if p == NONE:
		return ""
	var t := temper_of(axis(p, 0), axis(p, 1), axis(p, 2), axis(p, 3))
	return "%s, %s" % [TEMPER_NAMES[t], String(BG_NAMES[1 if team == 1 else 0][bg_of(p)]).to_lower()]


## A hunter: a country man who grew up with a rifle and game, and is decent
## about it (he shoots what can be eaten, not songbirds).
static func hunter(bg: int, heart: float, disc: float) -> bool:
	return bg == FARM and heart > -0.3 and disc < 0.55


# --- what he says ---------------------------------------------------------------------

## The moments a man says something, by his temper (and, where it shows most,
## his background). A line is picked from the moment's usual lines together
## with his own, so the old radio traffic is still heard, now among many more.
enum {HIT, DOWNED, PINNED, STACK, KICK, FRAG_IN, ENTER, FOLLOW, CLEAR, RELOAD, FRAG, GRENADE, INCOMING,
	MAN_DOWN, RESCUE, SURRENDER, LOW_AMMO, KILL, FIRST_KILL, BUDDY, HEALED, BORED, ROUT, ND, ND_REBUKE, QUARRY_REBUKE,
	GUN_UP, SPOT, SNIPE, SUPPRESS, BELT}

## [moment][temper] -> lines. {n} is another man's name.
const LINES := [
	# HIT: hit, and still on his feet
	[["I'm hit, still in it!", "Took one in the arm. I'm good.", "Hit! Still firing!", "Hit. Keep going, I'm fine."],
	["Just a scratch! Keep pushing!", "That all you got?!", "Hit! I'm still up, go!"],
	["Ow! Son of a-!", "That's it, now I'm mad!", "You missed! Mostly!"],
	["I'm hit! Getting low!", "Took one, pulling back a bit!", "Hit, hit! Need cover!"],
	["I'm hit! Oh God, I'm hit!", "Is it bad? Tell me it's not bad!", "I'm bleeding! I'm bleeding!"],
	["Hm. Hit.", "Took one. Doesn't matter.", "Lucky shot."]],
	# DOWNED: down and calling out
	[["Medic! I'm down, I'm down!", "Need a medic here!", "Can't walk! Somebody!"],
	["I'm down! Keep fighting!", "Don't come out, it's too hot!", "Get the gun up, I'll be fine!"],
	["Get me up, I'm not done!", "Somebody get me out of here!", "Come on, come on!"],
	["Medic! Wait for the smoke!", "Stay down, don't come out yet!", "Medic, when it's clear!"],
	["I don't want to die!", "Please! Somebody! Please!", "It hurts, it hurts!", "Mom... I want to go home..."],
	["...Medic.", "Hurry up.", "Get over here."]],
	# PINNED
	[["Heavy fire! Keep your heads down!", "Pinned! Waiting for a gap!", "Stay low, wait for it!"],
	["Pinned! Get me some suppression and I'll move!", "Can't get up! Covering fire!"],
	["Screw this, I'm getting up!", "They can't keep this up forever!"],
	["Staying put! Stay put!", "Don't move, don't move!", "Nobody move!"],
	["We're gonna die here!", "They're everywhere!", "I can't, I can't!"],
	["Wait for them to reload.", "Patience.", "They'll run dry."]],
	# STACK: going to a door with someone inside
	[["Stacking up. On me.", "Two-man stack, I'm number one!", "Door. Stack on me!"],
	["I've got point!", "I'll go first, stay tight!", "On me, we're taking that room!"],
	["Forget the stack, I'm going in!", "Door's right there, let's go!"],
	["Wait for the frag! Nobody goes in blind!", "Slow. Watch the windows on the way.", "Stay off the doorway till I say."],
	["I-I'm behind you. Right behind you.", "Somebody else take point?", "Okay. Okay. Stacking."],
	["Door. Let's go.", "Stack. Nobody leaves that room.", "My door."]],
	# KICK: a shut door
	[["Breaching, breaching!", "Door's coming in!", "Breaching! Stand by!"],
	["Breaching! On me!", "Door! Go when it's open!"],
	["Knock knock!", "Anybody home?!", "Coming in hot!"],
	["Kicking it! Stay out of the doorway!", "Door! Wait for it!"],
	["It's stuck! It's- okay, it's open!", "Door! Door!"],
	["Open up.", "Door."]],
	# FRAG_IN: a grenade into the room
	[["Frag in the room!", "Bang in the room!"],
	["Frag in! Ready to go!", "Grenade in, then we go!"],
	["Special delivery!", "Here, catch!"],
	["Frag in, get back from the door!", "Grenade in! Back against the wall!"],
	["Grenade! I threw it, I threw it!", "It's in! It's in!"],
	["Say hello.", "Grenade in."]],
	# ENTER: through the door
	[["Entering! I've got left!", "Moving! Corner!", "In! Clear your corner!"],
	["Follow me in!", "Through the door, go!"],
	["Here I come!", "Don't stop moving!", "Go go go!"],
	["Going in, check your corners!", "Slow is smooth. Moving!"],
	["Okay... okay... going!", "Don't shoot me, I'm coming in!"],
	["Inside.", "Moving."]],
	# FOLLOW: his mate going in behind him
	[["Two in! I've got right!", "Behind you, right side!"],
	["On your six!", "Go, I'm with you!"],
	["Save some for me!", "Move, move!"],
	["Right side clear! Wait for me!", "Easy, I'm with you!"],
	["W-wait for me!", "I'm coming, I'm coming!"],
	["Behind you.", "Right."]],
	# CLEAR: a room cleared
	[["Room clear! Next door!", "Clear! Moving on.", "Clear! Marking it."],
	["Clear! Who's next?", "Clear! Keep the momentum!"],
	["Nobody home!", "Clear! Too easy!"],
	["Clear... check under the stairs.", "Clear. Watch the next door."],
	["C-clear! It's clear!", "It's empty! Thank God."],
	["Empty.", "Nothing here.", "Clear. Next."]],
	# RELOAD
	[["Mag change!", "Changing mags!"],
	["Reloading, keep 'em busy!", "Reloading! Push on, I'm right with you!"],
	["Hold on, hold on, reloading!", "Dry! Dry!"],
	["Reloading, getting down!", "Reloading behind cover!"],
	["Reloading! Cover me, please!", "Come on, come on, go in!"],
	["Mag.", "Reloading."]],
	# FRAG: a grenade thrown in a fight
	[["Frag out!", "Grenade out!"],
	["Frag out! Move up after it!", "Grenade! Go after the bang!"],
	["Eat this!", "Catch!"],
	["Frag out, heads down!", "Grenade out! Get low!"],
	["Grenade! Oh God, grenade out!", "Throwing! Throwing!"],
	["Grenade.", "Frag."]],
	# GRENADE: one landing near
	[["Grenade! Down!", "Grenade! Move!"],
	["Grenade! Get clear!", "Frag! Move it!"],
	["Grenade! Kick it!", "Whoa, grenade!"],
	["GRENADE! Get back!", "Grenade! Away, away!"],
	["GRENADE! GRENADE!", "Oh no, oh no!"],
	["Grenade.", "Move."]],
	# INCOMING: shells
	[["Incoming! Get low!", "Incoming, find a hole!"],
	["Incoming! Hold your ground!", "Stay on the line, it'll lift!"],
	["Ha, missed!", "That all you got?!"],
	["Shells! Into the holes!", "Get down and stay down!"],
	["Oh God, oh God, incoming!", "Please, please, please...", "Make it stop!"],
	["Incoming.", "Here it comes."]],
	# MAN_DOWN: a mate hit
	[["Man down! {n}'s hit!", "{n}'s down, need a medic!"],
	["{n}'s down! I'm going for him!", "Hang on {n}, we're coming!"],
	["They got {n}! Make 'em pay!", "{n}'s hit! Light 'em up!"],
	["{n}'s down! Don't run out there yet!", "{n}'s hit! Smoke first!"],
	["{n}! No, no, no!", "They shot {n}!", "{n}'s hit! What do we do?!"],
	["{n}'s down.", "Lost {n}. Keep firing."]],
	# RESCUE: going out for a wounded man
	[["I've got you, hang on!", "Got him! Moving!"],
	["Cover me, I'm going for him!", "Stay with me, buddy!"],
	["Hold on, coming through!", "Grab my vest!"],
	["Going now! Keep their heads down!", "Got him, back, back!"],
	["I've got you, I've got you, don't die on me!", "Come on, please, come on!"],
	["Up. You're heavy.", "Got him."]],
	# SURRENDER
	[["Alright! I'm done! Don't shoot!", "I'm out! I give up!"],
	["...Alright. You win.", "Enough. I surrender."],
	["Okay, okay! Easy!", "Easy! Hands up, look!"],
	["I surrender! I'm unarmed!", "No weapon! No weapon!"],
	["Please don't shoot! Please!", "I have a family! Please!"],
	["Fine.", "You got me."]],
	# LOW_AMMO
	[["Last mag!", "Low on ammo!"],
	["Running low, still firing!", "Low! Make every one count!"],
	["Almost dry! Who's got mags?", "Out soon! Throw me something!"],
	["Low! Watching my shots.", "Low on ammo, slowing my fire!"],
	["I'm almost out! What do I do?", "Ammo! I need ammo!"],
	["Low.", "Getting light."]],
	# KILL: an enemy he put down
	[["Got him.", "Target down.", "One down."],
	["Got one! Push!", "He's down! Keep going!"],
	["Yeah! Got him!", "Who's next?!", "Ha! Did you see that?"],
	["He's down... I think he's down.", "Got him. Stay low."],
	["Did I get him? I got him!", "He's down! He's down!"],
	["Scratch one.", "Another.", "Too easy."]],
	# FIRST_KILL: his first
	[["...He's down. Okay. Okay.", "First one. Breathe."],
	["First one. Keep moving.", "He's down. On to the next."],
	["My first! Did you see that?", "I got one! I actually got one!"],
	["I... I think I killed him.", "He's not moving."],
	["Oh God. Oh God, I killed him.", "He just... dropped.", "I didn't... I didn't think it'd be like that."],
	["Scratch one."]],
	# BUDDY: a friend killed beside him
	[["He's gone. Keep it together.", "{n}'s gone. Stay on your sector."],
	["For {n}! Up, up!", "{n}... We finish this for him."],
	["You'll pay for {n}!", "They killed {n}! Get them!"],
	["{n}'s dead. Stay low, stay low.", "We lost {n}. Nobody be stupid."],
	["{n}?! No... {n}!", "He was just talking to me...", "Not {n}, not {n}..."],
	["{n}'s gone. Take his mags.", "Dead. Keep moving."]],
	# HEALED
	[["Good to go.", "Patched up. Back in it."],
	["Patched up. Let's get back in it.", "Good. Where do you need me?"],
	["Good as new! Where are they?", "Right, where was I?"],
	["Thanks. I'll keep my head down.", "Thanks, doc. Staying low this time."],
	["Thanks... thanks, doc. I thought I was done.", "Am I gonna be okay?"],
	["Took you long enough.", "Fine."]],
	# BORED
	[["Eyes on your sector.", "Stay sharp."],
	["Let them come.", "I'd rather be moving."],
	["When do we get to do something?", "This is killing me."],
	["Keep your eyes open.", "Don't trust the quiet."],
	["Too quiet. Why is it so quiet?", "Did you hear that? ...Nothing."],
	["I hate waiting.", "Somebody should shoot something."]],
	# ROUT: the squad running
	[["Fall back! Fall back to me!", "Back! Regroup at the rear!"],
	["Go! I'll cover you! Go!", "Get out, I'm right behind you!"],
	["Run! RUN!", "Leg it!"],
	["Back, back, get out of here!", "Pull out, now!"],
	["Run! Just run!", "We're all gonna die!"],
	["Leave it. Move.", "Every man for himself."]],
]

## Lines heard only from men of one background, by moment: [side][background].
## Moments without any are left out (an empty entry).
const BG_LINES := [
	# HIT
	[[["Kicked like a mule!"], ["Yo, I'm hit, I'm hit!"], ["That's... that's my blood."], ["Hit, left arm. Still effective."], ["Bloody hell, that stings!"], ["Not now. I promised I'd come home."]],
	[["Like a hornet!"], ["Ah! They got me, brother!"], ["I'm hit... stay calm, stay calm."], ["A graze. Keep firing."], ["Ahh! My arm!"], ["God help me!"]]],
	# DOWNED
	[[["Somebody tell my folks..."], ["Bro, I can't feel my leg!"], ["I can't feel my legs..."], ["Down, hit in the leg! I need a tourniquet!"], ["Get a tourniquet on me!"], ["Tell my kids... tell them..."]],
	[["Brother! Help me!"], ["Don't leave me here!"], ["I can't feel my legs..."], ["Bind it! Bind the leg!"], ["Help me! Please!"], ["My children... my children..."]]],
	[], [],  # PINNED, STACK
	[], [], [], [], [], [], [], [],  # KICK .. GRENADE
	# INCOMING
	[[["Lord have mercy."], [], [], ["Incoming! Get in your holes!"], [], ["Lord, keep me... keep me..."]],
	[["God protect us."], [], ["God is great... God is great..."], ["Down! It's only shells, stay down!"], [], ["God protect my family."]]],
	[],  # MAN_DOWN
	# RESCUE
	[[[], [], [], [], [], ["Stay with me. You'll see your kids again."]], [[], [], [], [], [], ["Stay with me, brother. Your children are waiting."]]],
	[], [],  # SURRENDER, LOW_AMMO
	# KILL
	[[["Dropped him."], ["Got him, got him!"], ["...He's down."], ["Tango down.", "One enemy down."], ["Nailed him."], ["Got him."]],
	[["Got him."], ["Got him, brother!"], ["He's down."], ["One less."], ["He's down!"], ["God forgive me. He's down."]]],
	# FIRST_KILL
	[[["It's not like a deer. It's not."], ["Holy... I got one."], ["He was somebody's son..."], [], ["Huh. That's it, then."], ["Forgive me."]],
	[["It's not like a goat. It's not."], ["I got one! I did it!"], ["God forgive me."], [], ["I never... I sell bread."], ["Forgive me, forgive me."]]],
	[], [],  # BUDDY, HEALED
	# BORED
	[[["Corn'll be up back home by now.", "Reminds me of deer season. All waiting."], ["No signal out here. Nothing.", "I'd kill for a pizza."],
		["Did you know this valley was fought over before? ...Never mind.", "I brought a book. Wrong book."], ["Check your kit while it's quiet.", "Quiet's when you clean your weapon."],
		["That wall wouldn't pass inspection.", "I could fix that truck in ten minutes."], ["My daughter turns six on Thursday.", "Wife says the roof's leaking again."]],
	[["The sheep will wander without me.", "Rain soon. Good for the fields."], ["In town we'd be drinking tea by now.", "My phone died three days ago."],
		["I was going to be an engineer.", "My professor would laugh at me now."], ["Clean your rifle. Quiet doesn't last.", "Three wars I've seen. This is the quiet part."],
		["Who's minding my shop?", "Prices will be terrible after this."], ["My son is learning to walk.", "I just want to go home."]]],
	[], [], [], [],  # ROUT .. QUARRY_REBUKE
]

## Moments with one pool for everyone.
const ND_LINES := ["Whoa! Sorry! Sorry! That was me!", "ND! ND! My fault!", "It just went off!", "Safety was off... sorry, Sarge."]
const ND_REBUKES := ["Who fired?! Check your weapon!", "Safety on, damn it!", "You'll get someone killed!", "That's coming out of your pay."]
const QUARRY_REBUKES := ["Cease fire! Who's shooting?", "Knock it off! You want them to hear us?", "Save your rounds for the enemy.",
	"Wasting ammo on animals now?", "Next man who does that walks point."]

## What a man says as he shoots at an animal: [kind][hunter, cold, anyone else].
enum {Q_DEER, Q_HARE, Q_RAT, Q_BIRD, Q_DUCK, Q_COYOTE}
const QUARRY_LINES := [
	[["Venison tonight, boys.", "Clean shot. Who's got a knife?", "Dropped him at seventy."], ["Bang.", "Down she goes."], ["Did you see that? A deer!", "Ha! Got it!"]],
	[["Rabbit stew!", "Supper."], ["Too slow.", "Ha."], ["Got the rabbit!", "Ha! Look at it go- oh."]],
	[["Pest."], ["One less rat.", "Filthy thing."], ["Rat! Got it!", "Ha! Rat's down!"]],
	[["..."], ["Pull.", "Ha. Feathers."], ["Did I get it?", "Bird! Ha!"]],
	[["Duck for dinner.", "Nice. Who's plucking?"], ["Got the duck."], ["Got the duck!"]],
	[["That one won't take any more lambs.", "Varmint."], ["Dog's down."], ["Was that a dog? Got it!"]],
]


## A line for the moment, from the usual lines and his own. `r` is the
## random number to pick it by (32 bits): the battle's, where the old line was
## picked with one, so its stream runs on as before. Without any lines of his
## own (no personality) it's the usual lines alone.
static func line(s: Soldier, moment: int, usual: Array, r: int) -> String:
	if s.pers == NONE:
		return "" if usual.is_empty() else String(usual[below(r, usual.size())])
	var mine: Array = LINES[moment][s.temper] if moment < LINES.size() else []
	var bgl: Array = []
	var per_bg: Array = BG_LINES[moment] if moment < BG_LINES.size() else []
	if not per_bg.is_empty():
		bgl = per_bg[1 if s.team == 1 else 0][s.bg]
	var n := usual.size() + mine.size() + bgl.size()
	if n == 0:
		return ""
	var i := below(r, n)
	if i < usual.size():
		return String(usual[i])
	i -= usual.size()
	return String(mine[i]) if i < mine.size() else String(bgl[i - mine.size()])


## A line with another man's name in it.
static func named(text: String, who: String) -> String:
	return text.replace("{n}", who) if text.contains("{n}") else text


# --- over a battle: what they remember, how it changes them ----------------------------

## Pack the four inclinations back in after they've moved (a man hardened or
## broken by a fight).
static func pack(bg: int, nerve: float, drive: float, heart: float, disc: float) -> int:
	var p := bg & 0xF
	var v := [nerve, drive, heart, disc]
	for i in 4:
		p |= clampi(roundi((clampf(float(v[i]), -1.0, 1.0) + 1.0) * 127.0), 0, 254) << (4 + 8 * i)
	return p | (1 << 40)


## What men remember of a battle and bring up in a quiet moment (World.remember).
enum {M_FIRST_KILL, M_LOST, M_RESCUE, M_SMOTHER, M_ND, M_QUARRY, M_CLEARED, M_HARDENED, M_BROKE}

## [kind] -> [about someone else, his own]: exchanges, the two men turn about.
## {a} the man it's about, {b} the other man in it, {you} the one he's talking to.
const MEMORY_TALK := [
	# M_FIRST_KILL
	[[["{a} hasn't said much since he got his first.", "Leave him be. It's a lot."], ["You see {a}'s face after he dropped that guy?", "Yeah. Don't bring it up with him."]],
	[["I keep seeing him fall, {you}.", "You did what you had to. Eat something."], ["First one's the worst, they say.", "They say a lot. You okay?", "...Ask me later."]]],
	# M_LOST
	[[["Still can't believe {b}'s gone.", "Don't. Not now."], ["{b} still owes me money.", "...He'd have paid you, too.", "Yeah. He would."], ["Somebody should write to {b}'s family.", "We all will. When this is done."]],
	[["I was right there when {b} got hit, {you}.", "Nothing you could've done."], ["{b} was laughing a minute before.", "I know. I heard him."]]],
	# M_RESCUE
	[[["{a} ran out for {b} like it was nothing.", "Crazy. Brave and crazy."], ["{b} owes {a} his life.", "And he knows it."]],
	[["Don't make a big deal of it, {you}.", "You ran through fire for {b}. It's a big deal."]]],
	# M_SMOTHER
	[[["{a} threw himself on it. Saved the whole lot of them.", "...I'll never forget that."], ["You think {a} even thought about it?", "No. That's what gets me."]],
	[]],
	# M_ND
	[[["Heard {a} put one in the dirt earlier.", "Sarge is still yelling about it."], ["Who let {a} have live rounds?", "Ha! Same people who let you."]],
	[["Not a word, {you}.", "About what? Your rifle going off by itself?"]]],
	# M_QUARRY
	[[["{a} was shooting at the animals again.", "Waste of a round. Poor thing."], ["What'd {a} even hit out there?", "Dinner, he says. I doubt it."]],
	[["Bet you couldn't have made that shot, {you}.", "Wasn't a shot worth making."]]],
	# M_CLEARED
	[[["{a} went through that door first. No hesitation.", "Glad it was him and not me."]],
	[["That door, {you}... I thought that was it.", "But it wasn't. You did good."]]],
	# M_HARDENED
	[[["{a}'s changed. Calm as anything now.", "Happens. You get used to it. Kind of."]],
	[["Funny. I'm not scared anymore, {you}.", "Don't get cocky. Scared keeps you alive."]]],
	# M_BROKE
	[[["{a}'s not right since the last one.", "Keep an eye on him. Quietly."], ["{a}'s hands won't stop shaking.", "Give him your smokes. Don't make a thing of it."]],
	[["I can't do another one like that, {you}.", "You can. I'll be right next to you."]]],
]

## A man's temper turning, in his own words.
const HARDEN_LINES := ["Huh. Hands are steady now.", "I think I'm getting used to this.", "Not so bad, once you've been through one."]
const BREAK_LINES := ["I can't stop shaking...", "I'm okay. I'm okay. I'm okay.", "How many more of these?"]
## His friend killed beside him (a man who's no cold one).
const FRIEND_LOST := ["No! {n}! NO!", "{n}... that's my friend, that's my friend!", "Not {n}. Please, not {n}."]


## An exchange about a memory: [lines], the first said by `first`. Empty if
## there's nothing to say about it.
static func memory_talk(m: Array, first: Soldier, second: Soldier, r: int) -> Array:
	var kind: int = m[1]
	var own: bool = int(m[2]) == first.eid
	var sets: Array = MEMORY_TALK[kind]
	var pool: Array = sets[1] if own and not (sets[1] as Array).is_empty() else sets[0]
	if not own and int(m[2]) == second.eid:
		return []  # (not about the man he's talking to, to his face)
	var ex: Array = pool[below(r, pool.size())]
	var out: Array = []
	for i in ex.size():
		var t: String = ex[i]
		var to: Soldier = second if i % 2 == 0 else first
		out.append(t.replace("{a}", String(m[3])).replace("{b}", String(m[4])).replace("{you}", to.sname))
	return out


# --- What a man feels, shown for a moment -----------------------------------

## The marks that float over a man's head (World.emote, drawn by HudOverlay):
## a tear for a lost friend, a start of fear, a chevron when he finds his
## nerve, a scribble when he's shaken, a heart between a man and an animal,
## a small cross when someone patches up a man who isn't his own.
enum {MOOD_GRIEF, MOOD_FEAR, MOOD_RESOLVE, MOOD_SHAKEN, MOOD_LOVE, MOOD_MERCY}
const MOOD_SECS := 3.5


# --- Small human moments ------------------------------------------------------

## A nervous man told to move out under heavy fire: half a second's
## hesitation before he goes.
const HESITATE_LINES := ["Wait... okay. Going.", "Hang on, hang on... going!", "Oh God. Okay. Moving.", "Wait for it... now!", "Okay... okay. Okay!"]
## Kneeling by a friend's body in the first quiet ({n} is the friend).
const MOURN_LINES := ["Rest easy, {n}.", "I'm sorry, {n}. I'm so sorry.", "We'll get you home, {n}.", "...", "Save me a seat, {n}.", "You stupid... you stupid bastard. Why'd you go and do that."]
## A medic patching up a wounded enemy once the shooting's stopped, and what
## the man says back.
const MERCY_LINES := ["Easy, easy. I'm a medic.", "Stay still. You're going to live.", "Hold this. Press hard.", "Doesn't matter whose side you're on now."]
const MERCY_THANKS := ["...Thank you.", "Why are you helping me?", "Thank you. Thank you.", "...", "God bless you."]
