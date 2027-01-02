class_name Soldier
extends Entity
## A thinking infantryman. The server runs the brain in sim(); clients only
## receive position/posture/action and animate the model.

## How a man works his weapon this tick: as he fights on his own or with his
## squad, escorting someone (he keeps on his feet), or behind a mounted gun.
enum FireMode { NORMAL, ESCORT, CREW }
enum Life {ALIVE, DOWNED, DEAD, SURRENDER, CAPTIVE, HIDDEN}
enum Post {STAND, CROUCH, PRONE, LEAN_L, LEAN_R}
enum Act {IDLE, WALK, RUN, SHOOT, RELOAD, THROW, MELEE, BUILD, HEAL, DRAG, CARRY, CRAWL, DRAGGED, CARRIED, VAULT, DIVE, SLIDE, FLUNG, DAZED, FLINCH, HANDSUP, PICKUP, LIMP, PISTOL, LAUNCH, CLIMB,
	IDLE_CHAT, IDLE_LAUGH, IDLE_SMOKE, IDLE_SIT, IDLE_STRETCH, IDLE_CHECK, IDLE_LOOK, KICK, SMOTHER, COOK, WINDED,
	CHUTE, ROPE}
enum Cov {NONE, LOW, LEAN, HIDE}
const DIVE_SECONDS := 0.5  # throwing himself flat, from his feet to the dirt
## Player-facing activity labels: [text, category]. %s = the related entity's name.
const DOING := [
	["", "idle"], ["Moving", "move"], ["Running", "move"], ["Firing", "fight"], ["Suppressed", "stress"],
	["Pinned down", "stress"], ["Reloading", "fight"], ["Throwing a grenade", "fight"], ["In cover", "idle"],
	["Bandaging %s", "medic"], ["Dragging %s to safety", "medic"], ["Stretcher run", "medic"], ["Building", "work"],
	["Manning the %s", "fight"], ["Falling back", "move"], ["Grabbing ammo", "work"], ["Guarding a prisoner", "work"],
	["Bleeding out", "hurt"], ["Crawling for cover", "hurt"], ["Surrendering", "hurt"], ["Prisoner", "hurt"],
	["Limping back", "hurt"], ["In the tunnels", "move"], ["Flying a drone", "fight"], ["Hand to hand!", "fight"],
	["Out of ammo", "stress"], ["Firing pistol", "fight"], ["Being dragged", "hurt"], ["Dazed", "stress"],
	["Firing launcher", "fight"], ["Vaulting", "move"], ["Throwing it back!", "fight"], ["Keeping head down", "stress"],
	["Leaning out to fire", "fight"], ["Diving for cover", "stress"],
	["Chatting with %s", "idle"], ["Having a laugh", "idle"], ["Having a smoke", "idle"], ["Taking a load off", "idle"],
	["Stretching his legs", "idle"], ["Checking his rifle", "idle"], ["Keeping an eye out", "idle"],
	["Firing over cover", "fight"], ["Blind firing", "stress"], ["Moving along the wall", "move"],
	["Throwing himself on a grenade!", "stress"], ["Kicking the grenade away", "fight"], ["Clearing the house", "fight"],
	["Stacking on the door", "fight"], ["Cooking a grenade", "fight"], ["Hitting the dirt", "stress"],
	["Catching his breath", "idle"], ["Holding fire", "fight"],
	["Coming down by parachute", "move"], ["Sliding down the rope", "move"], ["Laying charges", "work"],
	["Kneeling by %s", "idle"], ["Feeding %s", "idle"], ["Patching up %s", "medic"],
]

const F_SUPP := 1
const F_PINNED := 2
const F_LOWAMMO := 4
const F_NOAMMO := 8
const F_SHOOTING := 16
const F_MEDIC := 32
const F_LEADER := 64
const F_OVERWALL := 128  # firing over low cover: half-crouched, weapon rested on the wall
const SPEEDS: Array[float] = [3.4, 4.6, 5.3]
const PISTOL := {"name": "Pistol", "dmg": 16.0, "range": 25.0, "interval": 0.45, "burst": Vector2i(1, 2), "acc": 0.35, "mag": 12, "ammo": 9999, "reload": 1.6, "supp": 4.0, "snd": "pistol"}

## His every-tick upkeep and the copies it reads (see SoldierBody, native):
## the fields below that it owns are properties onto it, and those it only
## reads set their copy on it as they change.
var body := SoldierBody.new()
var utype := "rifleman":
	set(v):
		utype = v
		body.set_view_pose(-1, -1)  # (his kind's distant poses are looked up again)
		is_mg = v in MG_TYPES
		body.show_mg = is_mg
		_sync_gunner()
## A machine gunner by trade (his utype one of MG_TYPES): his pace, his
## posture, his fire and how the other side rates him ask it several times a
## tick, so it's worked out once, as his type is set.
var is_mg := false
var udef: Dictionary = {}
var wdef: Dictionary = {}:
	set(v):
		wdef = v
		_sync_weapon()
## (a player's own soldier) what he took from the barracks (Loadout), and what
## it makes of his pace on foot.
var loadout := PackedInt32Array()
var kit_pace := 1.0
var gun_override: Dictionary = {}:
	set(v):
		gun_override = v
		_sync_gunner()
		_sync_weapon()
## Bumped whenever a man joins or leaves the battle's list, or a squad or a
## side: while it holds, the army's men stand in the same squads in the same
## order, so the order of battle can keep the squads it gathered from them
## (HudOrbat._squads_by_sid) rather than walk every man ten times a second.
static var lineup_rev := 0
var sname := ""
var sid := 0:
	set(v):
		if v != sid:
			lineup_rev += 1
		sid = v
		body.sid = v
var squad: Squad = null:
	set(v):
		squad = v
		body.set_squad(v.body if v else null)
var life: int = Life.ALIVE:
	set(v):
		life = v
		body.life = v
var posture: int = Post.STAND:
	set(v):
		if v != posture:  # (most writes leave it as it was: no call to the table then)
			posture = v
			body.posture_now = v
var act: int = Act.IDLE:
	set(v):
		if v != act:  # (most writes leave it as it was: no call to the table then)
			act = v
			body.act_now = v
## What shows of him (F_*): his body works it out at the end of the tick.
var flags: int:
	get:
		return body.flags
	set(v):
		body.flags = v
var hp_frac := 1.0
var supp_net := 0.0
var ammo_frac := 1.0

var base_hp := 100.0
var times_downed := 0
var mag := 0:
	set(v):
		mag = v
		body.mag = v
var reserve := 0:
	set(v):
		reserve = v
		body.reserve = v
var frags := 0
var smokes := 0
var rockets := 0
var manpads := 0  # (host) shoulder-fired anti-aircraft missiles left (AirDefence)
var manpads_cd := 0.0
var drones_left := 0
var suppression: float:
	get:
		return body.suppression
	set(v):
		body.suppression = v
var bleed := 0.0:
	set(v):
		bleed = v
		body.bleed = v
var bleed_max := 45.0:
	set(v):
		bleed_max = v
		body.bleed_max = v
var loot := 0
## Who he is (Personality): one int, made once on the host and sent with his
## other properties, and unpacked into what his decisions read.
var pers := 0
var nerve := 0.0:
	set(v):
		nerve = v
		body.nerve = v
var drive := 0.0
var heart := 0.0
var disc := 0.0:
	set(v):
		disc = v
		body.disc = v
var temper := 0
var bg := 0
# (host) how much the fight has worn on him, 0..1: it eats into his nerve
var strain := 0.0:
	set(v):
		strain = v
		body.strain = v
var kills := 0  # (host) men he has put down
var buddy_id := -1  # (host) his friend in the squad (a man he's talked with in the quiet), -1 none
var fights := 0  # (host) firefights he has come through
var _fought := false  # (host) he's been in one since things were last quiet
var lost_in_fight := 0  # (host) friends killed beside him in it
var _fear_t := 0.0  # (host) no fear mark over him again before then
## (host) a nervous man's beat of hesitation before he moves out under fire
## (his body's: his walking step counts it down there)
var _hesit_t: float:
	get:
		return body.hesit_t
	set(v):
		body.hesit_t = v
var hesit_next := 0.0  # (host) no hesitating again before then
var mourn_id := -1  # (host) a friend killed beside him he means to go and see in the first quiet
var aid_by: Soldier = null  # (host) downed: an enemy medic patching him up (he holds his fire)
var mourn_order := 0  # (host) the squad's order count when he went to his friend
var mercy_done := false  # (host) a medic does it once a battle at most
var _vs := 0  # (host) his own little stream of random numbers (what he says, his incidents), off the battle's

# movement
var path := PackedVector3Array():
	set(v):
		path = v
		body.set_path(v)
## where he is on it (his body's: his ticks on the move walk it there)
var path_i: int:
	get:
		return body.get_path_i()
	set(v):
		body.path_i = v
var door_wait := 0.0  # stopped at a shut door: kicking it in, or opening it
var bt_clear := false  # (breach) clearing a house nobody's known to be in
var bt_nofrag := false  # (breach) going in without a grenade first
var door_kick := false
const LADDER_SECONDS := 4.0
## How far a man on the ground sees (Vision; up a tower further: Vantage.sight).
const SIGHT := 56.0
const GHILLIE_HIDE := 0.42
const GHILLIE_SHOT := 0.8
## A tripod gun: a burst from the hip at a man this near before it's set up
## (m), and how much surer it is from the hip than off the tripod.
const HIP_FIRE := 18.0
const HIP_ACC := 0.4
## The beaten zone a tripod gun sweeps when laid on an area (half-width and
## half-depth, m).
const BEATEN_W := 5.0
const BEATEN_D := 2.5
## How much sooner a sniper fires on a new mark with his spotter calling it.
const SPOTTED_AIM := 0.6
const LK_SUPPRESS := 12.0  # how long a tripod gun keeps firing on where men went to ground (s)
const FLANKED_DOT := -0.2  # fire from further round than this (cos) comes past his cover, not into it: well behind the line of his wall
const LADDER_EXIT_SECONDS := 1.4
const LADDER_TRANSFER_SECONDS := 0.8
var door_st: Structure = null
const DOOR_LOOK := 0.12  # s between his looks for a shut door in his way
var _door_t: float:
	get:
		return body.get_door_t()
	set(v):
		body.door_t = v
var goal := Vector3.ZERO
var goal_kind := "":
	set(v):
		goal_kind = v
		body.standing = false
var move_mode := 0:
	set(v):
		move_mode = v
		body.move_mode = v
var base_y := 0.0:
	set(v):
		base_y = v
		body.standing = false
var backwards := false:
	set(v):
		backwards = v
		body.backwards = v
var hold_pos := Vector3.ZERO
var hold_face := Vector3.FORWARD
var leash := 9.0
var vaulting := false
var _view_vault := false
var _view_vault_lift := 0.0
var _trench_step_hold := 0.0
## sliding into cover, and no new slide till slide_cd (his body's: his
## walking step keeps them)
var slide_t: float:
	get:
		return body.slide_t
	set(v):
		body.slide_t = v
var slide_cd: float:
	get:
		return body.slide_cd
	set(v):
		body.slide_cd = v
var _sep := Vector3.ZERO
## which way his last step went (his body's)
var _last_dir: Vector3:
	get:
		return body.last_dir
	set(v):
		body.last_dir = v

# cover
var cover_type: int = Cov.NONE:
	set(v):
		if v != cover_type:  # (most writes leave it as it was: no call to the table then)
			cover_type = v
			body.show_cover_type = v
var cover_pos := Vector3.ZERO:
	set(v):
		cover_pos = v
		body.standing = false
var at_cover := false:
	set(v):
		if v != at_cover:  # (most writes leave it as it was: no call to the table then)
			at_cover = v
			body.at_cover_now = v
var lean_dir := Vector3.ZERO:
	set(v):
		if v != lean_dir:  # (most writes leave it as it was: no call to the table then)
			lean_dir = v
			body.show_lean = v
var cover_threat := Vector3.FORWARD
var next_cover_eval := 0.0
# the fighting position he's at or going to (see Cover)
var cover_n := Vector3.ZERO:  # which way he faces across the barrier (zero: no barrier)
	set(v):
		if v != cover_n:  # (most writes leave it as it was: no call to the table then)
			cover_n = v
			body.show_cover_n = v
var cover_h := 0.0:  # how high the barrier is there (0: ground cover or none)
	set(v):
		if v != cover_h:  # (most writes leave it as it was: no call to the table then)
			cover_h = v
			body.show_cover_h = v
var cover_mat := -1:  # Cover.SOFT / MEDIUM / HARD / FORT, -1 none
	set(v):
		cover_mat = v
		body.standing = false
var cover_st: Structure = null
var cover_ai := -1
var blind := false:  # firing blind over the top, head down
	set(v):
		if v != blind:  # (most writes leave it as it was: no call to the table then)
			blind = v
			body.show_blind = v
var cov_net := 0  # clients: the cover byte (see cov_code)
var _peek_from := 0.0  # when he came up: a moment to find his target first
var _up_supp := 0.0  # suppression when he came up (drew fire: move along before coming up again)
var _stayed := false  # stayed up a little longer because nobody else was firing
var _watching := false  # up over the top keeping watch: nothing to shoot, nobody shooting at him
var _shifting := false  # moving along the barrier to a new spot
## the walking step's stuck watchdog: where it last saw him get somewhere,
## and for how long since (his body's)
var _stuck_p: Vector3:
	get:
		return body.stuck_p
	set(v):
		body.stuck_p = v
var _stuck_t: float:
	get:
		return body.stuck_t
	set(v):
		body.stuck_t = v
var _pose_dt := 0.0
var _pose_skip := 0
var view_lod: bool:
	get:
		return body.get_view_lod()
	set(v):
		body.set_view_lod(v)
## Seen from the command height a man is a dozen pixels tall, as dark as the
## shrubs round him, and a squad crossing a field reads as tufts of grass. RTS
## games draw their men larger the further off the camera is, and so does this
## view: full size at arm's length, growing to VIEW_GROW by the usual command
## height. That stays under a storey's ceiling (a 1.8 m man becomes 2.4 m), so
## no head comes through a roof. Only the picture grows: sight, cover and fire
## are the simulation's, and the man is the same size to them.
const VIEW_GROW := 1.35
const VIEW_GROW_NEAR := 25.0
const VIEW_GROW_FAR := 75.0
## How far a man reaches from his chest, drawn at his largest (m): out of the
## picture by less, his legs or his rifle may still be in it. Counted out of
## frame there, he lay at the picture's edge as the plain grey distant figure.
const VIEW_REACH := 2.0
var view_scale: float:
	get:
		return body.get_view_scale()
	set(v):
		body.set_view_scale(v)
## Whether _choose_view_lod found him near and in frame in this _view_process,
## and how far from the camera (m): _pose_due takes both rather than asking
## the camera again. Cleared when _view_process ends, so a man posed from his
## body's native frame (view_drawn alone) asks for himself.
var _view_framed := false
var _view_dist := 0.0
## FL_DEBUG_UNIT_VIEW=0: men drawn at their own size and colours, for before/after pictures.
static var view_plain := OS.get_environment("FL_DEBUG_UNIT_VIEW") == "0"
# test gallery: [posture, act, life, view speed] frozen
var debug_pose: Array = []:
	set(v):
		debug_pose = v
		body.frozen = not v.is_empty()
# the vehicle he's sitting in (untyped: may be freed)
var riding: Variant = null:
	set(v):
		riding = v
		body.riding = v != null
# A player's commander (Pilot, CommanderBody): the one man on the field a
# player moves with his own hands, not his brain.
# whose hands he's in (0: his own man; replicated as a property)
var ctl_peer := 0:
	set(v):
		ctl_peer = v
		body.ctl = v != 0
var ctl_in: PilotInput = null  # (host) what those hands are doing
var hide_model := false:  # (view) the player is looking through his eyes
	set(v):
		hide_model = v
		body.set_view_inside(v)
var view_muzzle: Node3D = null  # (view) then, the muzzle of the rifle drawn in front of his eyes (CommanderHands)
var ctl_starve := 0.0
var ctl_hits := 0  # (host) his player's rounds that have found a man (the hit marker on his glass)
var ctl_heads := 0  # those in the head
var ctl_kills := 0  # and the men they've put down
var ctl_news := false  # one of those has changed since his player was last told
var ctl_taps := 0  # (host) buttons pressed and let go between two ticks (PilotInput's)
var ctl_ads := 0.0  # (host) how far up his rifle is, 0 at the hip to 1 at his eye
var ctl_bloom := 0.0  # (host) how a burst has opened his fire from the hip (0 to 1)
var hop_h := 0.0  # (host) a jump: how high it has him off the ground (m)
var hop_v := 0.0  # and how fast he's going up (m/s)
var ctl_slide_t := 0.0  # (host) a slide on his hip out of a sprint: how long it has left (s)
var ctl_slide_dir := Vector3.ZERO  # and the way it carries him
var ctl_ran := false  # (host) he was sprinting last tick (a crouch now is a slide)
var detached := false  # under a direct order of his own until the squad is given one
# Coming down by parachute (Paradrop.fall flies him; clients know it by Act.CHUTE).
# (server) seconds since he left the aircraft (-1: not in the air)
var chute := -1.0:
	set(v):
		chute = v
		_sync_special()
var chute_v := Vector3.ZERO  # (server) how he's moving through the air
var chute_land := Vector3.ZERO  # (server) the clear spot he's steering for
# (server) seconds more on the ground getting out of his harness
var chute_cut := 0.0:
	set(v):
		chute_cut = v
		_sync_special()
var _canopy: Node3D  # (view) the canopy drawn over him
# The player's standing orders for him (given to him or to his whole squad).
# Stance: AUTO is his own judgement; otherwise he lies down, keeps low or stays
# up wherever he is. Fire discipline: FREE (fire at will), RETURN (only once
# he or his squad has been fired on) or HOLD (not a shot, grenade or rocket
# unless he's being overrun: an enemy within OVERRUN_R, or the one he was
# ordered to attack). His reflexes - diving from a grenade, hitting the dirt,
# hand to hand - are his own whatever he's told.
enum Stance {AUTO, PRONE, CROUCH, STAND}
enum Roe {FREE, RETURN, HOLD}
const OVERRUN_R := 15.0
const FIRED_ON_S := 10.0  # how long being shot at frees a "return fire" man's trigger
var stance: int = Stance.AUTO:
	set(v):
		stance = v
		body.standing = false
var roe: int = Roe.FREE:
	set(v):
		roe = v
		body.standing = false
var fired_on_t := -99.0  # the last round that cracked past him or hit him
# downtime
var calm_t := 0.0
var idle_act := 0:
	set(v):
		idle_act = v
		body.standing = false
var idle_until := 0.0
var idle_next := 0.0
var chat_with: Variant = null  # untyped: the other man may be freed
var banter_due: Array = []  # [time, text]: his lines still to come in a chat (SoldierDowntime)
var laugh_until := 0.0
var peek_up := false:
	set(v):
		if v != peek_up:  # (most writes leave it as it was: no call to the table then)
			peek_up = v
			body.show_peek = v
## how long his spell up or down behind his barrier has left (his body's, as fire_t)
var peek_t: float:
	get:
		return body.get_peek_now()
	set(v):
		body.peek_now = v

# combat
var target: Entity = null:
	set(v):
		if is_same(v, target):
			return  # (as after most looks round)
		target = v
		body.has_target = v != null
		body.set_mark((v as Soldier).body if v is Soldier else null, v if v is Vehicle or v is Structure else null)
		body.no_los_till = los_t if v != null and v == los_ent and not los_ok else -1.0
var forced_target: Entity = null:
	set(v):
		forced_target = v
		body.has_forced = v != null
# his own covering-fire task (his fire team is the base of fire)
var cf_until := 0.0:
	set(v):
		cf_until = v
		body.cf_until = v
var cf_pos := Vector3.ZERO
var fteam := 0  # which fire team he's in (0 Alpha, 1 Bravo)
var belts := 0  # an assistant gunner's: the gun's spare rounds he carries
var ghillie := false  # a sniper or spotter in his ghillie suit (see hide_k)
var set_up := 0.0  # a tripod gun's: how long it has been set up where he halted (s; 0 on the move)
var _aim_on: Entity = null  # a sniper's: the mark he's laying his sights on
var _aim_ready := 0.0  # (and when the shot will be ready)
static var _prone_shape: BoxShape3D
var _prone_query: PhysicsShapeQueryParameters3D
# (his last look for room to lie down, where he was and whether there was
# room, is his body's: SoldierBody.prone_room; how long it holds is its
# prone_check_t)
static var _prone_room_query: PhysicsShapeQueryParameters3D  # (the query every man's look shares)
var _prone_back_goal := Vector3.INF
var _prone_back_speed := 0.0
var _prone_settle := 0.0
var _prone_retry := 0.0
static var _prone_step_shape: CapsuleShape3D
var _prone_step_query: PhysicsShapeQueryParameters3D
# The physics fills these in place for every man's prone checks (they are only
# asked "anything there?" and "how far does it get?"), rather than each check
# handing back a new array.
static var _prone_overlap := PhysicsIntersectShapeResult3D.new()
static var _prone_sweep := PhysicsCastMotionResult3D.new()
## how fast he went last tick (his body's)
var motion_velocity: Vector3:
	get:
		return body.get_motion()
	set(v):
		body.motion = v
var _death_velocity := Vector3.ZERO
# last near miss: heads stay down a moment after the cracks stop
var _supp_t := -99.0:
	set(v):
		_supp_t = v
		body.supp_t = v
var _shuffle := false  # stepping aside to make room this tick
# (set it whole: only _scan fills it in place, and tells his body so)
var vis_targets: Array = []:
	set(v):
		vis_targets = v
		body.sees_any = not v.is_empty()
		body.sees_no_mark = false
var los_ok := false
var los_t := 0.0
var los_ent: Entity = null
## till his gun's next round (his body's: his ticks at a halt run it down there)
var fire_t: float:
	get:
		return body.get_fire_now()
	set(v):
		body.fire_now = v
var burst_left := 0
var load_step := ShellLoad.Step.NONE  # (a gun loaded a shell at a time) which part of it he's at
var load_stop := false  # and he's to leave it at that: his player wants to shoot
var reload_t: float:
	get:
		return body.get_reload_now()
	set(v):
		body.reload_now = v
var last_shot_t := -99.0:
	set(v):
		if v != last_shot_t:  # (most writes leave it as it was: no call to the table then)
			last_shot_t = v
			body.last_shot_now = v
var grenade_cd := 0.0
var rocket_cd := 0.0
var drone_cd := 4.0
var reveal_t := 0.0
var melee_cd := 0.0
var scav_t := 0.0
var _scrounges_at := 0  # with fewer rounds than this he looks for more (SoldierSupply.scavenge)
var resupply_t := 0.0
var think_t: float:
	get:
		return body.think_t
	set(v):
		body.think_t = v
var _path_pending := false:
	set(v):
		_path_pending = v
		body.pending = v
var _path_revision := 0
## where he last asked for a route from ground a building stands on (see
## _plan_again), the ground and danger as they were then, and when
var _walled_in_at := Vector3.INF
var _walled_in_ground := -1
var _walled_in_danger := -1
var _walled_in_t := -INF
## (walled in, the ground unchanged) How long he waits before asking again
## only because his side's picture of the danger has moved on.
const WALLED_IN_DANGER_WAIT := 10.0
## Marching in formation, his squad nudges his pace to keep his place: a
## little quicker when he's dropped behind it, a little slower when he's
## got ahead (see SquadMarch.follow_tick). It lapses unless renewed.
var pace := 1.0
var pace_until := -1.0
var scan_n := 0
var say_cd: float:
	get:
		return body.say_cd
	set(v):
		body.say_cd = v
var scream_t := 0.0
var pistol_t := 0.0
var crawl_t := 0.0
var flinch_t := 0.0:
	set(v):
		flinch_t = v
		body.flinch_t = v
var dazed_t := 0.0:
	set(v):
		dazed_t = v
		body.dazed_t = v
var dive_t := 0.0:
	set(v):
		dive_t = v
		body.dive_t = v
var dive_dir := Vector3.ZERO
var act_t := 0.0:
	set(v):
		act_t = v
		body.act_t = v
var act_kind := ""
var act_data: Dictionary = {}
var fling_v := Vector3.ZERO
var _hit_dir := Vector3.ZERO  # the last thing that hit him, for how he falls
var _hit_kind := ""
var shot_in_head := false  # the last round that hit him did (a player's own, aimed there)
var _posed_ms := 0  # when his own model was last posed (drawing only)
var flinging := false:
	set(v):
		flinging = v
		_sync_special()
var _sector := Vector3.ZERO  # where he watches at a halt (zero: not on a war footing)
var seen_grenades := {}
var heard_drones := {}
var low_ammo_said := false
var out_said := false
var drone_ctrl: Drone = null
var build_snd_t := 0.0
var throw_kind := "frag"
var mortar_rounds := 0
var mortar_cd := 0.0
var hit_dirt_t: float:
	get:
		return body.hit_dirt_t
	set(v):
		body.hit_dirt_t = v
var fire_flee_t := 0.0  # (host) not shouting about the heat again before then (SoldierReflexes.flee_fire)
var _gy: float:
	get:
		return body.get_gy()
	set(v):
		body.gy = v
var _gy_t: float:
	get:
		return body.get_gy_t()
	set(v):
		body.gy_t = v
# where he stood when he found it, and the ground's TerrainMap.heights_rev then
# (-1: look again, as by trench works, whose floor rises and falls as they're dug)
var _gy_x := 0.0
var _gy_z := 0.0
var _gy_rev: int:
	get:
		return body.get_gy_rev()
	set(v):
		body.gy_rev = v
# the behaviour tree (see SoldierBrain)
var bt_path := ""  # the leaf that last acted
var bt_cd := {}
var bt_g: Projectile = null  # the grenade he's reacting to
var bt_breach: Array = []  # [house, opening, enemy] he could clear
var bt_house: Structure = null
var bt_door: Array = []  # [wall, centre, outward normal, is a door]
var bt_next_breach := 0.0
var bt_cook_t0 := -1.0
var bt_breach_g: Projectile = null
var bt_wait := 0.0
var task_pos2 := Vector3.ZERO
var bt_reordered := false  # given a new order mid-breach: rejoin rather than go in
# sprinting, rushing and dragging men wear it down; rest brings it back
var stamina: float:
	get:
		return body.stamina
	set(v):
		body.stamina = v

# tasks
var task := "":
	set(v):
		task = v
		body.on_task = not v.is_empty()
		body.work = _work_of(v)
var task_ent: Entity = null
var task_ent2: Entity = null
var task_phase := 0
var task_t := 0.0
var task_pos := Vector3.ZERO
var is_front := false
var dragged_by: Soldier = null
var doing := 0:  # activity code shown to players (see DOING)
	set(v):
		if v != doing:  # (most writes leave it as it was: no call to the table then)
			doing = v
			body.doing = v
var doing_ent := 0:  # entity the activity refers to (patient, casualty, weapon)
	set(v):
		if v != doing_ent:  # (most writes leave it as it was: no call to the table then)
			doing_ent = v
			body.doing_ent = v
var rescue_claimed: Soldier = null
var carried_by: Array = []:
	set(v):
		carried_by = v
		body.standing = false
var stretcher_claimed := false
var downed_t := 0.0
var captor: Soldier = null
var hidden_t := 0.0
var hidden_reason := ""
var hidden_in: Structure = null
var tent_dead := false
var home: Structure = null
var dead_t := 0.0
const DEAD_LIFE := 300.0  # s a body lies before it's taken away (sooner past Leftovers.MAX_BODIES)
var mounted: Structure = null:
	set(v):
		mounted = v
		body.mounted = v != null
		body.show_nest = v != null and v.skind in _MG_NESTS
var perch := -1  # (a man up a tower: Vantage) his place up there
# (coming down a tower) the tower, the place he left, the climb left
var _down: Structure = null:
	set(v):
		_down = v
		_sync_special()
var down_i := 0
var down_t := 0.0
var pit_aim := Vector3.INF
var pit_kind := "he"
var pit_fm: Array = []  # the fire mission the round being laid belongs to (Combat.fire_mortar)
var pit_delay := 5.0
var mount_target: Vehicle
var mount_scan_t := 0.0
var intel_left := 0
var intel_t := 0.0
var prison_dest: Structure = null

# view: what a frame keeps from the last is in his row, where most men's frames
# are run without this script (SoldierBody.view_men, as _view_process here)
var model: SoldierModel:
	set(v):
		model = v
		body.set_view_model(v)
var _last_view_pos: Vector3:
	get:
		return body.get_last_view()
	set(v):
		body.set_last_view(v)
var _view_speed: float:
	get:
		return body.get_view_speed()
	set(v):
		body.set_view_speed(v)
var _vis: bool:
	get:
		return body.get_view_shown()
	set(v):
		body.set_view_shown(v)
# where his body is drawn, the way it faces, and where that is from his node
var _body_pos: Vector3:
	get:
		return body.get_body_pos()
	set(v):
		body.set_body_pos(v)
var _body_yaw: float:
	get:
		return body.get_body_yaw()
	set(v):
		body.set_body_yaw(v)
var body_offset: Transform3D:
	get:
		return body.get_body_offset()
	set(v):
		body.set_body_offset(v)
# (a body at rest) until his next look
var _corpse_t: float:
	get:
		return body.get_corpse_t()
	set(v):
		body.set_corpse_t(v)


func ekind() -> String:
	return "soldier"


func _update_doing() -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_update_doing_work()
	if stamp:
		world.detail("_update_doing", stamp)


func _update_doing_work() -> void:
	doing_ent = 0
	var d := 0
	match life:
		Life.DOWNED:
			d = 27 if dragged_by != null or not carried_by.is_empty() else (18 if act == Act.CRAWL else 17)
			if act == Act.PISTOL:
				d = 26
		Life.SURRENDER:
			d = 19
		Life.CAPTIVE:
			d = 20
		Life.HIDDEN:
			d = 22
		Life.DEAD:
			d = 0
		_:
			# (most men are on no task, and standing, walking or running: each case of
			# a match is a test of its own, so the long lists are passed over whole)
			if task != "":
				match task:
					SoldierTask.HEAL:
						d = 9
					SoldierTask.RESCUE:
						d = 10
					SoldierTask.STRETCHER:
						d = 11
					SoldierTask.BUILD:
						d = 12
					SoldierTask.DEMOLISH:
						d = 55
					SoldierTask.MOURN:
						d = 56
					SoldierTask.FEED:
						d = 57
					SoldierTask.AID:
						d = 58
					SoldierTask.MAN:
						d = 13
					SoldierTask.RETREAT:
						d = 14
					SoldierTask.RESUPPLY:
						d = 15
					SoldierTask.ESCORT, SoldierTask.CAPTOR:
						d = 16
					SoldierTask.LIMP:
						d = 21
					SoldierTask.TUNNEL:
						d = 22
					SoldierTask.PILOT:
						d = 23
					SoldierTask.GRENADE_PICKUP:
						d = 31
					SoldierTask.SMOTHER:
						d = 45
					SoldierTask.GKICK:
						d = 46
					SoldierTask.BREACH:
						d = 48 if task_phase <= 1 else 47
				if d in _DOINGS_AT_ENTITY:
					doing_ent = task_ent.eid if task_ent and not task_ent.gone else 0
				elif d == 13:
					doing_ent = mounted.eid if mounted else (task_ent.eid if task_ent and not task_ent.gone else 0)
			if act > Act.RUN and (d == 0 or d == 13):
				match act:
					Act.SHOOT:
						if d == 13:
							pass
						elif posture in _LEANS:
							d = 33
						elif blind:
							d = 43
						elif _over():
							d = 42
						else:
							d = 3
					Act.RELOAD:
						d = 6
					Act.THROW:
						d = 7
					Act.MELEE:
						d = 24
					Act.LAUNCH:
						d = 29
					Act.VAULT, Act.CLIMB:
						d = 30
					Act.DIVE, Act.SLIDE:
						d = 34
					Act.DAZED, Act.FLUNG:
						d = 28
					Act.IDLE_CHAT:
						d = 35
						doing_ent = chat_with.eid if chat_with != null and is_instance_valid(chat_with) else 0
					Act.IDLE_LAUGH, Act.IDLE_SMOKE, Act.IDLE_SIT, Act.IDLE_STRETCH, Act.IDLE_CHECK, Act.IDLE_LOOK:
						d = 36 + (act - Act.IDLE_LAUGH)
					Act.KICK:
						d = 46
					Act.COOK:
						d = 49
					Act.WINDED:
						d = 51
					Act.CHUTE:
						d = 53
					Act.ROPE:
						d = 54
			if d == 0:
				if body.hit_dirt_t > 0.0 and act != Act.DIVE:
					d = 50
				elif (flags & F_PINNED) != 0:
					d = 5
				elif (flags & F_NOAMMO) != 0:
					d = 25
				elif (flags & F_SUPP) != 0:
					d = 4
				elif goal_kind == MoveGoal.COVER and is_moving() and _shifting:
					d = 44
				elif squad and squad.ambush and _target_valid(target):
					d = 52
				elif act == Act.RUN:
					d = 2
				elif act == Act.WALK:
					d = 1
				elif cover_type == Cov.HIDE:
					d = 32
				elif cover_type != Cov.NONE:
					d = 8
	doing = d
	body.set_label(d if doing_ent == 0 else -1)


## Activity text for labels ("Bandaging Doyle"), using the replicated code.
func doing_text() -> String:
	if doing <= 0 or doing >= DOING.size():
		return ""
	var t: String = DOING[doing][0]
	if t.contains("%s"):
		var e: Entity = world.entity(doing_ent) if doing_ent != 0 else null
		var nm := "a casualty" if doing != 13 else "gun"
		if e is Soldier:
			nm = (e as Soldier).sname
		elif e is Structure:
			nm = Defs.BUILDINGS[(e as Structure).skind].name if Defs.BUILDINGS.has((e as Structure).skind) else "gun"
		t = t % nm
	return t


func doing_cat() -> String:
	return DOING[doing][1] if doing > 0 and doing < DOING.size() else "idle"


func display_name() -> String:
	return "%s %s" % [udef.get("name", "Soldier"), sname]


func apply_props(d: Dictionary) -> void:
	if d.has("utype"):
		utype = d.utype
	if d.has("team"):
		team = d.team
	if d.has("owner"):
		owner_peer = d.owner
	if d.has("pos"):
		position = d.pos
		net_pos = d.pos
	if d.has("yaw"):
		rotation.y = d.yaw
		net_yaw = d.yaw
	if d.has("name"):
		sname = d.name
	if d.has("squad"):
		sid = d.squad
	if d.has("max_hp"):
		max_hp = d.max_hp
	if d.has("life"):
		life = d.life
	if d.has("posture"):
		posture = d.posture
	if d.has("dpose"):
		debug_pose = d.dpose
	if d.has("stance"):
		stance = d.stance
	if d.has("roe"):
		roe = d.roe
	if d.has("chute"):
		chute = 0.0  # (server) spawned in the air, out of an aircraft's door
	if d.has("pers"):
		pers = int(d.pers)
		_unpack_pers()
	if d.has("kit"):
		loadout = d.kit
	if d.has("ctl"):
		ctl_peer = int(d.ctl)
		if world and world.pilot:
			# (once he's on the field: a new man's properties come before he does)
			world.pilot.body_changed.call_deferred(self)


func get_props() -> Dictionary:
	var d := {"utype": utype, "team": team, "owner": owner_peer, "pos": position, "yaw": rotation.y, "name": sname,
		"squad": sid, "max_hp": max_hp, "life": life, "posture": posture, "stance": stance, "roe": roe, "pers": pers}
	if not loadout.is_empty():
		d["kit"] = loadout
	if ctl_peer != 0:
		d["ctl"] = ctl_peer
	return d


func _init() -> void:
	body.set_me(self)
	_sync_body()


## Every copy on his body at once (the fields' own setters keep them so).
func _sync_body() -> void:
	body.eid = eid
	body.frozen = not debug_pose.is_empty()
	body.life = life
	body.posture = posture
	body.team = team
	body.posture_now = posture
	body.at_cover_now = at_cover
	body.last_shot_now = last_shot_t
	body.on_task = not task.is_empty()
	body.ctl = ctl_peer != 0
	body.mounted = mounted != null
	body.riding = riding != null
	body.has_target = target != null
	body.has_forced = forced_target != null
	body.sees_any = not vis_targets.is_empty()
	for f: String in ["nerve", "disc", "strain", "cf_until", "flinch_t", "dazed_t", "dive_t", "act_t"]:
		body.set(f, get(f))
	_push_own()
	body.supp_t = _supp_t
	body.near_d2 = _near_d2
	body.set_squad(squad.body if squad else null)
	body.move_mode = move_mode
	body.work = _work_of(task)
	body.mag = mag
	body.reserve = reserve
	body.act_now = act
	body.hp = hp
	body.max_hp = max_hp
	body.vis_mask = vis_mask
	for f: String in ["bleed", "bleed_max", "sid", "doing", "doing_ent"]:
		body.set(f, get(f))
	_sync_gunner()
	_sync_weapon()
	_sync_special()


func _sync_gunner() -> void:
	body.gunner = not gun_override.is_empty() or is_mg


## What a task asks of his breath, for his body: 2 heavy going even at a
## halt (a stretcher), 1 heavy going on the move, 0 nothing much.
static func _work_of(t: String) -> int:
	return 2 if t == SoldierTask.STRETCHER else (1 if t in _TASKS_HEAVY_WORK else 0)


## When he is low on rounds, for his flags (-1: his gun never runs dry), and
## how far it reaches (as _weapon_tick_work tests his squad's covering fire;
## -1 with none).
func _sync_weapon() -> void:
	var w := cur_weapon()
	var ammo := float(w.get("ammo", 9999))
	body.ammo_low = int(ammo * 0.3) if not w.is_empty() and int(ammo) < 9000 else -1
	body.reach = -1.0 if w.is_empty() else float(w.range) * 1.1
	body.ammo_full = -1.0 if w.is_empty() or int(ammo) >= 9000 else ammo
	body.deploys = w.has("deploy")
	var own := int(wdef.get("ammo", 9999))
	_scrounges_at = int(own * 0.65) if own < 9000 else 0


func _sync_special() -> void:
	body.special = roped != null or chute >= 0.0 or chute_cut > 0.0 or flinging or _down != null


## What his own tick changes on nearly every tick goes to his body once, at
## the end of it (a setter on each would cost more than the copy saves).
## (`end`, `dt` and `now`, the battle's clock: at the end of his tick, see
## _posture_sanity)
func _push_own(end := 0, dt := 0.0, now := 0.0) -> int:
	return body.own(posture, cover_type, cover_mat, door_wait, last_shot_t, position, act,
			int(at_cover) | int(peek_up) << 1 | int(vaulting) << 2
			| int(_prone_back_goal != Vector3.INF or _prone_settle > 0.0) << 3 | int(blind) << 4 | int(cover_h > 0.0) << 5
			| end, dt, now)



func _ready() -> void:
	super()
	if world and world.soldier_view and world.entities.get(eid) == self:
		set_process(false)


## The weapon of his trade, with what he hung on it if he's a player's own
## (Loadout).
func own_weapon() -> Dictionary:
	var w: Dictionary = Defs.WEAPONS.get(udef.weapon, {})
	return w if loadout.is_empty() else Loadout.weapon(udef.weapon, w, loadout)


func on_spawned() -> void:
	udef = Defs.UNITS[utype]
	wdef = own_weapon()
	if not loadout.is_empty():
		kit_pace = Loadout.share(udef.weapon, loadout, "pace")
	if srv:
		if chute < 0.0 and world.water and world.water.too_deep(position):
			position = world.nav.nearest_walkable(position)
			position.y = world.ground_y(position)
		var armor := world.rules.has_upgrade(team, "armor")
		base_hp = float(udef.hp) * (1.2 if armor else 1.0)
		if not loadout.is_empty():
			base_hp = maxf(base_hp + Loadout.number(udef.weapon, loadout, "hp", 0.0), 1.0)
		max_hp = base_hp
		hp = max_hp
		if not wdef.is_empty():
			mag = int(wdef.mag)
			reserve = int(wdef.ammo) - mag
		frags = int(udef.frags) + (1 if world.rules.has_upgrade(team, "grenades") and not is_bearer() else 0)
		if not loadout.is_empty():
			frags = int(Loadout.number(udef.weapon, loadout, "frags", frags))
		smokes = int(udef.smokes)
		rockets = int(udef.get("rockets", 0))
		manpads = int(udef.get("manpads", 0))
		mortar_rounds = int(udef.get("mortar", 0))
		drones_left = int(udef.get("drones", 0))
		belts = int(udef.get("belts", 0))
		ghillie = bool(udef.get("ghillie", false))
		body.think_t = world.rng.randf() * 0.3
		# (his "doing" label, which only the players see, comes due on a tick
		# of his own among eight: all on one tick, they made it four times a
		# second about 8 ms heavier in a 480-man fight. From his eid, not the
		# dice, so the battle's draws are left as they were)
		body.doing_t = float(eid % 8) / 30.0
		if pers == Personality.NONE and not Personality.off:
			pers = Personality.roll(int(world.settings.get("seed", 1)), eid, team)
			_unpack_pers()
		hold_pos = position
		hold_face = Defs.dir_of(rotation.y)
	net_pos = position
	net_yaw = rotation.y
	net_init = true
	if world.has_view:
		_last_view_pos = position


func is_bearer() -> bool:
	return udef.get("bearer", false)


func is_moving() -> bool:
	return body.get_moving()


func cur_weapon() -> Dictionary:
	return gun_override if not gun_override.is_empty() else wdef


func total_ammo() -> int:
	return mag + reserve


func sight_range() -> float:
	if mounted and task_phase == 2:
		if mounted.skind == StructureKind.WATCHTOWER:
			return 75.0
		if perch >= 0:
			return Vantage.sight_from(mounted)
	return float(udef.get("sight", SIGHT))


## How near the enemy has to come to make him out, as a share of how far they
## see: a man lying still and quiet in cover or flat on the ground is seen at
## 0.7 of it, a sniper's pair in their ghillies at GHILLIE_HIDE (and at
## GHILLIE_SHOT once a shot has gone off, if they keep still).
func hide_k() -> float:
	var still := not is_moving()
	if world.time - last_shot_t > 8.0 and still and (at_cover or posture == Post.PRONE):
		return GHILLIE_HIDE if ghillie else 0.7
	if still and ghillie:
		return GHILLIE_SHOT
	return 1.0


func say(text: String, force := false) -> void:
	if body.say_cd > 0.0 and not force:
		return
	body.say_cd = 2.6
	world.say(self, text)


func _pick(arr: Array) -> String:
	return arr[world.rng.randi() % arr.size()]


func _unpack_pers() -> void:
	nerve = Personality.axis(pers, 0)
	drive = Personality.axis(pers, 1)
	heart = Personality.axis(pers, 2)
	disc = Personality.axis(pers, 3)
	temper = Personality.temper_of(nerve, drive, heart, disc)
	bg = Personality.bg_of(pers)
	_vs = (pers ^ (eid * 40503)) & 0xFFFFFFFF
	if _vs == 0:
		_vs = 1


## His own random numbers (32 bits): what he says and his small incidents,
## seeded with him, so they never shift the battle's own stream.
func vrand() -> int:
	_vs = Personality._mix(_vs)
	return _vs


## A line for the moment from the usual ones and his own, picked with the
## battle's random number as the old line was (the stream runs on unchanged).
func line(moment: int, usual: Array) -> String:
	return Personality.line(self, moment, usual, world.rng.randi())


## Saying something new (a moment that had no line before): picked off his
## own stream, so the battle's runs on as it did.
func remark(moment: int, usual: Array = [], force := false, who := "") -> void:
	if body.say_cd > 0.0 and not force:
		return
	var t := Personality.line(self, moment, usual, vrand())
	if t != "":
		say(Personality.named(t, who), force)


## His nerve as it stands: what he was born with, less what the fight has
## taken out of him.
func nerve_now() -> float:
	return nerve - strain * 0.8


# --- geometry helpers ------------------------------------------------------------

func eye_pos() -> Vector3:
	if posture == Post.STAND and mounted and mounted.variant == 1 and mounted.skind in _MG_NESTS:
		return position + Vector3(0, 1.62, 0)  # on the fire step, sighting along the gun
	if _over() and peek_up and not blind:
		return position + cover_n * 0.12 + Vector3(0, cover_h + 0.13, 0)  # just over the top
	match posture:
		Post.CROUCH:
			return position + Vector3(0, 1.25 if (mounted and mounted.skind in _MG_NESTS) else 0.95, 0)
		Post.PRONE:
			return position + Vector3(0, 0.32, 0)
		Post.LEAN_L, Post.LEAN_R:
			return position + lean_dir * 0.75 + Vector3(0, 1.45, 0)
	if life == Life.DOWNED:
		return position + Vector3(0, 0.4, 0)
	return position + Vector3(0, 1.5, 0)


## The eye the soldier would shoot from (peeking over low cover or around a corner).
func scan_eye() -> Vector3:
	if life == Life.DOWNED:
		return position + Vector3(0, 0.4, 0)
	if _over():
		return position + cover_n * 0.12 + Vector3(0, cover_h + 0.13, 0)
	if at_cover and cover_type == Cov.LOW:
		return position + Vector3(0, 1.5 if cover_h <= 0.0 and posture == Post.STAND else 1.0, 0)
	if at_cover and cover_type == Cov.LEAN:
		return position + lean_dir * 0.75 + Vector3(0, 1.45, 0)
	return eye_pos()


func exposed_points() -> Array:
	if life == Life.DOWNED or life == Life.DEAD:
		return [position + Vector3(0, 0.22, 0)]
	if _over():
		if peek_up and not blind:
			# only his head and shoulders show over the top
			var up := position + cover_n * 0.1
			return [up + Vector3(0, cover_h + 0.1, 0), up + Vector3(0, cover_h + 0.26, 0)]
		if posture == Post.PRONE:
			return [position + Vector3(0, 0.22, 0)]
		if Cover.stance(cover_h) == Cover.KNEEL:
			return [position + Vector3(0, cover_h - 0.34, 0), position + Vector3(0, cover_h - 0.16, 0)]
	match posture:
		Post.CROUCH:
			if mounted and mounted.skind in _MG_NESTS:
				return [position + Vector3(0, 1.15, 0), position + Vector3(0, 1.35, 0)]
			return [position + Vector3(0, 0.8, 0), position + Vector3(0, 1.05, 0)]
		Post.PRONE:
			return [position + Vector3(0, 0.25, 0)]
		Post.LEAN_L, Post.LEAN_R:
			return [position + lean_dir * 0.65 + Vector3(0, 1.45, 0)]
	return [position + Vector3(0, 1.3, 0), position + Vector3(0, 1.6, 0)]


func center_point() -> Vector3:
	match posture:
		Post.PRONE:
			return position + Vector3(0, 0.25, 0)
		Post.CROUCH:
			return position + Vector3(0, 0.75, 0)
	if life != Life.ALIVE and life != Life.SURRENDER and life != Life.CAPTIVE:
		return position + Vector3(0, 0.2, 0)
	return position + Vector3(0, 1.1, 0)


func hit_factor() -> float:
	var f := 1.0
	match posture:
		Post.CROUCH:
			f = 0.5 if (mounted and mounted.skind in _MG_NESTS) else 0.75
		Post.PRONE:
			f = 0.45
		Post.LEAN_L, Post.LEAN_R:
			f = 0.26  # half his head, a shoulder and the rifle round the corner
		Post.STAND:
			if at_cover and cover_type == Cov.LOW and not is_moving():
				f = 0.45  # popped up over cover: only head and shoulders show
	if _over() and peek_up and not blind:
		f = 0.3  # head and shoulders over the top, the weapon rested on it
	if life == Life.DOWNED:
		f = 0.5
	elif is_moving():
		# a man dashing from cover to cover is a hard target ("I'm up, he sees me, I'm down")
		f *= 0.5 if move_mode >= 2 else (0.65 if move_mode == 1 else 0.85)
	if world.in_trench(position) and life == Life.ALIVE:
		f *= 0.55  # dug into a trench: a head and a rifle over the parapet
	return f


## At a fighting position on a barrier he fights over (not just ground cover).
func _over() -> bool:
	return at_cover and cover_type == Cov.LOW and cover_h > 0.0 and mounted == null


## The posture for fighting over a barrier this high: lying behind a low lip,
## kneeling behind sandbags or a car, standing behind a chest-high wall - and
## when he ducks, low enough that it covers him.
func _over_post(up: bool) -> int:
	match Cover.stance(cover_h):
		Cover.PRONE:
			return Post.PRONE
		Cover.KNEEL:
			return Post.CROUCH if up or cover_h >= 0.8 else Post.PRONE
	return Post.STAND if up else Post.CROUCH


func _clear_cover() -> void:
	cover_n = Vector3.ZERO
	cover_h = 0.0
	cover_mat = -1
	cover_st = null
	cover_ai = -1
	blind = false
	_shifting = false


## Sent to clients for the pose: the barrier's height in 4 cm steps (bits
## 0-5) and how he's using it (bits 6-7: 1 behind it, 2 firing blind over it).
func cov_code() -> int:
	if not at_cover or cover_h <= 0.0 or mounted != null or is_moving():
		return 0
	var c := clampi(int(round(cover_h / 0.04)), 1, 63)
	return c | ((2 if blind else 1) << 6)


func _cov_seen() -> int:
	if debug_pose.size() > 5:
		return int(debug_pose[5])  # test gallery
	return cov_code() if srv else cov_net


func cover_h_view() -> float:
	var c := _cov_seen()
	return float(c & 63) * 0.04 if (c >> 6) != 0 else 0.0


func blind_view() -> bool:
	return (_cov_seen() >> 6) == 2


## "Cover me!": the nearest man down behind the same stretch of cover comes
## up to keep the fire going while this one changes magazines.
func _call_cover() -> void:
	if squad == null or vis_targets.is_empty():
		return
	for m in squad.members:
		if m == self or m.life != Life.ALIVE or not m.at_cover or m.peek_up or m.reload_t > 0.0 or m.task != "":
			continue
		if Defs.flat(m.position - position).length() > 10.0:
			continue
		m.peek_t = minf(m.peek_t, 0.2)
		if world.rng.randf() < 0.45:
			m.say(_pick(Barks.COVERING))
		return


## Is a squad mate near him up and firing? (Then he can afford to duck, reload
## or move; if nobody is, he stays up a little longer to keep the fire going.)
func _buddy_up() -> bool:
	if squad == null:
		return false
	for m in squad.members:
		if m == self or m.life != Life.ALIVE or Defs.flat(m.position - position).length() > 14.0:
			continue
		if (m.at_cover and m.peek_up) or world.time - m.last_shot_t < 0.6:
			return true
	return false


## Duck down, then come up somewhere else along the same barrier: a man who
## pops up in the same spot twice gets shot. At the corner of a tall wall,
## that's the other corner, behind the wall all the way.
func _shift_along() -> bool:
	var st := cover_st
	if st == null or st.gone or cover_ai < 0:
		return false
	var edge := cover_type == Cov.LEAN
	var best := -1
	var bd := 9.0
	for j in st.anc_p.size():
		if j == cover_ai or st.anc_n[j].dot(cover_n) < 0.9:
			continue
		var k: int = st.anc_k[j]
		if k == Cover.STACK or (k == Cover.OVER) == edge or (edge and k == Cover.SHELTER):
			continue
		var q: Vector3 = st.anc_p[j]
		var d := Defs.flat(q - position).length()
		if d < 0.8 or d > (8.5 if edge else 3.0) or not Cover.reachable(world, q) or world.combat._claimed(q, self):
			continue
		if d < bd:
			bd = d
			best = j
	if best < 0:
		return false
	cover_ai = best
	cover_pos = st.anc_p[best]
	cover_h = st.anc_h[best]
	if edge:
		var kb: int = st.anc_k[best]
		lean_dir = cover_n.cross(Vector3.UP) * (1.0 if kb == Cover.EDGE_R else -1.0)
	at_cover = false
	peek_up = false
	_shifting = true
	go_to(cover_pos, "cover", 0)
	world.stat("shift_along")
	return true


func _face(dir: Vector3, dt: float, rate := 9.0) -> void:
	if dir.length_squared() < 0.0001:
		return
	if mounted != null and not mounted.gone and mounted.skind in _CREWED_POSTS and Defs.flat(position - mounted.mount_pos()).length() < 0.8:
		var limit := deg_to_rad(float({"mg_nest": 55.0, "hmg_nest": 35.0, "mortar_pit": 12.0, "at_post": 20.0}[mounted.skind]))
		rotation.y += clampf(wrapf(Defs.yaw_of(dir) - rotation.y, -PI, PI), -limit * dt, limit * dt)
	else:
		rotation.y = lerp_angle(rotation.y, Defs.yaw_of(dir), 1.0 - exp(-dt * rate))


func _face_now(dir: Vector3) -> void:
	if dir.length_squared() > 0.0001:
		rotation.y = Defs.yaw_of(dir)


func _threats() -> Array:
	var out := []
	if squad:
		out = squad.threat_points(position, 3)
	if out.is_empty():
		out.append(hold_pos + hold_face * 40.0 + Vector3(0, 1.5, 0))
	return out


func _threat_dir(threats: Array) -> Vector3:
	var d := Vector3.ZERO
	var here := position
	for t: Vector3 in threats:
		var to := t - here
		to.y = 0.0
		d += to.normalized()
	if d.length() < 0.01:
		return hold_face
	return d.normalized()


func _danger() -> bool:
	return body.get_suppression() > 5.0 or not vis_targets.is_empty() or (squad != null and squad.in_combat())


# --- main loop -------------------------------------------------------------------

func sim(dt: float) -> void:
	_push_own()
	sim_after_upkeep(dt, body.upkeep_one(dt, world.time))
	body.finish_one(world.time)


## The rest of his tick, after his upkeep (SoldierBody.upkeep_one, or the
## world's pass over all the men at once): `bits` 1 his tick runs (0: he's
## settled, see _settled_tick), 2 his "doing" label is due.
func sim_after_upkeep(dt: float, bits: int) -> void:
	var motion_start := position
	if not debug_pose.is_empty():
		posture = int(debug_pose[0])
		act = int(debug_pose[1])
		life = int(debug_pose[2])
		flags = int(debug_pose[4]) if debug_pose.size() > 4 else 0
		return
	if bits & 2:
		_update_doing()
	if not bits & 1:
		motion_velocity = Vector3.ZERO  # (where he stands his body noted as it settled him)
		return
	if roped != null:
		_rope_hang()
	elif chute >= 0.0 or chute_cut > 0.0:
		Paradrop.fall(self, dt)  # under his canopy, or just down and getting out of it
	elif flinging:
		SoldierWounds.fling_tick(self, dt)
	else:
		match life:
			Life.ALIVE:
				_alive(dt)
			Life.DOWNED:
				SoldierWounds.downed_tick(self, dt)
			Life.DEAD:
				_dead(dt)
			Life.SURRENDER, Life.CAPTIVE:
				SoldierCaptivity.captive_tick(self, dt)
			Life.HIDDEN:
				SoldierShelter.hidden_tick(self, dt)
	if _ended:
		_ended = false
		return
	motion_velocity = ((position - motion_start) / maxf(dt, 0.001)).limit_length(15.0)
	_posture_sanity(dt)  # (and his body works out his flags once every man has had his tick)


## The rest of a tick his body ran the start of (SoldierBody.run_men): he has
## stood and turned where he was to, or taken his step (`moving`), and it's his
## weapon that needs his script.
func sim_from_weapon(dt: float, moving: bool) -> void:
	_shuffle = false  # (his body doesn't step aside for him)
	_arms_tick_work(body.get_rest_dt(), moving)
	_tick_over(dt)


## The same, from what the step his body has just taken came to (as walk's answer).
func sim_from_walk(dt: float) -> void:
	var fight_dt: float = body.get_rest_dt()
	_fight_from(fight_dt, _walked(body.get_walked(), fight_dt, _speed(), false))
	_tick_over(dt)


func _tick_over(dt: float) -> void:
	motion_velocity = ((position - body.get_stood_from()) / maxf(dt, 0.001)).limit_length(15.0)
	_posture_sanity(dt)


## What his body changed of him in a tick it ran whole (SoldierBody.run_men):
## `holds` is his posture, his act, and whether he comes down off his barrier
## and stops firing blind.
func stood(holds: int) -> void:
	posture = holds & 7
	act = holds >> 3 & 0xff
	if holds & 2048:
		peek_up = false
	if holds & 4096:
		blind = false


## A man settled where he is (at a halt, on no task, nothing on his hands)
## whose fight tick is skipped this tick (see _fight_dt), and who isn't due
## to think either, has nothing else to do this tick: he gets his breath back
## and his timers run down, and his upkeep (deep water, posture, flags) waits
## for his next full tick. Most men in a firefight are settled like this on
## any given tick. (SoldierBody.upkeep_one decides it, and runs it.)
func _settled_tick(dt: float) -> bool:
	_push_own()
	if not body.settled_tick(dt, world.time):
		return false
	motion_velocity = Vector3.ZERO
	return true


## Nobody glides across the ground: a man who is moving is on his feet (or
## crawling, deliberately) and moving his legs. At the end of his tick, with
## what his tick changed going to his body: a man lying down is checked for
## room to lie there (a physics query), and his body works out what he's doing
## (where _fight_tick_work left that to it) and checks the rest against how
## far he went (SoldierBody.own, OWN_END).
func _posture_sanity(dt: float) -> void:
	var end := OWN_END | _act_due
	_act_due = 0
	if posture == Post.PRONE and life == Life.ALIVE and dt > 0.0:
		body.prone_check_t -= dt
		end |= OWN_ROOM_ASKED
		if not _room_for_prone():
			posture = Post.CROUCH
	var was_posture := posture
	var was_act := act
	var fixed := _push_own(end, dt, world.time if world != null else 0.0)
	if fixed < 0:
		return
	posture = fixed & 0xff
	act = fixed >> 8
	if _debug_prone:
		var what := ("prone" if posture != was_posture else "") + ("idle" if act != was_act and was_act in _ACTS_STANDING_STILL else "")
		if what != "":
			world.stat("posture_fix_%s_%s_%s" % [what, task, goal_kind])


## SoldierBody.own's bits for the end of his tick (see _posture_sanity).
const OWN_END := 64
const OWN_ROOM_ASKED := 128
const OWN_ACT := 256  # what he's doing is his body's to work out (as _choose_act_work)
const OWN_ACT_MOVING := 512  # (he's on the move, or stepping aside)
const OWN_ACT_KICK := 1024  # (the door he's stopped at he's kicking in)
var _act_due := 0  # those of them that hold this tick (see _fight_tick_work)
static var _debug_prone := OS.has_environment("FL_DEBUG_PRONE")


func _room_for_prone() -> bool:
	# (his body holds his last look and whether it still stands; a new one is
	# asked of the physics there too, with one query every man shares)
	var held := body.prone_room()
	if held >= 0:
		return held == 1
	return body.prone_room_held(_prone_look_here())


## A new look for room to lie down where he stands, asked of the physics
## (SoldierBody.prone_room_at; _room_for_prone keeps it).
func _prone_look_here() -> bool:
	if _prone_room_query == null:
		_prone_room_query = PhysicsShapeQueryParameters3D.new()
		_prone_room_query.shape = _prone_box()
		_prone_room_query.collision_mask = Defs.L_COVER
		SoldierBody.hold_prone(_prone_room_query, _prone_overlap)
	return body.prone_room_at(get_world_3d().direct_space_state)


## The box a man needs to go from his knees to lying flat, arms out and
## boots behind him.
static func _prone_box() -> BoxShape3D:
	if _prone_shape == null:
		_prone_shape = BoxShape3D.new()
		# Reserve the whole kneel-to-prone sweep, including outstretched arms and boots.
		_prone_shape.size = Vector3(1.6, 1.6, 2.6)
	return _prone_shape


func _prone_clear_at(at: Vector3) -> bool:
	if _prone_query == null:
		_prone_query = PhysicsShapeQueryParameters3D.new()
		_prone_query.shape = _prone_box()
		_prone_query.collision_mask = Defs.L_COVER
	var pose := global_transform
	var box := pose * Transform3D(Basis.IDENTITY, Vector3(0, 0.88, -0.1))
	box.origin += at - pose.origin
	_prone_query.transform = box
	_prone_overlap.max_intersections = 1
	return not get_world_3d().direct_space_state.intersect_shape_into(_prone_query, _prone_overlap)


func _cancel_prone_backstep() -> void:
	_prone_back_goal = Vector3.INF
	_prone_back_speed = 0.0
	_prone_settle = 0.0


func _prone_step_clear(to: Vector3) -> bool:
	if world != null and (not world.nav.walkable(to) or absf(world.ground_y(to) - position.y) > 0.25):
		return false
	if _prone_step_query == null:
		if _prone_step_shape == null:
			_prone_step_shape = CapsuleShape3D.new()
			_prone_step_shape.radius = 0.32
			_prone_step_shape.height = 1.25
		_prone_step_query = PhysicsShapeQueryParameters3D.new()
		_prone_step_query.shape = _prone_step_shape
		_prone_step_query.collision_mask = Defs.L_COVER
	_prone_step_query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.7)
	_prone_step_query.motion = to - global_position
	var space := get_world_3d().direct_space_state
	_prone_overlap.max_intersections = 1
	if space.intersect_shape_into(_prone_step_query, _prone_overlap): return false
	space.cast_motion_into(_prone_step_query, _prone_sweep)
	return _prone_sweep.safe_fraction >= 1.0


## Take a short backward step before lying down; never teleport out of cover.
func _prepare_prone(dt: float) -> bool:
	_prone_retry = maxf(0.0, _prone_retry - dt)
	if _prone_back_goal == Vector3.INF and _prone_settle <= 0.0:
		if _room_for_prone(): return true
		# Finish finding or reaching cover before adjusting the firing position.
		if world != null and not at_cover and (_path_pending or goal_kind == MoveGoal.COVER or world.time > next_cover_eval): return false
		if _prone_retry > 0.0: return false
		_prone_retry = 0.5
		for step in range(1, 19):
			var candidate := global_position + global_basis.z * (float(step) * 0.1)
			if not _prone_step_clear(candidate): break
			if _prone_clear_at(candidate):
				_prone_back_goal = global_position + global_basis.z * minf(float(step) * 0.1 + 0.08, 1.8)
				if not _prone_step_clear(_prone_back_goal): _prone_back_goal = candidate
				# Keep the barrier's protection while making room behind it.
				if at_cover:
					cover_pos = _prone_back_goal
					cover_st = null
					cover_ai = -1
				if world != null:
					world.stat("prone_backstep")
				break
		if _prone_back_goal == Vector3.INF: return false
	if _prone_back_goal != Vector3.INF:
		if not _prone_step_clear(_prone_back_goal):
			_cancel_prone_backstep()
			return false
		var remaining := global_position.distance_to(_prone_back_goal)
		var target_speed := minf(0.65, sqrt(2.0 * 1.5 * remaining))
		_prone_back_speed = move_toward(_prone_back_speed, target_speed, dt * 1.5)
		global_position = global_position.move_toward(_prone_back_goal, _prone_back_speed * dt)
		if global_position.distance_to(_prone_back_goal) < 0.001:
			_prone_back_goal = Vector3.INF
			_prone_back_speed = 0.0
			_prone_settle = 0.35
		return false
	_prone_settle = maxf(0.0, _prone_settle - dt)
	return _prone_settle <= 0.0 and _room_for_prone()


## Out of breath: rushes, sprints and dragging a man wear him down; a breather
## (lower down, sooner) brings it back. (His body does this at the top of his
## tick, SoldierBody.upkeep_all, except for a man coming down a tower.)
func _fatigue_tick(dt: float) -> void:
	var drain := 0.0
	if is_moving() or dive_t > 0.0:
		drain = _DRAIN_BY_MOVE_MODE[clampi(move_mode, 0, 2)]
		if act == Act.CRAWL:
			drain = 0.012
		if task in _TASKS_HEAVY_WORK:
			drain += 0.025
	elif task == SoldierTask.STRETCHER or act in _ACTS_HAULING:
		drain = 0.025
	if drain > 0.0:
		body.stamina = maxf(0.0, body.stamina - drain * dt)
	else:
		body.stamina = minf(1.0, body.stamina + (0.06 if posture != Post.STAND else 0.045) * dt)


## He stands on a cell of water or shallows: anywhere else he is on dry
## ground and has no depth to mind (Water.depth_at, too_deep). TerrainMap.idx_of
## written out, as every man asks every tick.
func _on_water_cell() -> bool:
	var b: int = world.terrain.base[clampi(floori(position.z + TerrainMap.H), 0, TerrainMap.N - 1) * TerrainMap.N
			+ clampi(floori(position.x + TerrainMap.H), 0, TerrainMap.N - 1)]
	return b == TerrainMap.WATER or b == TerrainMap.SHALLOW


## Where he last found himself on dry ground (INF: in water), and the water's
## version then (a bridge that falls opens the river under him). While both
## stand he needn't look at the ground again: not in his weapon tick, nor at
## the top of his next tick.
var _dry_at := Vector3.INF
var _dry_v := -1


func _alive(dt: float) -> void:
	if _down != null and SoldierCrewPosts.descend_tick(self, dt):
		return
	var water := world.water
	if water != null and (position != _dry_at or water.version != _dry_v):
		_dry_at = position
		_dry_v = water.version
		if _on_water_cell():
			_dry_at = Vector3.INF
			_keep_out_of_deep_water()
	# When upkeep already chose his rate, his body can advance both
	# clocks together. A fresh hit or order still takes precedence.
	var fight_dt := body.ready_fight(dt)
	if fight_dt < 0.0:
		fight_dt = _before_fight(dt)
	if fight_dt > 0.0 and not _fight_in_body(fight_dt, dt):
		if world.measure_details:
			_fight_tick(fight_dt)
		else:
			_fight_tick_work(fight_dt)  # (see _fight_tick_work)


## At a halt on a war footing, his body can run the rest of this tick as it does
## a whole one (SoldierBody.fight_here): whether it did, or did it as far as his
## weapon and left that to be done here.
func _fight_in_body(fight_dt: float, dt: float) -> bool:
	if not native_carry or _sector == Vector3.ZERO or calm_t != 0.0 or idle_act != 0 or body.get_moving() or body.get_hesit_t() > 0.0 \
			or world.men_space == null or world.measure_details \
			or _prone_back_goal != Vector3.INF or _prone_settle > 0.0:
		return false
	var began := position
	if _sep != Vector3.ZERO and posture != Post.PRONE:
		if goal_kind == MoveGoal.COVER:
			return false
		_apply_sep(fight_dt)
		_stepped = true
	else:
		_shuffle = false
	_ground()  # (as he'd ask it now himself, settling onto it)
	if squad != null and body.get_suppression() > PINS_NOBODY:
		squad.pin_at()  # (and this, for his weapon)
	if not _stand_on(false):
		return false
	_push_own()
	var due := body.fight_here(fight_dt, began, _shuffle, dt, world.time, world.terrain.heights_rev, not world.terrain.landform.heights.is_empty(),
			world.water.version if world.water != null else -1, world.door_cells, world.men_space)
	match due & 0xff:
		World.MEN_TICK:
			return false
		World.MEN_WEAPON:
			_stepped = false
			_arms_tick_work(fight_dt, false)
			return true
		World.MEN_WRITE:
			stood(due >> 8)
	_stepped = false
	_ended = true
	return true


var _stepped := false  # he has stepped aside for others already this tick (_fight_in_body)
var _ended := false  # his body has run this tick to its end (see sim_after_upkeep)


## Think, act or carry out a task first. Return the time left for fighting.
func _before_fight(dt: float) -> float:
	if body.get_special():
		_fatigue_tick(dt)
	if dazed_t > 0.0:
		SoldierWounds.dazed_tick(self, dt)
		return 0.0
	if dive_t > 0.0:
		_dive_tick(dt)
		return 0.0
	if act_t > 0.0:
		act_t -= dt
		_action_tick(dt)
		if act_t <= 0.0:
			_action_done()
		return 0.0
	if flinch_t > 0.0:
		flinch_t -= dt
		act = Act.FLINCH
		if flinch_t > 0.0:
			return 0.0
		act = Act.IDLE
	if ctl_peer != 0:
		# a player's hands, not his own head: he sees, shoots and moves as
		# the player has him (but is knocked about and hurt as any man is, above)
		CommanderBody.tick(self, dt)
		return 0.0
	var think: float = body.get_think_t() - dt
	if think > 0.0:
		body.think_t = think
	else:
		body.think_t = 0.24 + world.rng.randf() * 0.1
		_think()
		if act_t > 0.0 or dive_t > 0.0 or life != Life.ALIVE:
			return 0.0
	if task != "":
		_task_tick(dt)
		return 0.0
	# on no task, as most men are: he fights as his squad does
	var fight_dt := _fight_dt(dt)
	if fight_dt <= 0.0 and native_carry and _sector != Vector3.ZERO and calm_t == 0.0 and idle_act == 0 and not body.get_moving():
		_stand_on(false)  # (what he has just thought over changes nothing yet)
	return fight_dt


## A removed crossing must not leave a living man walking along the riverbed,
## and nobody throws himself flat in water.
func _keep_out_of_deep_water() -> void:
	# (dry ground, where nearly every man stands, is neither: one look answers both)
	if world.water == null or not world.water.wet_at(position):
		return
	if world.water.too_deep(position):
		position = world.nav.nearest_walkable(position)
		position.y = world.ground_y(position)
		_gy_t = -1.0
	if world.water.depth_at(position) > 0.15:
		dive_t = 0.0
		posture = Post.STAND


## Throwing himself flat: a short skid along the ground, and he's down.
func _dive_tick(dt: float) -> void:
	dive_t -= dt
	act = Act.DIVE
	var np := position + dive_dir * 5.5 * dt
	if world.nav.can_step(position, np) and (not world.water or world.water.depth_at(np) <= 0.15):
		position = np
	position.y = maxf(base_y + _ground(), position.y - dt * 3.0)
	if dive_t <= 0.0:
		posture = Post.PRONE
		act = Act.IDLE
		at_cover = false
		next_cover_eval = world.time + 0.8


## The task he's on this tick.
func _task_tick(dt: float) -> void:
	match task:
		SoldierTask.RESCUE:
			SoldierCasualtyCare.rescue_tick(self, dt)
		SoldierTask.ESCORT:
			SoldierCasualtyCare.escort_tick(self, dt)
		SoldierTask.HEAL:
			SoldierCasualtyCare.heal_tick(self, dt)
		SoldierTask.BUILD:
			SoldierEngineer.build_tick(self, dt)
		SoldierTask.DEMOLISH:
			SoldierEngineer.demolish_tick(self, dt)
		SoldierTask.MOURN:
			SoldierDowntime.mourn_tick(self, dt)
		SoldierTask.FEED:
			SoldierDowntime.feed_tick(self, dt)
		SoldierTask.AID:
			SoldierDowntime.aid_tick(self, dt)
		SoldierTask.STRETCHER:
			SoldierCasualtyCare.stretcher_tick(self, dt)
		SoldierTask.LIMP:
			_limp_tick(dt)
		SoldierTask.CAPTOR:
			SoldierCaptivity.captor_tick(self, dt)
		SoldierTask.MAN:
			SoldierCrewPosts.man_tick(self, dt)
		SoldierTask.TUNNEL:
			SoldierShelter.tunnel_tick(self, dt)
		SoldierTask.DUGOUT:
			SoldierShelter.dugout_tick(self, dt)
		SoldierTask.BOARD:
			SoldierShelter.board_tick(self, dt)
		SoldierTask.RESUPPLY:
			SoldierSupply.resupply_tick(self, dt)
		SoldierTask.GRENADE_PICKUP:
			SoldierReflexes.grenade_pickup_tick(self, dt)
		SoldierTask.SMOTHER:
			SoldierBrain.smother_tick(self, dt)
		SoldierTask.GKICK:
			SoldierBrain.gkick_tick(self, dt)
		SoldierTask.BREACH:
			SoldierBrain.breach_tick(self, dt)
		SoldierTask.RETREAT:
			SoldierOrders.retreat_tick(self, dt)
		SoldierTask.THROW:
			SoldierOrders.throw_tick(self, dt)
		SoldierTask.PILOT:
			_pilot_tick(dt)
		_:
			task = ""


## What he sees, then what he does about it: the reflexes and the fight are
## a behaviour tree (SoldierBrain).
func _think() -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_think_work()
	if stamp:
		world.detail("_think", stamp)


func _think_work() -> void:
	scan_n += 1
	if scan_n % 2 == 0 or target == null:
		_scan()
	_compute_sep()
	SoldierBrain.think(self)


## None of what a man looks to before his place and his sector (SoldierBrain.think)
## could come to anything at this look round: no task, no grenade near him,
## no shell or drone about, no enemy at arm's reach, ammunition enough, and no special weapon or
## grenade of his ready. Most men, most times; false when in any doubt.
func nothing_on() -> bool:
	var now := world.time
	if task != "" or not world.drones.is_empty() or now >= bt_next_breach \
			or (mortar_rounds > 0 and now >= mortar_cd) or (manpads > 0 and now >= manpads_cd) or (rockets > 0 and now >= rocket_cd) \
			or (drones_left > 0 and now >= drone_cd) or (frags > 0 and now >= grenade_cd and may_throw_now()) \
			or mag + reserve < _scrounges_at or dive_t > 0.0 or is_bearer():
		return false
	if not world.projectiles.is_empty() and (world.grenades.shells_up() or not world.grenades.about(position).is_empty()):
		return false
	if now < melee_cd or wdef.is_empty():
		return true
	return world.grid != null and world.grid.melee_candidate(position, team, 1.9) == null


## A grenade ready in his hand is nothing to look into unless he could throw
## it now: a man holding his fire, on the move, pinned down, with no squad or
## lying in ambush lets it be (SoldierSpecialWeapons.try_grenade asks this
## before anything else, and changes nothing when the answer is no). Most men
## with a grenade are one of these most of the time, and this spares them the
## whole round of reflexes at every look round (nothing_on).
func may_throw_now() -> bool:
	return suppression <= 70.0 and squad != null and not squad.ambush and may_fire() and not is_moving()


## Where a man at a halt keeps watch: towards the threat, spread across the
## squad's frontage by where he stands in it (the flanks look out to the
## flanks); in a big squad the last man covers the rear.
func _sector_dir() -> Vector3:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	var result := _sector_dir_work()
	if stamp:
		world.detail("_sector_dir", stamp)
	return result


func _sector_dir_work() -> Vector3:
	var mems: Array = squad.members
	var rear: bool = vis_targets.is_empty() and mems.size() >= 6 and mems.back() == self
	var briefed: Array = squad.briefed()
	if not briefed.is_empty():
		var way := body.sector(briefed, hold_pos, hold_face, rear, world.time, squad.order_pos, Squad.BRIEFING_REACH)
		if way != Vector3.INF:
			return way  # (near enough to his squad's middle to watch for what it watches for)
	return body.sector(squad.sector_threats(position), hold_pos, hold_face, rear, world.time, squad.order_pos, INF)


# --- perception --------------------------------------------------------------------

func _scan() -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_scan_work()
	body.sees_any = not vis_targets.is_empty()  # (_scan_work fills it in place)
	# all he sees is a tank his rifle can't hurt, say: nothing he'd fire at
	# before his next look (see _fight_every)
	body.sees_no_mark = target == null and not vis_targets.is_empty()
	if stamp:
		world.detail("_scan", stamp)


func _scan_work() -> void:
	var phase := Time.get_ticks_usec() if world.measure_details else 0
	vis_targets.clear()
	if is_bearer():
		target = null
		return
	var w := cur_weapon()
	var marksman := w.has("aim")
	var eye := scan_eye()
	var best: Entity = null
	# (a man on foot who is no marksman and on no machine-gun nest: his search
	# in one native call; it answers nothing when only the script can look)
	var found := PackedFloat64Array()
	if not marksman and not (task == SoldierTask.MAN and task_phase == 2 and mounted and mounted.skind in _MG_NESTS) and world.combat.can_search():
		found = world.combat.search(self, eye, sight_range(), Vision.night_share(world, team), target, rockets > 0, w.get("ap", false))
	if not found.is_empty():
		_near_d2 = found[0]
		var ents := world.entities
		for k in range(2, found.size()):
			var e: Entity = ents[int(found[k])]
			vis_targets.append(e)
			if squad:
				squad.report(e)
		if found[1] >= 0.0:
			best = ents[int(found[1])]
		if phase:
			world.detail("scan LOS", phase)
		_scan_rest(eye, best)
		return
	var arr := scan_candidates()
	if phase:
		world.detail("scan candidates", phase)
		phase = Time.get_ticks_usec()
	var best_s := -1e9
	var near := INF
	var seen := 0
	if not arr.is_empty():
		for it: Array in arr:
			near = minf(near, it[0])
		seen = world.combat.look_round(eye, arr, get_exclude())
	_near_d2 = near
	for it: Array in arr:
		var e: Entity = it[1]
		var sees := seen & 1 == 1
		seen >>= 1
		if sees:
			vis_targets.append(e)
			if squad:
				squad.report(e)
			# A gunner still reports flanking contacts, but aims within the mount's arc.
			if task == SoldierTask.MAN and task_phase == 2 and mounted and mounted.skind in _MG_NESTS and not mounted.mg_covers(e.position - position):
				continue
			var s := -sqrt(it[0])
			if marksman:
				if not (e is Soldier):
					continue  # (a rifle round off armour only gives him away)
				s = _mark_worth(e, s)
			elif e is Soldier:
				if e.life == Life.DOWNED:
					s -= 35.0
				if (e as Soldier).is_mg:
					s += 5.0
			elif e is Vehicle:
				if rockets > 0:
					s += 30.0
				elif int(e.vdef.get("armor", 1)) >= 2 and not cur_weapon().get("ap", false):
					continue  # rifle fire off a tank's armour only draws its machine gun: keep down
				elif int(e.vdef.get("armor", 1)) >= 1 and not cur_weapon().get("ap", false):
					s -= 40.0
				else:
					s -= 12.0
			if e == target:
				s += 6.0
			if s > best_s:
				best_s = s
				best = e
	if phase:
		world.detail("scan LOS", phase)
	_scan_rest(eye, best)


## The end of a look round (_scan_work): the drones near enough to see, then
## the target he was given, over the one he'd pick (`best`).
func _scan_rest(eye: Vector3, best: Entity) -> void:
	for d: Variant in world.drones:
		if d.team == team or d.dead:
			continue
		var dd := position.distance_to(d.position)
		if dd < 38.0 and world.combat.clear_line(eye, d.position):
			vis_targets.append(d)
			if dd < 30.0 or d.diving:
				best = d
	if forced_target and not forced_target.gone:
		if forced_target in vis_targets:
			best = forced_target
		elif forced_target is Structure and Defs.flat(forced_target.position - position).length() < cur_weapon().get("range", 50.0):
			best = forced_target
	target = best


## What a sniper makes of a man in his sights (`s`: minus how far off he is):
## a sniper picks the men who matter - the other side's sniper, the gunner,
## the man with the rocket, the one giving the orders, the medic - and range
## matters little through his scope. A vehicle he leaves alone.
func _mark_worth(e: Soldier, s: float) -> float:
	var o := e as Soldier
	var v := s * 0.25
	if o.life == Life.DOWNED:
		return v - 60.0
	if o.cur_weapon().has("aim") or o.udef.get("spotter", false):
		v += 40.0
	elif o.is_mg:
		v += 30.0
	elif o.rockets > 0 or o.manpads > 0:
		v += 25.0
	elif o.squad and o.squad.leader == o:
		v += 20.0
	elif o.udef.get("medic", false):
		v += 10.0
	return v


## Visit nearby cells first. Once seven eligible contacts are found, entire
## cells farther away can be rejected before touching their soldiers. The
## actual LOS and concealment rules are unchanged, including off-screen fights.
func scan_candidates() -> Array:
	var out := []
	var p := position
	var r := sight_range()
	var night := Vision.night_share(world, team)
	if world.perception:
		var ids: PackedInt32Array = world.perception.nearest(p.x, p.z, team, r)
		var ents := world.entities
		for id in ids:
			var e: Entity = ents.get(id)
			if e == null or e.gone:
				continue
			var s := e as Soldier
			if s != null and s.life != Life.ALIVE and (s.life != Life.DOWNED or world.time - s.last_shot_t > 2.0):
				continue
			var diff := e.position - p
			var dd := diff.x * diff.x + diff.z * diff.z
			if night < 1.0 and s != null and dd > r * r * night * night and not world.rules.seen_in_dark(s):
				continue  # (out in the dark, and not giving himself away)
			out.append([dd, e])
		return out
	var infantry_range_sq := r * r
	var limit := infantry_range_sq if world.vehicles.is_empty() else maxf(r, 85.0) ** 2
	var cell := Vector2i(floori(p.x / World.HCELL), floori(p.z / World.HCELL))
	for i in world.scan_neighbours(cell, team):
		if world.perception_min_d2[i] > limit:
			break
		var key := cell + world.perception_cells[i]
		var dx := maxf(0.0, absf((key.x + 0.5) * World.HCELL - p.x) - World.HCELL * 0.5)
		var dz := maxf(0.0, absf((key.y + 0.5) * World.HCELL - p.z) - World.HCELL * 0.5)
		if dx * dx + dz * dz > limit:
			continue
		var bucket: Array = world._uhash[key]
		for e: Entity in bucket:
			if e.gone or e.team == team or e.team < 0:
				continue
			var ep := e.position
			var diff := ep - p
			var d2 := diff.x * diff.x + diff.z * diff.z
			if d2 > limit:
				continue
			if e is Soldier:
				var s := e as Soldier
				if d2 > infantry_range_sq or (s.life != Life.ALIVE and s.life != Life.DOWNED):
					continue
				if s.life == Life.DOWNED and world.time - s.last_shot_t > 2.0:
					continue
				var rr := r * world.terrain.concealment(ep) * s.hide_k()
				if d2 > rr * rr:
					continue
				if night < 1.0 and d2 > rr * rr * night * night and not world.rules.seen_in_dark(s):
					continue  # at night a man in the dark is seen only close to, unless a flare lights him or he fires
			elif e is Vehicle:
				var v := e as Vehicle
				if not v.is_air() and world.terrain.netted[world.terrain.idx_of(ep)] > 0 and d2 > maxf(r, 85.0) ** 2 * 0.25:
					continue
			var at := out.size()
			while at > 0 and (float(out[at - 1][0]) > d2 or (float(out[at - 1][0]) == d2 and (out[at - 1][1] as Entity).eid > e.eid)):
				at -= 1
			out.insert(at, [d2, e])
			if out.size() > 7:
				out.pop_back()
			if out.size() == 7:
				limit = float(out[6][0])
	return out


func _target_valid(e: Entity) -> bool:
	if e == null or e.gone:
		return false
	if e is Soldier:
		return e.life == Life.ALIVE or e.life == Life.DOWNED
	if e is Drone:
		return not e.dead
	return true


func _has_los_now(e: Entity) -> bool:
	if e != los_ent or world.time > los_t:
		los_ent = e
		los_t = world.time + 0.3
		if e is Structure:
			los_ok = world.combat.sees_structure(eye_pos(), e)
		elif e is Drone:
			los_ok = world.combat.clear_line(eye_pos(), e.position)
		else:
			los_ok = world.combat.can_see_from(eye_pos(), e, get_exclude())
		if e == target:
			body.no_los_till = los_t if not los_ok else -1.0
	return los_ok


func _aim_point(e: Entity) -> Vector3:
	if e is Soldier and e._over() and world.rng.randf() < 0.35:
		# at the middle of him, through whatever he's behind
		return e.position + Vector3(0, minf(e.cover_h - 0.12, 1.0), 0)
	if e is Soldier:
		var pts: Array = e.exposed_points()
		return pts[world.rng.randi() % pts.size()]
	if e is Drone:
		return e.position
	return e.center_point()


# --- fighting ----------------------------------------------------------------------

## His place in the fight: in cover where his squad is holding, out of ammo
## and looking for more. (The special weapons come first: see SoldierBrain.)
func _fight_think() -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_fight_think_work()
	if stamp:
		world.detail("_fight_think", stamp)


func _fight_think_work() -> void:
	if _prone_back_goal != Vector3.INF or _prone_settle > 0.0: return
	var w := cur_weapon()
	if w.is_empty():
		return
	if total_ammo() <= 0 and int(w.ammo) < 9000:
		if not out_said:
			out_said = true
			say("Out of ammo!", true)
		if SoldierSupply.seek_resupply(self):
			return
	if goal_kind == MoveGoal.SLOT and is_moving():
		return
	if goal_kind == MoveGoal.COVER and is_moving():
		return
	var need := false
	if not at_cover:
		need = world.time > next_cover_eval
	elif cover_st != null and (not is_instance_valid(cover_st) or cover_st.gone or cover_ai < 0 or cover_ai >= cover_st.anc_p.size()
			or Defs.flat(cover_st.anc_p[cover_ai] - cover_pos).length() > 0.3 or not is_equal_approx(cover_st.anc_h[cover_ai], cover_h)):
		# the barrier moved, collapsed or changed height
		cover_st = null
		need = true
	elif cover_st != null and cover_st.burn > 0.3:
		cover_st = null  # it's caught fire: he'll not stay behind that
		need = true
	elif world.time > next_cover_eval:
		var threats := _threats()
		var td := _threat_dir(threats)
		if td.dot(cover_threat) < 0.55 or cover_type == Cov.NONE:
			need = true
		elif body.suppression > 45.0 and cover_type == Cov.HIDE and not vis_targets.is_empty():
			need = true
		else:
			next_cover_eval = world.time + 2.5
	if need:
		_seek_cover(hold_pos, leash, _threats())


func _seek_cover(anchor: Vector3, radius: float, threats: Array) -> void:
	next_cover_eval = world.time + world.rng.randf_range(3.5, 6.0)
	var res: Dictionary = world.combat.find_cover(self, anchor, radius, threats, false)
	peek_up = false
	blind = false
	if res.is_empty():
		cover_type = Cov.NONE
		_clear_cover()
		cover_threat = _threat_dir(threats)
		if Defs.flat(position - anchor).length() > radius:
			go_to(anchor, "slot", 0)
		else:
			at_cover = true
			cover_pos = position
		return
	cover_pos = res.pos
	cover_type = res.type
	lean_dir = res.lean
	cover_threat = res.tdir
	cover_n = res.get("n", Vector3.ZERO)
	cover_h = float(res.get("h", 0.0))
	cover_mat = int(res.get("mat", -1))
	cover_st = res.get("st")
	cover_ai = int(res.get("ai", -1))
	_shifting = false
	if Defs.flat(position - cover_pos).length() < 0.6:
		at_cover = true
		return
	at_cover = false
	go_to(cover_pos, "cover", (2 if body.suppression > 35.0 else 1) if _danger() else 0)


func go_to(p: Vector3, kind: String, mode: int) -> void:
	if chute >= 0.0:
		return  # in the air: he goes to his place (hold_pos) when he's down and out of his harness
	_cancel_prone_backstep()
	# retreats keep well clear of known enemy fire; ordinary moves skirt it
	var care := 0.0
	if task == SoldierTask.RETREAT or task == SoldierTask.LIMP:
		care = 1.6
	elif kind == "slot":
		care = 0.8 if mode == 0 else 0.35
	_path_revision += 1
	var revision := _path_revision
	_path_pending = true
	# Keeping his place on the march, his spot moves on a few metres at a
	# time: he keeps going the way he was while the new route's worked out,
	# rather than stop dead for it. (A new order, or a fresh try at the same
	# spot after being held up, does wait for the new route.)
	var regoal := Defs.flat(p - goal).length()
	var keep := kind == "slot" and goal_kind == MoveGoal.SLOT and path_i < path.size() and regoal > 0.5 and regoal < 12.0
	if not keep:
		path = PackedVector3Array()
		path_i = 0
		if kind == "slot":
			SoldierTemperament.maybe_hesitate(self)
	_stuck_p = position
	_stuck_t = 0.0
	goal = p
	goal_kind = kind
	move_mode = mode
	world.nav.request_path(self, p, false, team, care, func(points: PackedVector3Array) -> void:
		if revision != _path_revision:
			return
		_path_pending = false
		if life == Life.DEAD or life == Life.HIDDEN:
			return
		path = points
		path_i = 0
		if path.is_empty():
			if Defs.flat(position - goal).length_squared() < 1.7 * 1.7:
				_arrived()
			else:
				world.stat("path_unreachable")
				if goal_kind == MoveGoal.COVER:
					_clear_cover()
					at_cover = false
					next_cover_eval = world.time + 1.0
				stop_moving())


func stop_moving() -> void:
	_cancel_prone_backstep()
	_path_revision += 1
	_path_pending = false
	if world.nav:
		world.nav.cancel_path(eid)
	path = PackedVector3Array()
	path_i = 0
	goal_kind = ""


func _arrived() -> void:
	var k := goal_kind
	goal_kind = ""
	path = PackedVector3Array()
	path_i = 0
	slide_t = 0.0
	match k:
		"slot":
			at_cover = false
			next_cover_eval = 0.0
		"cover":
			at_cover = true
			_shifting = false
			peek_t = world.rng.randf_range(0.3, 1.0)
			if cover_n != Vector3.ZERO and world.time - last_shot_t > 0.5:
				_face_now(cover_n)
		"prison":
			world.rules.prisoner_arrived(self)


## Under heavy fire a man rushes for cover and only crawls the last couple
## of metres; a long crawl in the open just gets him shot.
func _crawling() -> bool:
	if stance == Stance.PRONE and move_mode == 0 and task == "" and path_i < path.size():
		return true  # told to stay down: he crawls (a run order gets him up)
	if goal_kind != MoveGoal.COVER or path_i >= path.size():
		return false
	if _shifting and cover_h > 0.0 and cover_h < Cover.KNEEL_MAX and _danger():
		return true  # along a low wall under fire: on his belly, below the top
	return body.suppression >= 70.0 and Defs.flat(goal - position).length() < 2.6


## (`upright`: it's known already that he isn't crawling)
func _speed(upright := false) -> float:
	if not upright and (goal_kind == MoveGoal.COVER or stance == Stance.PRONE) and _crawling():
		return 0.95
	var s := SPEEDS[clampi(move_mode, 0, 2)]
	if is_mg:
		s *= 0.9
	if move_mode == 0 and posture == Post.CROUCH:
		s *= 0.8
	if body.get_stamina() < 0.35:
		s *= 0.65 + body.get_stamina()  # blown: the sprint becomes a stagger
	if world != null and world.time < pace_until:
		s *= pace
	return s


func set_pace(p: float) -> void:
	pace = p
	pace_until = world.time + 0.75
	body.set_pace(p, pace_until)


func _move_tick(dt: float, speed: float) -> bool:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	var result := _move_tick_work(dt, speed)
	if stamp:
		world.detail("_move_tick", stamp)
	return result


## (FL_GD_WALK set: the walking step runs in GDScript, all of it, as it did
## before SoldierBody.walk; for comparing the two)
static var native_walk := not OS.has_environment("FL_GD_WALK")
## SoldierBody.walk's flags and answers (as there)
const _WALK_PENDING := 1
const _WALK_COVER := 2
const _WALK_BACKWARDS := 4
const _WALK_DOORS := 8
const _WALKED_FALSE := 0
const _WALKED_TRUE := 1
const _WALKED_PATH_WAIT := 2
const _WALKED_STUCK := 3
const _WALKED_ARRIVED := 4
const _WALKED_SCRIPTS := 5
const _WALKED_BLOCKED := 6
const _WALKED_FLOOR := 8
const _WALKED_VAULT_SET := 16
const _WALKED_VAULTING := 32
const _WALKED_SLIDE := 64
const _WALKED_PATH_I := 128


## One tick of his walk along his route: whether he's travelling (false: no
## route, or he's arrived). His body walks it (SoldierBody.walk, the same
## sums as _walk_script), asking this script only what it must; here is what
## it found that changes the script's side of him.
func _move_tick_work(dt: float, speed: float) -> bool:
	if not native_walk:
		return _walk_script(dt, speed)
	# A door in his way is one listed under the square he stands on. With none
	# there his look for one (every 0.12 s) is over before it starts, and the
	# step needn't go back to the script for it.
	var look_for_door := world.time > _door_t and not world.door_cells.is_empty()
	var at_door := door_wait > 0.0 or (look_for_door and world.door_cells.has(World.door_cell(position)))
	var r: int = body.walk(path_i,
			int(_path_pending) | int(goal_kind == MoveGoal.COVER) << 1 | int(backwards) << 2 | int(at_door) << 3,
			dt, speed, world.time, base_y, _gy, _gy_t)
	return _walked(r, dt, speed, look_for_door)


## Acts on what his body's step came to (`r`, SoldierBody.walk's answer):
## whether he's still on the move.
func _walked(r: int, dt: float, speed: float, look_for_door: bool) -> bool:
	if look_for_door and r & _WALKED_VAULT_SET:
		_door_t = world.time + DOOR_LOOK  # (he got as far as the step: he has looked)
	if r & _WALKED_PATH_I:
		path_i = r >> 8
	if r & _WALKED_VAULT_SET:
		vaulting = r & _WALKED_VAULTING != 0
	if r & _WALKED_FLOOR:
		_gy = body.floor_y()
		_gy_rev = -1
	if r & _WALKED_SLIDE:
		world.stat("slide")
	match r & 7:
		_WALKED_FALSE:
			return false
		_WALKED_PATH_WAIT:
			world.stat("path_wait")  # (a tick stood still for want of a route)
		_WALKED_STUCK:
			_plan_again()
		_WALKED_ARRIVED:
			_arrived()
			return false
		_WALKED_SCRIPTS:
			return _walk_rest(dt, speed)
		_WALKED_BLOCKED:
			_plan_again(false)
	return true


## (blocked, or held up too long) A fresh route from where he stands to the
## end of this one, not more of this one. Except when he stands on ground a
## building has since gone up on, and nothing has changed since he was last
## given his route from this very spot: not the ground, not his side's
## picture of the danger, no repairs to the routes waiting. The search
## would find him the same route, which sets off with the same step he
## can't take, and asking again each tick had the whole map searched for
## him several times a second, 5 to 15 ms each time for a route across it.
## Then he keeps the route he has and tries its first step again.
## The danger alone moves on about once a second while there's fighting
## anywhere, and what walls him in is the ground, not the danger, so for
## that he asks again only every WALLED_IN_DANGER_WAIT s: three men caught
## in a building at their base, asking again every second, were a 2 km
## route searched in the tick itself each second (6 to 7 ms) and two more
## beside it, for the rest of the battle.
func _plan_again(held_up := true) -> void:
	var nav: Nav = world.nav
	var h: HNav = nav.hnav_i
	if nav.inf.is_point_solid(nav.cell_of(position)) and not h.has_work():
		var ground: int = h.terrain_revision
		var danger: int = h.danger_revision[team] if team == 0 or team == 1 else 0
		if ground == _walled_in_ground and position == _walled_in_at \
				and (danger == _walled_in_danger or world.time < _walled_in_t + WALLED_IN_DANGER_WAIT):
			return
		_walled_in_ground = ground
		_walled_in_danger = danger
		_walled_in_at = position
		_walled_in_t = world.time
	if held_up:
		world.stat("repath")
	var g := path[path.size() - 1]
	path = PackedVector3Array()  # (a fresh route from here, not more of this one)
	go_to(g, goal_kind, move_mode)


## (for SoldierBody.walk) Whether he can step from where he stands to `b`.
func _step_ok(b: Vector3) -> bool:
	return world.nav.can_step(position, b)


## (for SoldierBody.walk) The first man to walk over hills this tick has the
## ground's heights lent to the step, for him and everyone after him.
func _lend_heights() -> void:
	world.terrain.lend_heights()


## The walking step in GDScript (what SoldierBody.walk does): the route's
## bookkeeping here, the step itself in _walk_rest.
func _walk_script(dt: float, speed: float) -> bool:
	if _hesit_t > 0.0:
		_hesit_t -= dt
		return true
	if _path_pending and path_i >= path.size():
		world.stat("path_wait")  # (a tick stood still for want of a route)
		return true  # callers must not finish a task while its route is queued
	if path_i >= path.size():
		return false
	# watchdog: no progress for a while -> plan again from here
	_stuck_t += dt
	if _stuck_t > 3.0:
		if Defs.flat(position - _stuck_p).length() < 0.8 and slide_t <= 0.0:
			_plan_again()
			return true  # replanning still counts as travelling to the task
		_stuck_t = 0.0
		_stuck_p = position
	var tgt := path[path_i]
	var to := Defs.flat(tgt - position)
	var d := to.length()
	if d < 0.3:
		path_i += 1
		if path_i >= path.size():
			if _path_pending:
				return true  # (at the end of the old route: the new one's on its way)
			_arrived()
			return false
		tgt = path[path_i]
		to = Defs.flat(tgt - position)
		d = to.length()
		if d < 0.001:
			return true
	return _walk_rest(dt, speed)


## The walking step itself, from his route's next point on (path_i moved on
## to it, the stuck watchdog seen to): his speed on the ground there, a
## trench, a door, the step, his height and his facing, and sliding into
## cover. SoldierBody.walk hands the step back here where it needs the
## scripts (a door, trench works or trench ground near him).
func _walk_rest(dt: float, speed: float) -> bool:
	var to := Defs.flat(path[path_i] - position)
	var d := to.length()
	var k := world.nav.kind_at(position)
	vaulting = k == Nav.LOW and life == Life.ALIVE and _barrier_ahead(to / d)
	var mul := 1.0
	if k == Nav.SLOW:
		mul = 0.3
	elif vaulting:
		mul = 0.7
	if slide_t > 0.0:
		slide_t -= dt
		mul = 1.3
	mul *= world.terrain.speed_mul(position, false)
	var dir := to / d
	if world.in_trench(position):
		for other in world.soldiers_near(position + dir * 0.45, 0.65):
			if other == self or other.life != Life.ALIVE or other.eid > eid or not other.is_moving():
				continue
			if Defs.flat(other.position - position).dot(dir) < 0.0:
				continue
			var aside := position + dir.cross(Vector3.UP) * dt * 0.8
			if world.in_trench(aside) and world.nav.can_step(position, aside):
				position = aside
			mul *= 0.3
			break
	var near_trench := world.terrain.trench[world.terrain.idx_of(position)] > 0 or world.terrain.trench[world.terrain.idx_of(position + dir * 0.4)] > 0
	var ground_ahead := 0.0
	if near_trench:
		# The trench lining also registers as a low wall once both feet are inside.
		vaulting = false
		ground_ahead = world.ground_y(position + dir * 0.4)
		if absf(ground_ahead - world.ground_y(position)) > 0.4:
			mul *= 0.4
	var step := minf(d, speed * mul * dt)
	if (door_wait > 0.0 or (not world.door_cells.is_empty() and world.time > _door_t)) and _door_tick(dt, dir):
		return true
	_last_dir = dir
	var next := position + dir * step
	if not world.nav.can_step(position, next):
		_plan_again(false)
		return true
	position = next
	var floor_y := _ground()
	if near_trench and not vaulting:
		# Ease the body between the two footholds over a stride, in either direction.
		floor_y = (world.ground_y(position - dir * 0.4) + 2.0 * world.ground_y(position) + ground_ahead) * 0.25
	var ty := base_y + (0.5 if vaulting else 0.0) + floor_y
	position.y = lerpf(position.y, ty, 1.0 - exp(-dt * 12.0))
	if not backwards:
		_face(dir, dt, 10.0)
	# slide into cover when dashing under fire
	if goal_kind == MoveGoal.COVER and move_mode >= 1 and path_i == path.size() - 1 and slide_t <= 0.0 and world.time > slide_cd:
		var rem := Defs.flat(path[path.size() - 1] - position).length()
		if rem < 2.4 and rem > 1.2 and body.suppression > 10.0:
			slide_t = 0.45
			world.stat("slide")
			slide_cd = world.time + 4.0
	return true


## A shut door in his way: in a fight he kicks it in, otherwise he just opens
## it. He stops there while he does (true).
func _door_tick(dt: float, dir: Vector3) -> bool:
	if door_wait > 0.0:
		door_wait -= dt
		_stuck_t = 0.0
		if door_wait > 0.0:
			return true
		if door_st and not door_st.gone and door_st.door_shut:
			door_st.open_door(self, door_kick)
		door_st = null
		return false
	_door_t = world.time + DOOR_LOOK
	var ds: Structure = world.door_in_way(position, dir)
	if ds == null or life != Life.ALIVE:
		return false
	door_st = ds
	door_kick = _danger()
	door_wait = 0.5 if door_kick else 0.8
	_face_now(dir)
	if door_kick and world.rng.randf() < 0.4:
		say(line(Personality.KICK, Barks.KICK), true)
	return true


var _bar_t := 0.0
var _bar := false


## Is there something knee-high right in front of him to get over? (A man
## walking along a wall in its padded nav cells isn't climbing it.)
func _barrier_ahead(dir: Vector3) -> bool:
	if world.time > _bar_t:
		_bar_t = world.time + 0.2
		var a := position + Vector3(0, 0.45, 0)
		_bar = world.combat.line_blocked(a, a + dir * 0.9)
	return _bar


func _compute_sep() -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_compute_sep_work()
	if stamp:
		world.detail("_compute_sep", stamp)


func _compute_sep_work() -> void:
	_sep = Vector3.ZERO
	if life != Life.ALIVE or dragged_by or task in _TASKS_HANDS_FULL:
		return
	if world.grid:
		_sep = world.grid.separation(position, get_instance_id(), 0.85)
		if _sep != Vector3.INF:
			return
		# Overlapping men need the battle's dice. Start over in the same order.
		_sep = Vector3.ZERO
	for o in world.soldiers_near(position, 0.85):
		if o == self or o.life == Life.HIDDEN or o.life == Life.DEAD:
			continue
		var d := Defs.flat(position - o.position)
		var l := d.length()
		if l < 0.01:
			d = Vector3(world.rng.randf_range(-1, 1), 0, world.rng.randf_range(-1, 1))
			l = 0.5
		_sep += d.normalized() * (0.85 - l)


func _apply_sep(dt: float) -> void:
	_shuffle = false
	if _sep.length_squared() < 0.0001 or posture == Post.PRONE:
		return
	var v := _sep * 2.5
	if v.length() > 1.4:
		v = v.normalized() * 1.4
	var np := position + v * dt
	if world.nav.can_step(position, np) and (not world.in_trench(position) or world.in_trench(np)):
		position = np
		_shuffle = v.length() > 0.3


## Ground level under the soldier: about half a metre down inside a finished trench.
## On hills he looks every time he's asked, but most men stand where they stood
## the tick before, and for them the height they found holds until something
## changes the ground.
func _ground() -> float:
	var tm := world.terrain
	if _gy_rev == tm.heights_rev:  # (never on level country)
		var at := position
		if at.x == _gy_x and at.z == _gy_z:
			return _gy
	var hilly := not tm.landform.heights.is_empty()
	if hilly or world.time > _gy_t:
		_gy_t = world.time + 0.3
		_gy = world.ground_y(position)
		if hilly:
			var at := position
			_gy_x = at.x
			_gy_z = at.z
			_gy_rev = tm.heights_rev if world.srv and world._trenches_at(at).is_empty() else -1
	return _gy


func _settle_y(dt: float) -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_settle_y_work(dt)
	if stamp:
		world.detail("_settle_y", stamp)


func _settle_y_work(dt: float) -> void:
	var settled := position
	var floor_y := base_y + _ground()
	if settled.y == floor_y:
		return  # (down on it already)
	var from := settled.y
	settled.y = lerpf(from, floor_y, 1.0 - exp(-dt * 8.0))
	if settled.y != from:
		position = settled


## A man at a halt with nothing happening round him (no enemy seen, none
## reported to his squad, no fire, no reload, nothing to do but keep watch)
## changes nothing anyone could see from one thirtieth of a second to the
## next. So his fight tick (posture, the weapon, facing his sector, idling)
## runs every sixth tick, on all the time gathered meanwhile. The moment
## anything happens he's back on every tick, at once. Half or more of
## a big battle's men are like this at any moment, and the fight tick is the
## largest part of what a man costs.
const QUIET_EVERY := 6
# (how many ticks his fight tick has waited, and the time gathered meanwhile: SoldierBody)


## A man waiting in a fight - his squad in contact, rounds about, but nobody
## in his own sights, nothing cracking past him just now, and nothing to do
## with his hands - runs his fight tick every second tick. So does a man at a
## halt who can't fire for the next two ticks anyway (see _fight_every).
const ALERT_EVERY := 2
const ALERT_NEAR := 30.0  # an enemy this close, seen or not, and he's on every tick
# the nearest enemy he could have seen at his last look, squared
var _near_d2 := INF:
	set(v):
		_near_d2 = v
		body.near_d2 = v


## The time this tick's fight tick should cover: 0 to skip it.
func _fight_dt(dt: float) -> float:
	if body.get_every_now() == 0:  # (his rate is asked afresh, on what he's doing now)
		_push_own()
	return body.fight_dt(dt, world.time)


## How often his fight tick runs: every tick (1), or every ALERT_EVERY or
## QUIET_EVERY ticks for a man with nothing to react to: at a halt with
## nothing in his sights and nothing on his hands (quiet if his squad is out
## of contact and nothing has come near him either), or at a halt and sure
## not to fire for the next two ticks - ducked below his cover till his next
## look over it, his gun not ready for another round, or nothing he would
## shoot at (no target and no enemy in view to take on, or only ones he
## wouldn't, like a tank from a rifleman; no covering fire on a spot his
## weapon reaches, no machine gun raking where they were last seen). Most men in a firefight
## are like this most of the time, and on every tick they cost as much as
## the men firing. Every second tick, on the time gathered meanwhile, the
## round still goes when it's due; he only comes up, settles or turns a tick
## later. (SoldierBody.fight_every.)
func _fight_every() -> int:
	_push_own()
	return body.fight_every(world.time)


func _is_quiet() -> bool:
	return _fight_every() == QUIET_EVERY


func _fight_tick(dt: float) -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_fight_tick_work(dt)
	if stamp:
		world.detail("_fight_tick", stamp)


## (Each step here is a wrapper that times its _work when the world's
## detail timers are on. Most men run this every tick, so with the timers
## off each step's _work is called straight: a call less per step, some
## 1,500 a tick in a 480-man fight.)
func _fight_tick_work(dt: float) -> void:
	var timed: bool = world.measure_details
	# (a man at a halt, with no route coming and no hesitation to get over, has
	# no step to take: most men, so neither his pace nor the step is worked out)
	var moving := false
	if body.get_moving() or body.get_hesit_t() > 0.0:
		moving = _move_tick(dt, _speed()) if timed else _move_tick_work(dt, _speed())
	_fight_from(dt, moving)


## The rest of his fight tick, his step on the move taken (`moving`: he's still on it).
func _fight_from(dt: float, moving: bool) -> void:
	var timed: bool = world.measure_details
	if not moving and _prone_back_goal == Vector3.INF and _prone_settle <= 0.0:
		if _stepped:
			_stepped = false
		elif _sep == Vector3.ZERO or posture == Post.PRONE:
			_shuffle = false
		else:
			_apply_sep(dt)
		if timed:
			_settle_y(dt)
		else:
			_settle_y_work(dt)
		if at_cover and cover_n != Vector3.ZERO:
			# tight to the barrier on his spot, watching across it
			var off := Defs.flat(cover_pos - position)
			if off.length() > 0.02 and off.length() < 0.9:
				var next := position + off.limit_length(dt * 1.4)
				if world.nav.can_step(position, next):
					position = next
			if world.time - last_shot_t > 1.0 and not (peek_up and _target_valid(target)) and cover_type != Cov.LEAN:
				_face(cover_n, dt, 5.0)
		elif _sector != Vector3.ZERO and world.time - last_shot_t > 1.2 and not (at_cover and cover_type != Cov.NONE) and not _target_valid(target):
			_face(_sector, dt, 3.0)
	else:
		_shuffle = false
	_arms_tick_work(dt, moving)


## The rest of his fight tick once he has moved, or stood and turned: his
## weapon and how he carries himself, what he's doing, and his quiet moments.
func _arms_tick_work(dt: float, moving: bool) -> void:
	var timed: bool = world.measure_details
	if timed:
		_weapon_tick(dt, moving, FireMode.NORMAL)
	else:
		_weapon_tick_work(dt, moving, FireMode.NORMAL)
	var stepping := moving or _shuffle
	var busy := moving or _sector != Vector3.ZERO  # on the move or watching his sector: not a quiet moment
	if _prone_back_goal != Vector3.INF or _prone_settle > 0.0:
		act = Act.WALK if _prone_back_speed > 0.0 else Act.IDLE
	elif native_carry and busy and not _debug_prone and ((goal_kind != MoveGoal.COVER and stance != Stance.PRONE and body.get_hesit_t() <= 0.0)
			if stepping else (posture != Post.STAND or body.get_stamina() >= 0.3)):
		# nothing more this tick asks what he's doing, so his body works it out
		# in the call that ends the tick (_posture_sanity). Not for a man who
		# may be crawling or blown: only the script can tell.
		_act_due = OWN_ACT | (OWN_ACT_MOVING if stepping else 0) | (OWN_ACT_KICK if door_kick else 0)
	elif timed:
		_choose_act(stepping)
	else:
		_choose_act_work(stepping)
	if busy:
		# (as SoldierDowntime.tick would find, after asking more)
		calm_t = 0.0
		if idle_act != 0:
			SoldierDowntime.end_idle(self)
		if native_carry:
			if moving:
				_march_on()
			else:
				_stand_on(stepping)
	else:
		SoldierDowntime.tick(self, dt, moving)


## A man on the move, on no way to cover and with nothing on his hands: his
## body can run his next ticks (SoldierBody.march), till something happens.
func _march_on() -> void:
	if goal_kind == MoveGoal.COVER or stance != Stance.AUTO or mounted != null or door_wait > 0.0 or task != "" or _shifting or _debug_prone \
			or not native_walk or _prone_back_goal != Vector3.INF or _prone_back_speed != 0.0 or _prone_settle != 0.0:
		return
	body.may_march(8.0 * drive, base_y)


## A man halted where he watches his sector goes on doing the same, tick after
## tick, till something happens: his body can run those ticks (SoldierBody.stand),
## told here what it hasn't of him; whether it can. Not for a man with anything on his hands,
## or in water.
func _stand_on(stepping: bool) -> bool:
	if stepping or stance != Stance.AUTO or mounted != null or door_wait > 0.0 or task != "" or _debug_prone \
			or _prone_back_goal != Vector3.INF or _prone_back_speed != 0.0 or _prone_settle != 0.0:
		return false
	var at := position
	var water := world.water
	if water != null and (at.x != _dry_at.x or at.z != _dry_at.z or water.version != _dry_v):
		return false
	if _gy_rev >= 0 and (at.x != _gy_x or at.z != _gy_z):
		return false
	var off := Defs.flat(cover_pos - at).length()
	body.may_stand(at, base_y + _gy, _sector, 8.0 * drive, _gy_rev, _gy_t, water.version if water != null else -1,
			int(off > 0.02 and off < 0.9) | int(_sep != Vector3.ZERO) << 1 | int(_prone_retry > 0.0) << 2 | int(_watching) << 3 | int(roe == Roe.FREE) << 4, _peek_from, _up_supp)
	return true


# (his quiet moments: SoldierDowntime; how a fight changes him: SoldierTemperament)


func _choose_act(moving: bool) -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_choose_act_work(moving)
	if stamp:
		world.detail("_choose_act", stamp)


func _choose_act_work(moving: bool) -> void:
	if moving and body.hesit_t > 0.0:
		moving = false
	if door_wait > 0.0:
		act = Act.KICK if door_kick else Act.IDLE
	elif reload_t > 0.0:
		act = Act.RELOAD
	elif world.time - last_shot_t < 0.35:
		act = Act.SHOOT
	elif moving:
		if (goal_kind == MoveGoal.COVER or stance == Stance.PRONE) and _crawling():
			act = Act.CRAWL
		elif slide_t > 0.0:
			act = Act.SLIDE
		elif vaulting:
			act = Act.VAULT
		else:
			act = Act.RUN if _speed(true) > 3.2 else Act.WALK
	else:
		act = Act.IDLE
		# blown after a long rush: bent over, hands on his knees
		if posture == Post.STAND and body.stamina < 0.3 and world.time - last_shot_t > 1.5 and not _target_valid(target):
			act = Act.WINDED


func _lean_post() -> int:
	var right := Vector3(cos(rotation.y), 0, -sin(rotation.y))
	return Post.LEAN_R if lean_dir.dot(right) > 0.0 else Post.LEAN_L


## Fighting from a barrier: come up, find the target, fire a few bursts, get
## back down - reload only while down - and every so often move along the
## wall before coming up again, especially if they had him spotted. If no-one
## else near him is firing he stays up a little longer; pinned, a regular
## waits for the fire to slacken, a fighter may hold his rifle up over the
## wall and fire blind.
func _cover_cycle(dt: float, w: Dictionary, want_fire: bool, pinned: bool) -> void:
	peek_t -= dt
	# nothing to shoot at and nobody shooting at him: up over the top keeping
	# watch, the weapon on the wall - not curled up behind it. The first round
	# that cracks past and he's down.
	var calm := not want_fire and not pinned and body.suppression < 12.0 and world.time - _supp_t > 4.0 and reload_t <= 0.0 and body.hit_dirt_t <= 0.0
	if calm:
		if not peek_up:
			peek_up = true
			_peek_from = world.time
			_up_supp = body.suppression
		blind = false
		_watching = true
		return
	if _watching:
		_watching = false
		if want_fire and peek_up:
			# already up and looking: he opens fire from there
			peek_t = world.rng.randf_range(2.2, 4.0)
			_peek_from = world.time - 0.4
			_up_supp = body.suppression
			_stayed = false
		else:
			peek_up = false
			peek_t = world.rng.randf_range(0.6, 1.4)
		return
	if peek_up:
		# drew fire: once he's got a burst off, rounds start cracking round his head
		var drew := body.suppression - _up_supp > 28.0 and world.time - _peek_from > 1.1
		# (a pinned man's snap shot is short already: it's peek_t that ends it)
		var done := peek_t <= 0.0 or reload_t > 0.0 or not want_fire or drew or body.suppression >= 88.0
		var gun := w.has("deploy")
		if gun:
			# a tripod gun stays up on the wall firing for as long as there's
			# something to fire at: it's down only when it draws too much fire
			done = reload_t > 0.0 or not want_fire or drew or pinned or body.suppression >= 88.0
		if done and peek_t <= 0.0 and not drew and not pinned and want_fire and reload_t <= 0.0 and not _stayed and not _buddy_up():
			_stayed = true
			peek_t = world.rng.randf_range(0.8, 1.6)
			done = false
		if done:
			if drew and world.settings.get("debug", false):
				world.stat("t%d_drew" % team)
			peek_up = false
			blind = false
			# they had him zeroed: give it a moment before trying again
			peek_t = world.rng.randf_range(0.6, 1.4) * (1.8 if body.suppression > 30.0 else 1.0) * (2.2 if drew else 1.0)
			if gun:
				return  # (the gun stays where it's set up: the belt runs out on its own)
			# a fresh magazine while he's down - and someone else up meanwhile
			if not w.is_empty() and int(w.ammo) < 9000 and mag < int(w.get("mag", 30)) * 0.5 and reserve > 0:
				_start_reload()
				_call_cover()
			elif drew or (cover_type == Cov.LOW and world.rng.randf() < 0.2):
				_shift_along()
		return
	if peek_t > 0.0 or reload_t > 0.0 or not want_fire:
		return
	if pinned:
		if team == 1 and cover_type == Cov.LOW and cover_h >= Cover.PRONE_MAX and _target_valid(target) and world.rng.randf() < 0.4:
			blind = true
			peek_up = true
			peek_t = world.rng.randf_range(1.0, 2.0)
			world.stat("blind_fire")
		elif world.rng.randf() < 0.22 + (0.15 if cover_mat >= Cover.HARD else 0.0) + (0.1 if world.in_trench(position) else 0.0):
			peek_up = true  # pinned men still snap off the odd shot - briefly (more often behind something solid)
			peek_t = world.rng.randf_range(0.9, 1.6)
		else:
			peek_t = world.rng.randf_range(0.5, 1.1)
			return
	else:
		peek_up = true
		peek_t = world.rng.randf_range(2.2, 4.0)
	_peek_from = world.time
	_up_supp = body.suppression
	_stayed = false
	if world.settings.get("debug", false):
		world.stat("t%d_peek" % team)


func _weapon_tick(dt: float, moving: bool, mode: FireMode) -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_weapon_tick_work(dt, moving, mode)
	if stamp:
		world.detail("_weapon_tick", stamp)


## Less fire than this pins nobody, however shaken his squad or careful the
## man (Squad.PIN_BY_MORALE at its lowest, 30, less 8 for his own caution).
const PINS_NOBODY := 20.0


## (FL_GD_CARRY set: how each man carries himself, and what he's doing, are
## worked out in GDScript, as before SoldierBody.carry; for comparing the two)
static var native_carry := not OS.has_environment("FL_GD_CARRY")
## SoldierBody.carry's answer (as there): his posture in the low three bits
const _CARRY_SHOOT := 8
const _CARRY_DOWN := 16
const _CARRY_SIGHTED := 32
const _CARRY_PRONE_ASKED := 64


## His gun and how he carries himself. For a man on no stance order, not
## fighting over or round a barrier, his body picks his posture and says
## whether he could fire from it (SoldierBody.carry, the same choices as the
## script's below, which is for everyone else and whatever it can't answer:
## water underfoot, a new look for room to lie down).
## (Most men who come here can't fire, and many are only walking, so each
## thing is asked where its answer is first needed, not for everyone at the top.)
func _weapon_tick_work(dt: float, moving: bool, mode: FireMode) -> void:
	fire_t -= dt
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0:
			_finish_reload()
	# (read once: nothing in this tick changes it before he fires)
	var supp: float = body.get_suppression()
	var w := gun_override if not gun_override.is_empty() else wdef  # (cur_weapon)
	# a shaken squad is pinned sooner; a man who'll take a risk comes up
	# under fire a cautious one would wait out
	var pinned := supp > PINS_NOBODY and supp >= (squad.pin_at() if squad else 60.0) + 8.0 * drive
	var aiming := false
	var target_ok := false
	var own_cf := false
	var cf := false
	var want_fire := false
	var shoot_ok := false
	var carried := -1
	if native_carry and mode == FireMode.NORMAL and stance == Stance.AUTO and not (moving and goal_kind == MoveGoal.COVER):
		carried = body.carry(moving, pinned, _shifting, _sector != Vector3.ZERO,
				position == _dry_at or world.water == null, _prone_back_goal != Vector3.INF or _prone_back_speed != 0.0 or _prone_settle != 0.0, world.time)
	if carried >= 0:
		if carried & _CARRY_DOWN:
			peek_up = false
		if carried & _CARRY_SIGHTED:
			blind = false
		if carried & _CARRY_PRONE_ASKED and _prone_retry > 0.0:
			_prone_retry = maxf(0.0, _prone_retry - dt)
		posture = (carried & 7) as Post
		if not carried & _CARRY_SHOOT:
			return
		if moving and target == null and not body.get_gunner() and cf_until <= world.time \
				and (squad == null or squad.cover_fire_until <= world.time) and not wdef.has("deploy"):
			return  # at a walk, with nothing to fire at
		shoot_ok = true
	else:
		if moving and supp <= PINS_NOBODY and goal_kind != MoveGoal.COVER and stance == Stance.AUTO and mode == FireMode.NORMAL:
			# walking, with little fire about, no cover to get to and no word on how
			# to carry himself: he walks upright whatever else is going on
			# (everything below comes to the same, and in water he stands anyway)
			peek_up = false
			blind = false
			if _prone_back_goal != Vector3.INF or _prone_back_speed != 0.0 or _prone_settle != 0.0:
				_cancel_prone_backstep()
			posture = Post.STAND
			if move_mode != 0 or _shifting or reload_t > 0.0:
				return  # no shooting at a run, or with the magazine out
			if target == null and not body.get_gunner() and cf_until <= world.time \
					and (squad == null or squad.cover_fire_until <= world.time) and not wdef.has("deploy"):
				return  # at a walk, with nothing to fire at
		# Only a crew or a man peeking out of cover needs to pick a target
		# before he knows whether he can shoot. Everyone else waits until
		# the weapon is ready, his stance allows it and he has room.
		aiming = mode == FireMode.CREW or (not moving and at_cover and (cover_type == Cov.LOW or cover_type == Cov.LEAN))
		var have_target := false
		if aiming:
			have_target = target != null and _target_valid(target)
			own_cf = cf_until > world.time
			cf = own_cf or (squad != null and squad.cover_fire_until > world.time)
			target_ok = have_target and may_engage(target)
			want_fire = target_ok or (cf and may_fire())
		var want := Post.STAND
		if mode == FireMode.ESCORT:
			want = Post.STAND
			shoot_ok = true
		elif mode == FireMode.CREW:
			# behind the gun: kneeling in a nest, standing on the fire step of a
			# trench bay; under fire too heavy to work the gun he gets down
			var bay: bool = mounted != null and mounted.variant == 1
			var down := supp >= 88.0
			want = (Post.CROUCH if bay else Post.PRONE) if down else (Post.STAND if bay else Post.CROUCH)
			shoot_ok = not down
			peek_up = false
			if not have_target and not cf:
				_face(cover_threat, dt, 3.0)
		elif moving:
			if _crawling():
				want = Post.PRONE
			elif goal_kind == MoveGoal.COVER and Defs.flat(goal - position).length() < 4.0 and _danger():
				want = Post.CROUCH  # the last few metres to the wall, or along it: bent double
			else:
				want = Post.CROUCH if (move_mode == 0 and supp > 20.0) else Post.STAND
			shoot_ok = move_mode == 0 and want != Post.PRONE and not _shifting
			peek_up = false
			blind = false
		elif at_cover and cover_type == Cov.LOW and cover_h <= 0.0 and mounted == null:
			# in the trees or a fold of ground with nothing to get behind: down on a knee and fight
			want = Post.PRONE if pinned else Post.CROUCH
			shoot_ok = true
			peek_up = false
		elif at_cover and (cover_type == Cov.LOW or cover_type == Cov.LEAN):
			_cover_cycle(dt, w, want_fire, pinned)
			if cover_type == Cov.LOW:
				want = _over_post(peek_up) as Post if cover_h > 0.0 else (Post.STAND if peek_up else Post.CROUCH)
			else:
				if peek_up:
					_face_now(cover_threat)
					want = _lean_post() as Post
				else:
					want = Post.STAND
			# coming up takes a moment: find the target, settle the weapon on the wall
			shoot_ok = peek_up and (blind or world.time - _peek_from > 0.35)
		elif at_cover and cover_type == Cov.HIDE:
			want = Post.CROUCH
			shoot_ok = true
		else:
			if pinned:
				want = Post.PRONE
			elif supp > 5.0 or not vis_targets.is_empty() or (squad != null and squad.in_combat()):  # (_danger)
				want = Post.PRONE if supp > 35.0 else Post.CROUCH
			elif _sector != Vector3.ZERO:
				# out in the open at a halt: take a knee; the gun goes down on its bipod
				want = Post.PRONE if is_mg else Post.CROUCH
			else:
				want = Post.STAND
			# pinned flat in the open he mostly hugs the ground: now and then he
			# lifts his head and fires a burst
			shoot_ok = not pinned or fmod(world.time + float(eid % 13) * 0.37, 4.0) < 1.3
		if pinned and want == Post.STAND and mode != FireMode.ESCORT and mode != FireMode.CREW:
			want = Post.CROUCH
		if stance != Stance.AUTO and mode == FireMode.NORMAL and not _crawling():
			var r := _stance_post(want, pinned)
			want = r[0]
			shoot_ok = shoot_ok and r[1]
		if body.get_hit_dirt_t() > 0.0 and mode != FireMode.ESCORT and not moving:
			want = Post.PRONE
			shoot_ok = false
		if position != _dry_at and world.water != null:
			if not _on_water_cell():
				_dry_at = position
			elif world.water.depth_at(position) > 0.15:
				want = Post.STAND
		# A brief duck should not abandon a useful firing position.
		if want == Post.PRONE and not moving and mode == FireMode.NORMAL and (not at_cover or pinned):
			if not _prepare_prone(dt):
				want = Post.CROUCH
				if _prone_back_goal != Vector3.INF or _prone_settle > 0.0: shoot_ok = false
		else:
			if _prone_back_goal != Vector3.INF or _prone_back_speed != 0.0 or _prone_settle != 0.0:
				_cancel_prone_backstep()
			if want == Post.PRONE and not _room_for_prone(): want = Post.CROUCH
		posture = want
	if not shoot_ok or reload_t > 0.0 or w.is_empty() or (fire_t > 0.0 and ((srv and mounted == null) or crew_mount() == null)):
		return
	if supp >= 88.0 and mode != FireMode.ESCORT:
		return
	if not aiming:
		target_ok = target != null and _target_valid(target) and may_engage(target)
		own_cf = cf_until > world.time
		cf = own_cf or (squad != null and squad.cover_fire_until > world.time)
		want_fire = target_ok or (cf and may_fire())
	if not want_fire and gun_override.is_empty() and not is_mg and not w.has("deploy"):
		return  # nothing to fire at, and no machine gun to keep on where they were last seen
	if squad and squad.ambush and mode == FireMode.NORMAL and forced_target == null and not w.has("aim") and not w.has("deploy"):
		return  # holding fire till the leader springs it (a sniper's shot doesn't spring it: they can't tell where it came from;
		# a tripod gun is there to pin them at range, not to wait for them)
	var tripod := w.has("deploy") and mode == FireMode.NORMAL
	if tripod and not _gun_ready(w, dt, moving, want_fire):
		# (still getting the gun down and the belt on: only a man on top of him gets a burst from the hip)
		if not (target_ok and Defs.flat(target.position - position).length() < HIP_FIRE):
			return
	var aim_ent: Entity = null
	var aim_pt := Vector3.INF
	if blind and target_ok:
		aim_ent = target  # roughly where he last saw him, head down
		aim_pt = target.position + Vector3(world.rng.randf_range(-1.5, 1.5), world.rng.randf_range(0.5, 1.8), world.rng.randf_range(-1.5, 1.5))
	elif target_ok and _has_los_now(target):
		aim_ent = target
		aim_pt = _aim_point(target)
	elif not may_fire():
		return  # holding his fire: no covering fire, no shots at where they were
	elif w.has("aim"):
		return  # (a sniper fires at a man he has in his sights, never at ground)
	elif cf and Defs.flat((cf_pos if own_cf else squad.cover_fire_pos) - position).length() < float(w.range) * 1.1:
		var cfp: Vector3 = cf_pos if own_cf else squad.cover_fire_pos
		if w.has("supp_r"):
			aim_pt = _beaten_zone(cfp)
		else:
			aim_pt = cfp + Vector3(world.rng.randf_range(-2.5, 2.5), world.rng.randf_range(0.6, 1.4), world.rng.randf_range(-2.5, 2.5))
	elif squad and (is_mg or not gun_override.is_empty()):
		# a machine gun keeps firing on where they went to ground: that's how
		# it pins them (a tripod gun longer, sweeping the ground round the spot)
		var lk: Dictionary = squad.last_known_near(position, float(w.range), LK_SUPPRESS if tripod else 5.0)
		if not lk.is_empty():
			if tripod:
				aim_pt = _beaten_zone(lk.pos)
				if world.time - float(lk.t) > 1.5:
					remark(Personality.SUPPRESS, Barks.SUPPRESS)
			else:
				aim_pt = lk.pos + Vector3(world.rng.randf_range(-1.5, 1.5), 1.0, world.rng.randf_range(-1.5, 1.5))
	if aim_pt == Vector3.INF:
		return
	var aim_dir := Defs.flat(aim_pt - position).normalized()
	if mode == FireMode.CREW and mounted and not mounted.mg_covers(aim_dir):
		return  # outside the gun's arc
	if mode != FireMode.ESCORT and not (posture == Post.LEAN_L or posture == Post.LEAN_R):
		if blind and cover_n != Vector3.ZERO and aim_dir.dot(cover_n) < 0.5:
			return  # he can't hold it over the wall that far round
		if crew_mount() != null:
			_face(aim_dir, dt)
			if absf(wrapf(Defs.yaw_of(aim_dir) - rotation.y, -PI, PI)) > 0.035:
				return
		else:
			_face_now(aim_dir)
	if fire_t > 0.0:
		return
	if w.has("aim") and not _sights_on(aim_ent, w):
		return
	_shoot(aim_pt, aim_ent, moving, cf, 1.0 if not tripod or set_up >= float(w.deploy) else HIP_ACC)


## A tripod gun (a section's GPMG) fires only once it's down: the legs out, the
## gun on its cradle, the belt fed and the sights set. True once it's ready
## where he's stopped; moving packs it up again.
func _gun_ready(w: Dictionary, dt: float, moving: bool, want_fire: bool) -> bool:
	if moving:
		set_up = 0.0
		return false
	var was := set_up
	set_up += dt
	var need := float(w.deploy)
	if was < need and set_up >= need and want_fire:
		world.stat("mg_set_up")
		remark(Personality.GUN_UP, Barks.GUN_UP)
	return set_up >= need


## Where a tripod gun's next burst goes when it's laid on an area: the gunner
## traverses the gun steadily across the beaten zone and works it up and down
## the slope, so every yard of it gets rounds in turn (and every man in it
## hears them crack past).
func _beaten_zone(c: Vector3) -> Vector3:
	var to := Defs.flat(c - position)
	var fwd := to.normalized() if to.length() > 0.5 else Defs.dir_of(rotation.y)
	var across := fwd.cross(Vector3.UP)
	var t := world.time * 0.55 + float(eid % 17) * 0.7
	var sweep := sin(t) * BEATEN_W + world.rng.randf_range(-0.8, 0.8)
	var depth := sin(t * 2.3) * BEATEN_D + world.rng.randf_range(-1.0, 1.0)
	return c + across * sweep + fwd * depth + Vector3(0, world.rng.randf_range(0.3, 1.1), 0)


## A sniper lays his sights on a new mark before he fires (his spotter beside
## him calling the range and the wind cuts it short); the rounds after the
## first follow on at the rifle's pace. True once the shot is ready.
func _sights_on(e: Entity, w: Dictionary) -> bool:
	if e == null:
		return false
	if e != _aim_on:
		_aim_on = e
		var aim := float(w.aim) * world.rng.randf_range(0.8, 1.25)
		var sp := spotter_near()
		if sp:
			aim *= SPOTTED_AIM
			if world.rng.randf() < 0.5:
				sp.remark(Personality.SPOT, Barks.SPOTTER_CALL, false)
		_aim_ready = world.time + aim
	return world.time >= _aim_ready


## A sniper's round has found its mark: his spotter (or he) says so, and
## he picks the next.
func sniped(o: Soldier) -> void:
	if o.life == Life.ALIVE:
		return
	_aim_on = null
	world.stat("sniper_kill")
	var sp := spotter_near()
	(sp if sp else self).remark(Personality.SNIPE, Barks.SNIPE)


## His spotter, if he's alive and lying beside him.
func spotter_near() -> Soldier:
	if squad == null:
		return null
	for m in squad.alive_members():
		if m != self and m.udef.get("spotter", false) and m.position.distance_squared_to(position) < 64.0:
			return m
	return null


## `steady`: how much surer the shot is than a rifleman's on the move or at
## rest (a player's commander: his rifle up at his shoulder, or fired from the
## hip; standing, kneeling or lying down).
func _shoot(aim_pt: Vector3, aim_ent: Entity, moving: bool, cover_fire: bool, steady := 1.0, zone := 0.0) -> void:
	var w := cur_weapon()
	var infinite := int(w.ammo) >= 9000
	if mag <= 0 and not infinite:
		_start_reload()
		return
	var low := not infinite and total_ammo() < int(w.ammo * 0.3)
	if burst_left <= 0:
		var b: Vector2i = w.burst
		burst_left = 1 if low else world.rng.randi_range(b.x, b.y)
		if low and not low_ammo_said:
			low_ammo_said = true
			world.stat("low_ammo")
			remark(Personality.LOW_AMMO, Barks.LOW_AMMO, true)
	if not infinite:
		mag -= 1
	burst_left -= 1
	last_shot_t = world.time
	act = Act.SHOOT
	var muzzle := eye_pos() + Defs.dir_of(rotation.y) * 0.55 - Vector3(0, 0.08, 0)
	if zone > 0.0:
		# (a player's own shot: from just under the sight he laid it with, or a
		# wall he can see over would stop it)
		var from := CommanderBody.eye(self)
		muzzle = from + (aim_pt - from).normalized() * 0.3 - Vector3(0, 0.05, 0)
	if crew_mount() != null:
		muzzle = mounted.mg_muzzle(rotation.y)
	var accm := 1.0
	if blind:
		# the weapon held up over the top, nobody looking down the sights
		muzzle = position + cover_n * 0.55 + Vector3(0, cover_h + 0.12, 0)
		accm *= 0.12
	if moving:
		accm *= 0.55
	if not gun_override.is_empty():
		accm *= 1.15
	if squad:
		accm *= squad.acc_mult()  # shaken men snatch their shots
		if squad.ambush_t > world.time:
			accm *= 1.3  # the first volley of an ambush, at men who didn't know they were there
	accm *= 0.75 + 0.25 * clampf(body.stamina / 0.5, 0.0, 1.0)  # the muzzle heaving with his breathing
	accm *= steady
	world.combat.fire_bullet(self, muzzle, aim_pt, aim_ent, w, accm, zone)
	if burst_left <= 0:
		# a man under fire shoots less: longer between bursts the more rounds
		# are cracking past him (that's what winning the firefight means)
		var supp_k := 1.0 + clampf(body.suppression - 20.0, 0.0, 80.0) / 40.0
		fire_t = world.rng.randf_range(0.5, 1.2) * (2.4 if low else 1.0) * (0.65 if cover_fire else 1.0) * supp_k
	else:
		fire_t = float(w.interval) * world.rng.randf_range(0.9, 1.25)
	if mag <= 0 and reserve > 0 and not infinite:
		_start_reload()


func _start_reload() -> void:
	if reserve <= 0 or reload_t > 0.0:
		return
	var w := cur_weapon()
	reload_t = float(w.get("reload", 2.0))
	if w.has("shells"):
		# (a shell at a time: ShellLoad)
		load_step = ShellLoad.first(mag)
		load_stop = false
		reload_t = float(ShellLoad.TIME[load_step]) + (ShellLoad.AFTER_SHOT if mag <= 0 and world.time - last_shot_t < ShellLoad.AFTER_SHOT else 0.0)
	burst_left = 0
	if world.rng.randf() < 0.3:
		say(line(Personality.RELOAD, Barks.RELOAD))


func _finish_reload() -> void:
	var full := int(cur_weapon().get("mag", 30))
	if load_step != ShellLoad.Step.NONE:
		# (one shell in, or his gun rolled over or back: and on to the next step of it)
		if ShellLoad.adds(load_step) and mag < full and reserve > 0:
			mag += 1
			reserve -= 1
		load_step = ShellLoad.next(load_step, mag, full, reserve, load_stop)
		reload_t = maxf(reload_t, -World.SIMULATION_STEP) + float(ShellLoad.TIME[load_step]) if load_step != ShellLoad.Step.NONE else 0.0
		ctl_news = true
		return
	# (the rounds left in the old magazine stay his: only what's missing is taken)
	var take := mini(maxi(full - mag, 0), reserve)
	mag += take
	reserve -= take


# --- special attacks ---------------------------------------------------------------

func _begin_action(kind: String, dur: float, data: Dictionary) -> void:
	act_kind = kind
	act_t = dur
	act_data = data
	stop_moving()
	match kind:
		"throw", "rethrow", "throw_in":
			act = Act.THROW
		"kick", "door_kick":
			act = Act.KICK
		"cook":
			act = Act.COOK
		"melee":
			act = Act.MELEE
		"pickup":
			act = Act.PICKUP
		"launch", "launch_drone", "mortar":
			act = Act.LAUNCH
	if data.has("pos"):
		_face_now(Defs.flat(data.pos - position))
	elif data.has("target") and data.target is Entity:
		_face_now(Defs.flat(data.target.position - position))


func _action_tick(_dt: float) -> void:
	if act_kind == "mortar":
		posture = Post.CROUCH
		return
	if act_kind == "cook":
		return  # holding it in whatever stance he's in
	if act_kind == "kick" or act_kind == "door_kick":
		posture = Post.STAND
		return
	if act_kind == "launch" or act_kind == "throw" or act_kind == "rethrow" or act_kind == "throw_in":
		posture = Post.STAND if act_kind != "launch" else Post.CROUCH
		if act_data.has("target") and act_data.target is Entity and not act_data.target.gone:
			_face_now(Defs.flat(act_data.target.position - position))


func _action_done() -> void:
	var k := act_kind
	act_kind = ""
	act = Act.IDLE
	if k == "cook" and not _queued_throw.is_empty():
		var qt := _queued_throw
		_queued_throw = {}
		_begin_action("throw", 0.6, qt)
		say(line(Personality.FRAG, Barks.FRAG), true)
		return
	match k:
		"throw":
			world.combat.throw_grenade(self, act_data.pos, String(act_data.kind), float(act_data.get("fuse", 3.4)))
		"throw_in":
			bt_breach_g = world.combat.throw_grenade_low(self, act_data.pos, float(act_data.get("fuse", 3.4)))
		"kick":
			var kg: Projectile = act_data.get("g")
			if kg and not kg.gone and kg.held_by == null and Defs.flat(kg.position - position).length() < 1.4:
				kg.kick(self, act_data.v)
				world.stat("kicked")
			body.hit_dirt_t = maxf(body.hit_dirt_t, 1.6)  # and down
		"pickup":
			var g: Projectile = act_data.get("g")
			if g and not g.gone and g.held_by == self:
				var tp := SoldierSpecialWeapons.rethrow_target(self, g)
				_begin_action("rethrow", 0.3, {"g": g, "pos": tp})
		"rethrow":
			var g: Projectile = act_data.get("g")
			if g and not g.gone and g.held_by == self:
				g.release_throw(self, act_data.pos)
				world.stat("throwback")
				say("Throwing it back!", true)
		"door_kick":
			var dr: Structure = act_data.get("door")
			if dr and not dr.gone:
				dr.open_door(self, true)
		"melee":
			world.combat.melee_hit(self, act_data.get("target"))
		"launch":
			var t: Entity = act_data.get("target")
			if t and not t.gone:
				if act_data.get("aa", false):
					AirDefence.of(world).fire_manpads(self, t)
				else:
					world.combat.fire_rocket(self, t)
		"mortar":
			world.combat.fire_mortar(self, position + Vector3(0, 1.0, 0), act_data.pos, String(act_data.kind), "mortar", act_data.get("fm", []) as Array)
		"launch_drone":
			var t2: Entity = act_data.get("target")
			if t2 and not t2.gone:
				drone_ctrl = world.combat.launch_drone(self, t2)
				if drone_ctrl:
					task = SoldierTask.PILOT


var _queued_throw: Dictionary = {}  # the throw that follows cooking it


func resupply(dt: float) -> void:
	if wdef.is_empty() or int(wdef.ammo) >= 9000:
		return
	var mx := int(wdef.ammo)
	if total_ammo() < mx:
		reserve = mini(mx - mag, reserve + int(60.0 * dt) + 1)
		out_said = false
		low_ammo_said = false
		if mag <= 0:
			_start_reload()
	if world.rng.randf() < dt * 0.1:
		frags = mini(int(udef.frags) + (1 if world.rules.has_upgrade(team, "grenades") else 0), frags + 1)
		smokes = mini(int(udef.smokes), smokes + 1)
	if world.rng.randf() < dt * 0.12:
		rockets = mini(int(udef.get("rockets", 0)), rockets + 1)
	if manpads < int(udef.get("manpads", 0)) and world.rng.randf() < dt * 0.08:
		manpads += 1
	if world.rng.randf() < dt * 0.05:
		drones_left = mini(int(udef.get("drones", 0)), drones_left + 1)
	if world.rng.randf() < dt * 0.2:
		mortar_rounds = mini(int(udef.get("mortar", 0)), mortar_rounds + 1)


func _return_to_hold() -> void:
	task = ""
	task_ent = null
	task_ent2 = null
	backwards = false
	at_cover = false
	next_cover_eval = 0.0
	if Defs.flat(position - hold_pos).length() > leash:
		go_to(hold_pos, "slot", 1)


# --- orders from Squad or the player (the orders themselves: SoldierOrders) --------------

func can_take_orders() -> bool:
	if life != Life.ALIVE or ctl_peer != 0:
		return false  # (a commander in his player's hands takes them from nobody else)
	if task in _TASKS_NO_ORDERS:
		return false
	if task == SoldierTask.RESCUE and task_phase >= 1:
		return false
	return true


func cmd_move(slot: Vector3, mode: int, face: Vector3) -> void:
	SoldierOrders.move(self, slot, mode, face)


## Contact: down where he is - the best cover a few metres round him - facing
## the enemy, and return fire; the squad moves on when it has the upper hand.
func cmd_halt(face: Vector3) -> void:
	SoldierOrders.halt(self, face)


## Keep station in the squad's formation (no change of task, no fuss).
func follow_to(p: Vector3, mode: int, face: Vector3, near := 3.0) -> void:
	if not can_take_orders() or task != "":
		return
	hold_pos = p
	hold_face = face
	at_cover = false
	if is_moving() and Defs.flat(goal - p).length() < near:
		move_mode = mode
		return
	go_to(p, "slot", mode)


func cmd_attack(t: Entity, slot: Vector3) -> void:
	SoldierOrders.attack(self, t, slot)


func cmd_retreat(p: Vector3) -> void:
	SoldierOrders.retreat(self, p)


func cmd_throw(p: Vector3, kind: String) -> void:
	SoldierOrders.throw_at(self, p, kind)


# --- standing orders: stance and fire discipline ------------------------------------

## Rounds coming his way: a "return fire" man (and his whole squad) may answer.
func _fired_on() -> void:
	fired_on_t = world.time
	if squad:
		squad.fired_on_t = world.time


## He or his squad has been shot at lately.
func fired_on() -> bool:
	return world.time - fired_on_t < FIRED_ON_S or (squad != null and world.time - squad.fired_on_t < FIRED_ON_S)


## His fire discipline lets him open fire at all: covering fire, a grenade,
## a shot at where they were last seen.
func may_fire() -> bool:
	return roe == Roe.FREE or (roe == Roe.RETURN and fired_on())


## He may shoot at this one: fire at will (or fired on), the man he was told
## to attack, or anyone close enough to be overrunning him - holding fire
## never means letting them walk into the hole with you.
func may_engage(e: Entity) -> bool:
	if roe == Roe.FREE or e == forced_target or may_fire():
		return true
	if e == null or e.gone:
		return false
	return Defs.flat(e.position - position).length() < OVERRUN_R


const _RANK := {Post.PRONE: 0, Post.CROUCH: 1, Post.STAND: 2, Post.LEAN_L: 2, Post.LEAN_R: 2}


## The posture his stance order gives, and whether he can still fire from it
## where he is: lying down behind a wall he can't fire over it, and kneeling
## by a corner he can't lean round it. A pinned man won't stand up, whatever
## he's told.
func _stance_post(want: int, pinned: bool) -> Array:
	var ordered: int = Post.PRONE if stance == Stance.PRONE else (Post.CROUCH if stance == Stance.CROUCH else Post.STAND)
	if ordered == Post.STAND and pinned:
		ordered = Post.CROUCH
	if ordered == Post.STAND and (want == Post.LEAN_L or want == Post.LEAN_R):
		return [want, true]  # leaning round a corner is standing
	var can := true
	if at_cover and cover_type == Cov.LEAN:
		can = ordered == Post.STAND
	elif _over():
		can = _RANK[ordered] >= _RANK[_over_post(true)]
	return [ordered, can]


## A standing order to him alone (o "stance"/"roe") or to his squad: it sticks
## until changed, through every other order. Nothing else changes: he doesn't
## leave his squad's formation for it.
func set_standing(kind: String, value: int) -> void:
	SoldierOrders.set_standing(self, kind, value)


## A direct order from the player to this one soldier. He leaves the squad's
## formation (still shares what it knows) until the squad is given an order.
func unit_order(d: Dictionary) -> void:
	SoldierOrders.unit_order(self, d)


func cmd_stop() -> void:
	SoldierOrders.stop(self)


func _clear_task() -> void:
	SoldierOrders.clear_task(self)


# --- damage / states ---------------------------------------------------------------------

## Fire coming from round the side of his wall (or from behind it) passes his
## cover by: it shelters him only from the front.
func _flanked(from_pos: Vector3) -> bool:
	if cover_type != Cov.LOW or cover_n == Vector3.ZERO or from_pos == Vector3.ZERO:
		return false  # (a wall in the open: indoors, round a corner or in a hide, every side counts)
	var to := Defs.flat(from_pos - position)
	return to.length() > 1.0 and to.normalized().dot(cover_n) < FLANKED_DOT


func add_suppression(amount: float, from_pos: Vector3) -> void:
	if life != Life.ALIVE:
		return
	if task == SoldierTask.RETREAT:
		amount *= 0.5  # running for it: heads down, legs going
	# cover stops the bullets, not the fear: rounds cracking overhead and
	# smacking into the wall in front of you still keep your head down
	var m := 1.0
	var cap := 100.0
	if mounted and mounted.skind != StructureKind.WATCHTOWER:
		m = 0.5
	elif at_cover and cover_type != Cov.NONE and not _flanked(from_pos):
		# rounds cracking overhead rattle anyone; rounds thumping into sandbags
		# a foot from your face rattle you less than ones coming through a hedge
		m = Cover.SUPP[cover_mat] if cover_mat >= 0 else 0.62
		if cover_mat >= 0 and not peek_up:
			cap = Cover.SUPP_CAP[cover_mat]
	if world.in_trench(position) and not TrenchSpots.trench_enfiladed(world, position, from_pos):
		m *= 0.5  # dug into a trench: the parapet takes it (unless the gun's firing straight down the bay)
	# the same fire rattles a nervous man more than a steady one, and a man
	# the fight has worn down most of all
	m *= clampf(1.0 - 0.15 * nerve_now(), 0.82, 1.25)
	var was_supp := body.suppression
	var shaken := minf(maxf(cap, was_supp), was_supp + amount * m)
	body.suppression = shaken
	# a nervous man pinned for the first time in a while: you see him start
	if was_supp < 60.0 and shaken >= 60.0 and temper == Personality.NERVOUS and world.time > _fear_t:
		_fear_t = world.time + 30.0
		world.emote(self, Personality.MOOD_FEAR)
	_supp_t = world.time
	_fought = true
	_fired_on()
	if squad and world.time > reveal_t:
		reveal_t = world.time + 1.0
		squad.report_pos(from_pos)
	if shaken >= 60.0 and world.rng.randf() < 0.05:
		say(line(Personality.PINNED, Barks.PINNED))


func take_damage(amount: float, src: Variant, _dir: Vector3, kind := "bullet") -> void:
	var was := life
	SoldierWounds.take(self, amount, src, _dir, kind)
	if src is Soldier and (src as Soldier).ctl_peer != 0 and amount > 0.0:
		CommanderBody.struck(src, self, was)


func _go_down() -> void:
	SoldierWounds.go_down(self)


func _die() -> void:
	SoldierWounds.die(self)


## The clients turn him into a ragdoll with this impulse: thrown by the blast
## that killed him, knocked back by the round, or he just slumps.
func _death_fx() -> void:
	if gone:
		return
	var kind := 2
	var imp := Vector3.ZERO
	var d := Defs.flat(_hit_dir)
	d = d.normalized() if d.length() > 0.05 else Defs.dir_of(rotation.y + PI)
	if flinging:
		kind = 1
		imp = fling_v
	elif _hit_kind == "explosion":
		kind = 1
		imp = d * 4.0 + Vector3.UP * 2.5
	elif _hit_kind in _HITS_CLOSE:
		kind = 0
		imp = d * 0.8
	# fling_v already contains the ballistic velocity; don't add running twice.
	var event := [Fx.DIE, eid, imp, kind, Vector3.ZERO if flinging else _death_velocity]
	if shot_in_head and _hit_kind == "bullet":
		event.append(NervousSystem.Part.HEAD)
	world.fx_event(event)


func _release_all() -> void:
	SoldierWounds.release_all(self)


func revive(full := false) -> void:
	SoldierWounds.revive(self, full)


func fling_from(c: Vector3, power: float) -> void:
	SoldierWounds.fling_from(self, c, power)


func flinch_from(_c: Vector3, dist: float, max_r: float) -> void:
	SoldierWounds.flinch_from(self, _c, dist, max_r)


# --- downed / dead / captive / hidden -------------------------------------------------------

func _dead(_dt: float) -> void:
	var lay := position
	position.y = lerpf(position.y, _ground(), 0.2) if carried_by.is_empty() else position.y
	if not carried_by.is_empty():
		act = Act.CARRIED
		var ok := false
		for b: Variant in carried_by:
			if is_instance_valid(b) and not b.gone and b.life == Life.ALIVE:
				ok = true
		if not ok:
			carried_by.clear()
			act = Act.IDLE
		return
	act = Act.IDLE
	if world.time - dead_t > DEAD_LIFE and not stretcher_claimed:
		world.despawn(self)
	elif position == lay and (_gy_rev < 0 or (_gy_x == lay.x and _gy_z == lay.z)):
		body.may_lie(lay, _gy_rev, _gy_t, dead_t + DEAD_LIFE)


# --- fast-roping (see FastRope.work) ------------------------------------------------

# the helicopter whose rope he's sliding down
var roped: Vehicle = null:
	set(v):
		roped = v
		_sync_special()


## Out of the door and onto the rope: the helicopter brings him down it.
func rope_out(v: Vehicle, at: Vector3, yaw: float) -> void:
	life = Life.ALIVE
	hidden_reason = ""
	hidden_in = null
	riding = null
	roped = v
	position = at
	rotation.y = yaw
	posture = Post.STAND
	act = Act.ROPE
	at_cover = false
	stop_moving()


## On the rope he does nothing but hold on (if she's gone from over him, he drops).
func _rope_hang() -> void:
	if not is_instance_valid(roped) or roped.gone:
		rope_fall(Vector3.ZERO)
		return
	if life == Life.ALIVE:
		posture = Post.STAND
		act = Act.ROPE


## Boots on the ground at the foot of the rope: let go, step clear, get down.
func rope_land(foot: Vector3) -> void:
	roped = null
	position = world.nav.nearest_walkable(foot)
	position.y = world.ground_y(position)
	_gy_t = -1.0
	act = Act.IDLE
	posture = Post.CROUCH
	at_cover = false
	next_cover_eval = 0.0
	hold_pos = position


## The rope's gone, or he's been hit on it: he falls the rest of the way,
## carrying the helicopter's speed, and the height decides how badly he's hurt
## (a couple of metres is a hard landing; from the top it breaks him).
func rope_fall(v: Vector3) -> void:
	roped = null
	var h := position.y - world.ground_y(position)
	flinging = true
	fling_v = Defs.flat(v) * 0.6 + Vector3.DOWN
	act = Act.FLUNG
	stop_moving()
	if h > 2.0 and (life == Life.ALIVE or life == Life.DOWNED):
		take_damage((h - 2.0) * 11.0, null, Vector3.DOWN, "fall")


func hide_in(reason: String, t: float, where: Structure) -> void:
	SoldierShelter.hide_in(self, reason, t, where)


func unhide(p: Vector3) -> void:
	SoldierShelter.unhide(self, p)


func enter_tent(tent: Structure) -> void:
	SoldierShelter.enter_tent(self, tent)


func _limp_tick(dt: float) -> void:
	posture = Post.STAND
	if _move_tick(dt, 1.3):
		act = Act.LIMP
		return
	act = Act.IDLE
	task = ""
	world.rules.rejoin_squad(self)


# --- squad tasks -----------------------------------------------------------------------------


func start_man(st: Structure) -> void:
	SoldierCrewPosts.start_man(self, st)


func release_mount(fall := false) -> void:
	SoldierCrewPosts.release_mount(self, fall)


## Seconds between one star shell of a fire mission and the next: the next
## goes up as the first is half burnt, so the ground stays lit.
const ILLUM_GAP := 18.0


## Mobile mortar teams: fire missions first, otherwise shell spotted enemies.
func _try_mortar() -> bool:
	if mortar_rounds <= 0 or world.time < mortar_cd or is_moving() or squad == null:
		return false
	var tp := Vector3.INF
	var kind := "he"
	var mission: Array = []
	if not squad.fire_queue.is_empty():
		var fm: Array = squad.fire_queue.pop_front()
		tp = fm[0]
		kind = fm[1]
		mission = fm.slice(2)
		var d := Defs.flat(tp - position).length()
		if not FireMission.in_range("mortar", d):
			squad.fire_queue.clear()
			say("Target's out of range!", true)
			return false
	else:
		if not may_fire():
			return false  # (a fire mission he's ordered to shoot goes ahead)
		mortar_cd = world.time + 2.0
		tp = world.rules.mortar_target(team, position, 30.0, 130.0)
		if tp == Vector3.INF:
			return false
	mortar_rounds -= 1
	mortar_cd = world.time + (ILLUM_GAP if kind == "illum" and SoldierCrewPosts.next_illum(squad.fire_queue) else 3.5)
	_begin_action("mortar", 1.0, {"pos": tp, "kind": kind, "fm": mission})
	if world.rng.randf() < 0.4:
		say(_pick(Barks.MORTAR))
	return true


## Incoming mortar rounds whistle: duck, or dive if it's landing right here.
func _react_shells(dive_only: bool) -> bool:
	for g in world.projectiles:
		if g.ptype != ProjectileKind.MORTAR or seen_grenades.has(g.eid):
			continue
		var rem: float = g.shell_t - g.life_t
		if rem > 1.6:
			continue
		var d := Defs.flat(g.target - position).length()
		if d > 14.0:
			continue
		seen_grenades[g.eid] = true
		say(line(Personality.INCOMING, Barks.INCOMING), d < 8.0)
		body.suppression = minf(100.0, body.suppression + 20.0)
		if d < 4.5 and not dive_only:
			SoldierReflexes.dive_from(self, g.target)
			return true
		body.hit_dirt_t = 2.5
	return false


func cmd_garrison(st: Structure) -> void:
	SoldierShelter.cmd_garrison(self, st)


## Go and climb into a friendly vehicle.
func order_board(v: Vehicle) -> void:
	SoldierShelter.order_board(self, v)


func order_tunnel(st: Structure) -> void:
	SoldierShelter.order_tunnel(self, st)


## Down the dugout stairs while the shells come over (see SquadBrain.shelter).
func order_dugout(st: Structure) -> void:
	SoldierShelter.order_dugout(self, st)


## Up the stairs and out into the trench. A section brought in on top of the
## dugout buries its entrance: the men dig themselves out, bruised and cut.
func leave_dugout() -> void:
	SoldierShelter.leave_dugout(self)


func _pilot_tick(dt: float) -> void:
	posture = Post.CROUCH
	act = Act.LAUNCH
	if drone_ctrl == null or drone_ctrl.gone or drone_ctrl.dead:
		drone_ctrl = null
		task = ""
		return
	_face(Defs.flat(drone_ctrl.position - position), dt, 4.0)


# --- replication -------------------------------------------------------------------------

## His whole record. (A battle's snapshots write it natively from his row, byte
## for byte the same: SoldierBody.wire_state.)
func write_state(b: StreamPeerBuffer) -> void:
	put_v3(b, position)
	put_ang(b, rotation.y)
	b.put_u8(life)
	b.put_u8(posture)
	b.put_u8(act)
	b.put_u8(flags)
	b.put_u8(int(clampf(hp / maxf(1.0, max_hp), 0.0, 1.0) * 255.0) if life == Life.ALIVE else int(clampf(bleed / maxf(1.0, bleed_max), 0.0, 1.0) * 255.0))
	b.put_u16(sid)
	b.put_u8(vis_mask)
	b.put_u8(int(body.suppression))
	var w := cur_weapon()
	b.put_u8(255 if w.is_empty() or int(w.ammo) >= 9000 else int(clampf(float(total_ammo()) / float(w.ammo), 0.0, 1.0) * 255.0))
	b.put_8(team)
	b.put_u8(doing)
	b.put_u32(doing_ent)
	b.put_u8(cov_code())


func read_state(b: StreamPeerBuffer) -> void:
	net_pos = get_v3(b)
	net_yaw = get_ang(b)
	life = b.get_u8()
	posture = b.get_u8()
	act = b.get_u8()
	flags = b.get_u8()
	hp_frac = b.get_u8() / 255.0
	sid = b.get_u16()
	vis_mask = b.get_u8()
	supp_net = b.get_u8()
	ammo_frac = b.get_u8() / 255.0
	team = b.get_8()
	doing = b.get_u8()
	doing_ent = b.get_u32()
	cov_net = b.get_u8()


const BODY_TURN_RATE := TAU  # half a turn in half a second


## The battle can reverse a route or change facing in a tick. Give the visible
## stride time to settle while keeping it within one boot length of the unit.
func _update_body(dt: float) -> void:
	body_offset = ip_offset() if srv else Transform3D.IDENTITY
	if life != Life.ALIVE or not debug_pose.is_empty() or act in _ACTS_NO_GROUND_SETTLE:
		_body_pos = Vector3.INF
		return
	var sample := transform * body_offset
	var here := sample.origin
	var yaw := sample.basis.get_euler().y
	if here == _body_pos and is_equal_approx(_body_yaw, yaw):
		return
	if not _body_pos.is_finite() or _body_pos.distance_squared_to(here) > 2.25:
		_body_pos = here
		_body_yaw = yaw
		return
	# Clients already ease snapshot positions in net_smooth. On the host, use
	# horizontal lag only so the boots still follow stairs and trench ground.
	var lag := Vector3.ZERO
	if srv:
		lag = (Defs.flat(_body_pos - here) * exp(-dt * 13.0)).limit_length(0.32)
		if lag.length_squared() < 0.000001:
			lag = Vector3.ZERO
	_body_pos = here + lag
	_body_yaw = rotate_toward(_body_yaw, yaw, BODY_TURN_RATE * dt)
	var offset := body_offset
	offset.origin += transform.basis.inverse() * lag
	offset.basis = offset.basis.rotated(Vector3.UP, angle_difference(yaw, _body_yaw))
	body_offset = offset


## Where his shots visibly leave his weapon (view): the crew-served gun's
## muzzle when he's on one, otherwise the muzzle of the weapon in his hands.
func muzzle_world() -> Vector3:
	var cm := crew_mount()
	if cm != null:
		return cm.crew_muzzle_world()
	if hide_model and is_instance_valid(view_muzzle):
		# seen through his own eyes: his rounds leave the rifle in front of them
		return view_muzzle.global_position
	if model == null or not is_visible_in_tree():
		return Vector3.INF
	return model.muzzle_world()


## The crew-served gun this man is working (server: his mount once he's on
## it; clients: what he's reported manning, once he's in place behind it).
func crew_mount(include_mortar_pit := false) -> Structure:
	var st := mounted if srv else world.entity(doing_ent)
	if st is Structure and not st.gone:
		var manned: bool = st.skind in _MG_NESTS or (include_mortar_pit and st.skind == StructureKind.MORTAR_PIT)
		if manned and Defs.flat(position - st.mount_pos()).length() < 0.8:
			return st
	return null


## A body lying still is sent like a building: when it changes, and now and then.
func is_static() -> bool:
	return life == Life.DEAD and not flinging and chute < 0.0 and act != Act.CARRIED and act != Act.DRAGGED


func health_frac() -> float:
	if srv:
		if life == Life.ALIVE:
			return clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		if life == Life.DOWNED:
			return clampf(bleed / maxf(1.0, bleed_max), 0.0, 1.0)
		return 0.0
	return hp_frac


func ammo_fraction() -> float:
	if srv:
		var w := cur_weapon()
		if w.is_empty() or int(w.ammo) >= 9000:
			return 1.0
		return clampf(float(total_ammo()) / float(w.ammo), 0.0, 1.0)
	return ammo_frac


func supp_value() -> float:
	return body.suppression if srv else supp_net


# --- view ----------------------------------------------------------------------------------

## His own model while it's made, a step a frame (_make_model_step).
var _making: SoldierModel


func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("soldiers", t0)


## How much larger a man is drawn this far from the camera (VIEW_GROW).
static func view_grow(distance: float) -> float:
	if view_plain:
		return 1.0
	return 1.0 + (VIEW_GROW - 1.0) * smoothstep(VIEW_GROW_NEAR, VIEW_GROW_FAR, distance)


## Each frame: follow the host's snapshots, show or hide him, choose between the
## shared distant figure and his own model, and pose the model when it's due.
## On a client his body does the same up to view_drawn, and the whole of it for
## a man far off or out of sight (SoldierBody.view_men): what changes here
## changes there. tests/unit/native_view.gd holds the two together.
func _view_process(dt: float, blend := -1.0) -> void:
	if not world.has_view:
		return
	if _corpse_resting(dt):
		return
	if not srv:
		_follow_snapshots(dt, blend)
	if act == Act.CHUTE and not is_instance_valid(_canopy):
		_canopy = Paradrop.Canopy.make(self)
	if not _update_shown():
		return
	_update_body(dt)
	var army := world.soldier_view
	var view_camera := army.frame_cam if army != null and army.frame_cam != null else get_viewport().get_camera_3d()
	_choose_view_lod(view_camera)
	if view_scale != 1.0:
		body_offset = body_offset.scaled_local(Vector3.ONE * view_scale)
	view_drawn(dt, view_camera)
	_view_framed = false


## The rest of his frame, from what he's drawn as on: he strides as the distant
## figure, or his own model (made first, if he hasn't one) is posed when due.
func view_drawn(dt: float, view_camera: Camera3D) -> void:
	if not view_lod and model == null and view_camera != null and world.soldier_view and debug_pose.is_empty() and not _make_model_step(view_camera):
		view_lod = true  # keep the shared model visible while his own is made
	if view_lod:
		_stride_distant(dt)
		return
	_ensure_model()
	model.visible = not hide_model
	# off-screen men are posed a few times a second, distant ones every other
	# or third frame, close ones every frame
	_pose_dt += dt
	var station := crew_mount(true) if life == Life.ALIVE else null
	var at_pit := station != null and station.skind == StructureKind.MORTAR_PIT
	var cm := station if not at_pit else null
	if view_camera != null and cm == null and not _pose_due(view_camera, station):
		return
	_pose_skip = 0
	var pdt := _pose_dt
	_pose_dt = 0.0
	_pose_model(pdt, station, at_pit, cm)


## view_drawn for a man his body (SoldierBody.view_men) has already found near
## and in frame, `distance` from the camera: _pose_due needn't ask the camera
## for its place and frustum again, a man at a time.
func view_drawn_framed(dt: float, view_camera: Camera3D, distance: float) -> void:
	_view_framed = true
	_view_dist = distance
	view_drawn(dt, view_camera)
	_view_framed = false


## A body that has come to rest only needs a look now and then.
func _corpse_resting(dt: float) -> bool:
	if model and life == Life.DEAD and model._baked and is_static():
		_corpse_t -= dt
		if _corpse_t > 0.0:
			return true
		_corpse_t = 0.4
	return false


## A client eases him towards where the host last said he was, and his facing.
func _follow_snapshots(dt: float, blend: float) -> void:
	if blend < 0.0:
		blend = 1.0 - exp(-dt * 14.0)
	if absf(net_pos.y - position.y) > 0.01 or position.distance_to(net_pos) > 0.01:
		net_smooth(dt, blend)
	else:
		var facing := rotation
		facing.y = lerp_angle(facing.y, net_yaw, blend)
		if facing != rotation:
			rotation = facing


## Shown unless he's hidden away or this side can't see him; returns whether
## he is (a man out of sight forgets his stride).
func _update_shown() -> bool:
	var v := life != Life.HIDDEN and seen_by_local()
	if v != _vis:
		visible = v
		_vis = v
	if not v:
		_body_pos = Vector3.INF
		view_lod = false
		_last_view_pos = position
	return v


## How large he's drawn (VIEW_GROW), and whether he's far or out of frame
## enough to be the shared distant figure rather than his own model.
func _choose_view_lod(view_camera: Camera3D) -> void:
	var army := world.soldier_view
	_view_framed = false
	if view_camera != null and army and debug_pose.is_empty():
		# the army's walk has the camera's place and frustum read once a frame
		var shared := view_camera == army.frame_cam
		var distance := (army.frame_cam_pos if shared else view_camera.global_position).distance_to(position)
		view_scale = view_grow(distance)
		if distance > (80.0 if view_lod else 90.0):
			view_lod = true
		else:
			var chest := position + Vector3(0, 1.0, 0)
			view_lod = not (army.in_frame(chest, VIEW_REACH) if shared else SoldierViewBatch.within(view_camera.get_frustum(), chest, VIEW_REACH))
			# near and in frame: _pose_due needn't ask again
			_view_framed = not view_lod
			_view_dist = distance
	else:
		view_lod = false
		view_scale = 1.0


## The distant figure strides when he actually moves (firing on the move
## included) and stands when he stops, whatever he is doing meanwhile.
func _stride_distant(dt: float) -> void:
	if model:
		model.visible = false
	var lod_pos := _body_pos if _body_pos.is_finite() else position
	if dt > 0.0:
		_view_speed = lerpf(_view_speed, Defs.flat(lod_pos - _last_view_pos).length() / dt, 1.0 - exp(-dt * 8.0))
	_last_view_pos = lod_pos


func _ensure_model() -> void:
	if model != null:
		return
	var lt := Time.get_ticks_usec()
	_begin_model()
	while not _making.step():
		pass
	_model_made()
	if World.load_prof:
		World.lacc("models: soldiers (full)", lt)


## The next step of his own model, as the frame allows and nearest the camera
## first (may_make_model): true once it's whole and he has it. It's made over a
## few frames, hidden, while the shared distant figure stands in for him.
func _make_model_step(view_camera: Camera3D) -> bool:
	if not world.soldier_view.may_make_model(self, view_camera.global_position.distance_to(position), _making != null):
		return false
	var started := Time.get_ticks_usec()
	if _making == null:
		_begin_model()
	var whole := _making.step()
	world.soldier_view.made_model(Time.get_ticks_usec() - started, whole)
	if whole:
		_model_made()
	return whole


func _begin_model() -> void:
	if _making != null:
		return
	_making = SoldierModel.new()
	if not loadout.is_empty():
		_making.armour = Loadout.pick_id(udef.weapon, loadout, "armour")
		_making.carries = Loadout.carried(udef.weapon, loadout)
	_making.visible = false
	add_child(_making)
	_making.begin(utype, team, eid * 31 + 7)


func _model_made() -> void:
	model = _making
	_making = null
	model.visible = true


## Whether he's posed this frame: every frame close up, every other or third
## further off, a few times a second out of frame. Beyond arm's length he also
## waits while the frame's posing time is spent (SoldierViewBatch.may_pose):
## his time adds up, and his next pose catches it up. A slower computer poses
## the middle distance less often rather than every frame taking longer.
## Skipped, the model still follows him.
func _pose_due(view_camera: Camera3D, station: Structure) -> bool:
	var every := 1
	# (in frame and how far, as _choose_view_lod found them this frame)
	var cd := _view_dist if _view_framed else view_camera.global_position.distance_to(position)
	if not _view_framed and not SoldierViewBatch.within(view_camera.get_frustum(), position + Vector3(0, 1.0, 0), VIEW_REACH):
		every = 6
	else:
		every = 3 if cd > 90.0 else (2 if cd > 50.0 else 1)
	_pose_skip += 1
	if _pose_skip < every or (cd > 25.0 and world.soldier_view != null and not world.soldier_view.may_pose()):
		if station == null and not model.crew:
			var offset := body_offset
			offset.origin.y += _view_vault_lift
			if not model.transform.is_equal_approx(offset):
				model.transform = offset
		return false
	return true


## He is posed at his own size (his feet planted, his hands on his rifle: the
## rigs work in the world's metres, and can't take a scale), and drawn at
## view_scale once posed.
func _pose_model(pdt: float, station: Structure, at_pit: bool, cm: Structure) -> void:
	var frame_offset := body_offset.orthonormalized()
	var view_position := (transform * frame_offset).origin
	var mv := Defs.flat(view_position - _last_view_pos)
	_last_view_pos = view_position
	var sp := mv.length() / maxf(pdt, 0.001)
	_view_speed = lerpf(_view_speed, sp, 1.0 - exp(-pdt * 8.0))
	if debug_pose.size() > 3:
		_view_speed = float(debug_pose[3])
	if debug_pose.size() > 6:
		model.move_yaw = float(debug_pose[6])  # test gallery: walking one way, facing another
	var fwd := Defs.dir_of(_body_yaw if _body_pos.is_finite() else rotation.y)
	var back := sp > 0.3 and mv.normalized().dot(fwd) < -0.3
	if sp > 0.02:
		# The captured gait already blends velocity. Feeding it an interpolated angle
		# would mix in a sideways step that never happened during a reversal.
		var direction := fwd.signed_angle_to(mv.normalized(), Vector3.UP)
		model.move_yaw = direction if model.rifle_driver != null or _view_speed < 0.15 else lerp_angle(model.move_yaw, direction, 1.0 - exp(-pdt * 10.0))
	model.over_wall = (flags & F_OVERWALL) != 0
	model.cover_h = cover_h_view() if life == Life.ALIVE else 0.0
	model.blind = blind_view()
	if model.skinned != null: model.position.y -= _view_vault_lift
	var on_gun := _pose_at_station(pdt, station, at_pit, cm)
	if not model.crew and not model.transform.is_equal_approx(frame_offset):
		model.transform = frame_offset
	if model.crew:
		_body_yaw = model.global_rotation.y
	var view_act := Act.IDLE if at_pit and act == Act.LAUNCH else act
	if model.skinned != null and _step_and_vault(pdt, mv, sp, view_position, on_gun):
		view_act = Act.VAULT
	var ladder_target := task_ent if srv else world.entity(doing_ent)
	model.ladder = ladder_target if is_instance_valid(ladder_target) and ladder_target is Structure and ladder_target.skind == StructureKind.WATCHTOWER and view_act == Act.CLIMB else null
	var pose_started := Time.get_ticks_usec()
	# (only if he was seen on his feet a moment ago: not a man long down whom the
	# camera has just come up to)
	var now := Time.get_ticks_msec()
	if model.put_down(life) and now - _posed_ms < 1000 and view_act in [Act.IDLE, Act.PISTOL] and world.phys != null:
		world.phys.collapse(self)
	_posed_ms = now
	model.pose(pdt, life, posture, view_act, _view_speed, back, (flags & F_SHOOTING) != 0)
	if model._baked:
		body.set_model_rests(true)
	if view_scale != 1.0 and not model.crew:
		model.transform = model.transform.scaled_local(Vector3.ONE * view_scale)
	if world.soldier_view != null:
		world.soldier_view.posed(Time.get_ticks_usec() - pose_started)


## On a crew-served gun he stands behind its grips wherever it's laid, hands on
## them; at the fixed mortar he puts his carried tube down and uses both hands.
## Returns whether he's on the gun's grips.
func _pose_at_station(pdt: float, station: Structure, at_pit: bool, cm: Structure) -> bool:
	var on_gun := false
	if cm != null:
		cm.crew_aim(rotation.y, (flags & F_SHOOTING) != 0, pdt)
		var gr: Array = cm.crew_grips()
		on_gun = not gr.is_empty() and posture != Post.PRONE and not (cm.variant == 1 and posture == Post.CROUCH)
		if on_gun:
			model.global_transform = cm.crew_stance(position.y)
			model.crew_r = gr[0]
			model.crew_l = gr[1]
	if at_pit:
		model.global_transform = station.global_transform.translated_local(Vector3(0, 0, 0.30))
		model.crew_r = station.to_global(WorksModels.MORTAR_PALM_R)
		model.crew_l = station.to_global(WorksModels.MORTAR_PALM_L)
	if model.tube:
		model.tube.visible = not at_pit
	model.crew = on_gun or at_pit
	return on_gun


## The skinned man's feet: a step up or down a trench's side as he walks it,
## and his knees tucked until his body clears a wall he's vaulting. Returns
## whether he's drawn vaulting.
func _step_and_vault(pdt: float, mv: Vector3, sp: float, view_position: Vector3, on_gun: bool) -> bool:
	var step_eligible := life == Life.ALIVE and not model.crew and act in _ACTS_STEPPING and posture != Post.PRONE
	_trench_step_hold = maxf(0.0, _trench_step_hold - pdt) if step_eligible else 0.0
	if step_eligible and sp > 0.15:
		var stride := mv.normalized() * 0.5
		var ahead := view_position + stride
		var behind := view_position - stride
		var terrain := world.terrain
		if terrain.trench[terrain.idx_of(ahead)] > 0 or terrain.trench[terrain.idx_of(behind)] > 0:
			var rise := world.ground_y(ahead) - world.ground_y(behind)
			if absf(rise) > 0.4:
				model.trench_step = 1 if rise > 0.0 else -1
				_trench_step_hold = 0.32
	if _trench_step_hold <= 0.0:
		model.trench_step = 0
	# Keep the knees tucked until the body clears the wall, without changing combat timing.
	# (A client has no navigation grid to see the wall in: there the vault ends with the
	# act. Reading it unguarded was a script error every frame a man walked on from a
	# vault in a solo battle, which stopped his posing.)
	_view_vault = model.trench_step == 0 and life == Life.ALIVE and not on_gun and (act == Act.VAULT or (_view_vault and act in _ACTS_WALKING and world.nav != null and world.nav.kind_at(position) == Nav.LOW))
	var lift := maxf(0.0, _ground() + base_y + 0.5 - position.y) if _view_vault else 0.0
	_view_vault_lift = move_toward(_view_vault_lift, lift, pdt * 4.0)
	model.position.y += _view_vault_lift
	return _view_vault


# Sets the hot paths test against, built once rather than on every test.
const _DOINGS_AT_ENTITY := [9, 10, 16, 56, 57]
const _LEANS := [Post.LEAN_L, Post.LEAN_R]
const _MG_NESTS := ["mg_nest", "hmg_nest"]
const _CREWED_POSTS := ["mg_nest", "hmg_nest", "mortar_pit", "at_post"]
const _ACTS_LOW_WHILE_MOVING := [Act.CRAWL, Act.DIVE, Act.FLUNG, Act.SLIDE, Act.DRAGGED, Act.CARRIED, Act.VAULT, Act.SMOTHER]
const _ACTS_STANDING_STILL := [Act.IDLE, Act.IDLE_CHAT, Act.IDLE_LOOK, Act.IDLE_CHECK, Act.FLINCH]
const _TASKS_HEAVY_WORK := ["rescue", "stretcher", "smother"]
const _ACTS_HAULING := [Act.DRAG, Act.CARRY]
const MG_TYPES := ["mg_gunner", "pkm", "gpmg_gunner", "pk_gunner"]
const _TASKS_HANDS_FULL := ["stretcher", "captor"]
const _TASKS_CANT_FLEE := ["smother", "stretcher", "tunnel"]
const _TASKS_NO_ORDERS := ["stretcher", "captor", "limp", "tunnel"]
const _HITS_THAT_HURT := ["bullet", "melee", "explosion"]
const _HITS_CLOSE := ["bullet", "melee"]
const _ACTS_NO_GROUND_SETTLE := [Act.DIVE, Act.FLUNG, Act.VAULT, Act.CLIMB, Act.ROPE]
const _ACTS_STEPPING := [Act.WALK, Act.RUN, Act.VAULT]
const _ACTS_WALKING := [Act.WALK, Act.RUN]
const _DRAIN_BY_MOVE_MODE: Array[float] = [0.0, 0.022, 0.045]
