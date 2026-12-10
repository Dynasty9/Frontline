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
const BORED := [["So quiet...", "I'm so bored.", "Wake me if something happens.", "Anyone got a deck of cards?", "My feet are killing me.",
		"How long have we been sitting here?", "I could eat a horse.", "Somebody say something.", "Is it always this slow?",
		"I'd kill for a coffee.", "Nothing. Still nothing.", "My socks are wet. Again."],
	["Too quiet.", "Wake me when they come.", "Anyone have tea?", "My back hurts.", "Still nothing.", "So cold today.",
		"When do we eat?", "Boring. Boring.", "Who has a cigarette?", "Nothing moves out there.", "I want to sleep."]]

const F_SUPP := 1
const F_PINNED := 2
const F_LOWAMMO := 4
const F_NOAMMO := 8
const F_SHOOTING := 16
const F_MEDIC := 32
const F_LEADER := 64
const F_OVERWALL := 128  # firing over low cover: half-crouched, weapon rested on the wall
const SPEEDS := [3.4, 4.6, 5.3]
const PISTOL := {"name": "Pistol", "dmg": 16.0, "range": 25.0, "interval": 0.45, "burst": Vector2i(1, 2), "acc": 0.35, "mag": 12, "ammo": 9999, "reload": 1.6, "supp": 4.0, "snd": "pistol"}

var utype := "rifleman"
var udef: Dictionary = {}
var wdef: Dictionary = {}
var gun_override: Dictionary = {}
var sname := ""
var sid := 0
var squad: Squad = null
var life: int = Life.ALIVE
var posture: int = Post.STAND
var act: int = Act.IDLE
var flags := 0
var hp_frac := 1.0
var supp_net := 0.0
var ammo_frac := 1.0

var base_hp := 100.0
var times_downed := 0
var mag := 0
var reserve := 0
var frags := 0
var smokes := 0
var rockets := 0
var manpads := 0  # (host) shoulder-fired anti-aircraft missiles left (AirDefence)
var manpads_cd := 0.0
var drones_left := 0
var suppression := 0.0
var bleed := 0.0
var bleed_max := 45.0
var loot := 0
## Who he is (Personality): one int, made once on the host and sent with his
## other properties, and unpacked into what his decisions read.
var pers := 0
var nerve := 0.0
var drive := 0.0
var heart := 0.0
var disc := 0.0
var temper := 0
var bg := 0
var strain := 0.0  # (host) how much the fight has worn on him, 0..1: it eats into his nerve
var kills := 0  # (host) men he has put down
var buddy_id := -1  # (host) his friend in the squad (a man he's talked with in the quiet), -1 none
var fights := 0  # (host) firefights he has come through
var _fought := false  # (host) he's been in one since things were last quiet
var _lost_in_fight := 0  # (host) friends killed beside him in it
var _fear_t := 0.0  # (host) no fear mark over him again before then
var _hesit_t := 0.0  # (host) a nervous man's beat of hesitation before he moves out under fire
var _hesit_next := 0.0  # (host) no hesitating again before then
var mourn_id := -1  # (host) a friend killed beside him he means to go and see in the first quiet
var aid_by: Soldier = null  # (host) downed: an enemy medic patching him up (he holds his fire)
var _mourn_order := 0  # (host) the squad's order count when he went to his friend
var _mercy_done := false  # (host) a medic does it once a battle at most
var _vs := 0  # (host) his own little stream of random numbers (what he says, his incidents), off the battle's

# movement
var path := PackedVector3Array()
var path_i := 0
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
const OPEN_PRONE_SUPP := 0.8  # flat on open ground: a little below the cracks
const FLANKED_DOT := 0.25  # fire from further round than this (cos) comes past his cover, not into it
const LADDER_EXIT_SECONDS := 1.4
const LADDER_TRANSFER_SECONDS := 0.8
var door_st: Structure = null
var _door_t := 0.0
var goal := Vector3.ZERO
var goal_kind := ""
var move_mode := 0
var base_y := 0.0
var backwards := false
var hold_pos := Vector3.ZERO
var hold_face := Vector3.FORWARD
var leash := 9.0
var vaulting := false
var _view_vault := false
var _view_vault_lift := 0.0
var _trench_step_hold := 0.0
var slide_t := 0.0
var slide_cd := 0.0
var _sep := Vector3.ZERO
var _last_dir := Vector3.FORWARD

# cover
var cover_type: int = Cov.NONE
var cover_pos := Vector3.ZERO
var at_cover := false
var lean_dir := Vector3.ZERO
var cover_threat := Vector3.FORWARD
var next_cover_eval := 0.0
# the fighting position he's at or going to (see Cover)
var cover_n := Vector3.ZERO  # which way he faces across the barrier (zero: no barrier)
var cover_h := 0.0  # how high the barrier is there (0: ground cover or none)
var cover_mat := -1  # Cover.SOFT / MEDIUM / HARD / FORT, -1 none
var cover_st: Structure = null
var cover_ai := -1
var blind := false  # firing blind over the top, head down
var cov_net := 0  # clients: the cover byte (see cov_code)
var _peek_from := 0.0  # when he came up: a moment to find his target first
var _up_supp := 0.0  # suppression when he came up (drew fire: move along before coming up again)
var _stayed := false  # stayed up a little longer because nobody else was firing
var _watching := false  # up over the top keeping watch: nothing to shoot, nobody shooting at him
var _shifting := false  # moving along the barrier to a new spot
var _stuck_p := Vector3.ZERO
var _stuck_t := 0.0
var _pose_dt := 0.0
var _pose_skip := 0
var view_lod := false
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
var view_scale := 1.0
## FL_DEBUG_UNIT_VIEW=0: men drawn at their own size and colours, for before/after pictures.
static var view_plain := OS.get_environment("FL_DEBUG_UNIT_VIEW") == "0"
var debug_pose: Array = []  # test gallery: [posture, act, life, view speed] frozen
var riding = null  # the vehicle he's sitting in (untyped: may be freed)
# A player's commander (Pilot, CommanderBody): the one man on the field a
# player moves with his own hands, not his brain.
var ctl_peer := 0  # whose hands he's in (0: his own man; replicated as a property)
var ctl_in: PilotInput = null  # (host) what those hands are doing
var hide_model := false  # (view) the player is looking through his eyes
var view_muzzle: Node3D = null  # (view) then, the muzzle of the rifle drawn in front of his eyes (CommanderHands)
var ctl_starve := 0.0
var ctl_hits := 0  # (host) his player's rounds that have found a man (the hit marker on his glass)
var ctl_kills := 0  # and the men they've put down
var hop_h := 0.0  # (host) a jump: how high it has him off the ground (m)
var hop_v := 0.0  # and how fast he's going up (m/s)
var ctl_slide_t := 0.0  # (host) a slide on his hip out of a sprint: how long it has left (s)
var ctl_slide_dir := Vector3.ZERO  # and the way it carries him
var ctl_ran := false  # (host) he was sprinting last tick (a crouch now is a slide)
var detached := false  # under a direct order of his own until the squad is given one
# Coming down by parachute (Paradrop.fall flies him; clients know it by Act.CHUTE).
var chute := -1.0  # (server) seconds since he left the aircraft (-1: not in the air)
var chute_v := Vector3.ZERO  # (server) how he's moving through the air
var chute_land := Vector3.ZERO  # (server) the clear spot he's steering for
var chute_cut := 0.0  # (server) seconds more on the ground getting out of his harness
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
var stance: int = Stance.AUTO
var roe: int = Roe.FREE
var fired_on_t := -99.0  # the last round that cracked past him or hit him
# downtime
var calm_t := 0.0
var idle_act := 0
var idle_until := 0.0
var idle_next := 0.0
var chat_with = null  # untyped: the other man may be freed
var _banter: Array = []  # [time, text]
var _laugh_until := 0.0
var peek_up := false
var peek_t := 0.0

# combat
var target: Entity = null
var forced_target: Entity = null
var cf_until := 0.0  # his own covering-fire task (his fire team is the base of fire)
var cf_pos := Vector3.ZERO
var fteam := 0  # which fire team he's in (0 Alpha, 1 Bravo)
var belts := 0  # an assistant gunner's: the gun's spare rounds he carries
var set_up := 0.0  # a tripod gun's: how long it has been set up where he halted (s; 0 on the move)
var _aim_on: Entity = null  # a sniper's: the mark he's laying his sights on
var _aim_ready := 0.0  # (and when the shot will be ready)
var _sim_prev := Vector3.ZERO
static var _prone_shape: BoxShape3D
var _prone_query: PhysicsShapeQueryParameters3D
var _prone_check_t := 0.0
var _prone_checked := Transform3D.IDENTITY
var _prone_clear := false
var _prone_back_goal := Vector3.INF
var _prone_back_speed := 0.0
var _prone_settle := 0.0
var _prone_retry := 0.0
static var _prone_step_shape: CapsuleShape3D
var _prone_step_query: PhysicsShapeQueryParameters3D
var motion_velocity := Vector3.ZERO
var _death_velocity := Vector3.ZERO
var _supp_t := -99.0  # last near miss: heads stay down a moment after the cracks stop
var _shuffle := false  # stepping aside to make room this tick
var vis_targets: Array = []
var los_ok := false
var los_t := 0.0
var los_ent: Entity = null
var fire_t := 0.0
var burst_left := 0
var reload_t := 0.0
var last_shot_t := -99.0
var grenade_cd := 0.0
var rocket_cd := 0.0
var drone_cd := 4.0
var reveal_t := 0.0
var melee_cd := 0.0
var scav_t := 0.0
var resupply_t := 0.0
var think_t := 0.0
var _path_pending := false
var _path_revision := 0
## Marching in formation, his squad nudges his pace to keep his place: a
## little quicker when he's dropped behind it, a little slower when he's
## got ahead (see Squad._follow_tick). It lapses unless renewed.
var pace := 1.0
var pace_until := -1.0
var scan_n := 0
var say_cd := 0.0
var scream_t := 0.0
var pistol_t := 0.0
var crawl_t := 0.0
var flinch_t := 0.0
var dazed_t := 0.0
var dive_t := 0.0
var dive_dir := Vector3.ZERO
var act_t := 0.0
var act_kind := ""
var act_data: Dictionary = {}
var fling_v := Vector3.ZERO
var _hit_dir := Vector3.ZERO  # the last thing that hit him, for how he falls
var _hit_kind := ""
var flinging := false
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
var hit_dirt_t := 0.0
var _gy := 0.0
var _gy_t := -1.0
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
var stamina := 1.0  # sprinting, rushing and dragging men wear it down; rest brings it back

# tasks
var task := ""
var task_ent: Entity = null
var task_ent2: Entity = null
var task_phase := 0
var task_t := 0.0
var task_pos := Vector3.ZERO
var is_front := false
var dragged_by: Soldier = null
var doing := 0  # activity code shown to players (see DOING)
var doing_ent := 0  # entity the activity refers to (patient, casualty, weapon)
var _doing_t := 0.0
var rescue_claimed: Soldier = null
var carried_by: Array = []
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
var mounted: Structure = null
var perch := -1  # (a man up a tower: Vantage) his place up there
var _down: Structure = null  # (coming down a tower) the tower, the place he left, the climb left
var _down_i := 0
var _down_t := 0.0
var _pit_aim := Vector3.INF
var _pit_kind := "he"
var _pit_delay := 5.0
var _mount_target: Vehicle
var _mount_scan_t := 0.0
var intel_left := 0
var intel_t := 0.0
var prison_dest: Structure = null

# view
var model: SoldierModel
var _last_view_pos := Vector3.ZERO
var _view_speed := 0.0
var _vis := true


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
			if d == 0 or d == 13:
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
				if hit_dirt_t > 0.0 and act != Act.DIVE:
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
	if d.has("ctl"):
		ctl_peer = int(d.ctl)
		if world and world.pilot:
			# (once he's on the field: a new man's properties come before he does)
			world.pilot.body_changed.call_deferred(self)


func get_props() -> Dictionary:
	var d := {"utype": utype, "team": team, "owner": owner_peer, "pos": position, "yaw": rotation.y, "name": sname,
		"squad": sid, "max_hp": max_hp, "life": life, "posture": posture, "stance": stance, "roe": roe, "pers": pers}
	if ctl_peer != 0:
		d["ctl"] = ctl_peer
	return d


func _ready() -> void:
	super()
	if world and world.soldier_view and world.entities.get(eid) == self:
		set_process(false)


func on_spawned() -> void:
	udef = Defs.UNITS[utype]
	wdef = Defs.WEAPONS.get(udef.weapon, {})
	if srv:
		if chute < 0.0 and world.water and world.water.too_deep(position):
			position = world.nav.nearest_walkable(position)
			position.y = world.ground_y(position)
		var armor := world.rules.has_upgrade(team, "armor")
		base_hp = float(udef.hp) * (1.2 if armor else 1.0)
		max_hp = base_hp
		hp = max_hp
		if not wdef.is_empty():
			mag = int(wdef.mag)
			reserve = int(wdef.ammo) - mag
		frags = int(udef.frags) + (1 if world.rules.has_upgrade(team, "grenades") and not is_bearer() else 0)
		smokes = int(udef.smokes)
		rockets = int(udef.get("rockets", 0))
		manpads = int(udef.get("manpads", 0))
		mortar_rounds = int(udef.get("mortar", 0))
		drones_left = int(udef.get("drones", 0))
		belts = int(udef.get("belts", 0))
		think_t = world.rng.randf() * 0.3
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
	return _path_pending or path_i < path.size()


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
		return GHILLIE_HIDE if udef.get("ghillie", false) else 0.7
	if still and udef.get("ghillie", false):
		return GHILLIE_SHOT
	return 1.0


func say(text: String, force := false) -> void:
	if say_cd > 0.0 and not force:
		return
	say_cd = 2.6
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
	if say_cd > 0.0 and not force:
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
	for t in threats:
		d += Defs.flat(t - position).normalized()
	if d.length() < 0.01:
		return hold_face
	return d.normalized()


func _danger() -> bool:
	return suppression > 5.0 or not vis_targets.is_empty() or (squad != null and squad.in_combat())


# --- main loop -------------------------------------------------------------------

func sim(dt: float) -> void:
	var motion_start := position
	if not debug_pose.is_empty():
		posture = int(debug_pose[0])
		act = int(debug_pose[1])
		life = int(debug_pose[2])
		flags = int(debug_pose[4]) if debug_pose.size() > 4 else 0
		return
	_doing_t -= dt
	if _doing_t <= 0.0:
		_doing_t = 0.25
		_update_doing()
	if suppression > 0.0 and world.time - _supp_t > 1.4:
		var rec := 8.0 if suppression > 50.0 else 13.0
		if at_cover and cover_type != Cov.NONE:
			rec *= 1.15
		rec *= 1.0 + 0.12 * nerve_now() + 0.08 * disc  # old hands shake it off sooner
		suppression = maxf(0.0, suppression - dt * rec)
	if at_cover and cover_mat >= 0 and not peek_up and suppression > Cover.SUPP_CAP[cover_mat]:
		suppression = move_toward(suppression, Cover.SUPP_CAP[cover_mat], dt * 16.0)
	say_cd -= dt
	if hit_dirt_t > 0.0:
		hit_dirt_t -= dt
	if roped != null:
		_rope_hang()
	elif chute >= 0.0 or chute_cut > 0.0:
		Paradrop.fall(self, dt)  # under his canopy, or just down and getting out of it
	elif flinging:
		_fling_tick(dt)
	else:
		match life:
			Life.ALIVE:
				_alive(dt)
			Life.DOWNED:
				_downed(dt)
			Life.DEAD:
				_dead(dt)
			Life.SURRENDER, Life.CAPTIVE:
				_captive(dt)
			Life.HIDDEN:
				_hidden(dt)
	_posture_sanity(dt)
	motion_velocity = ((position - motion_start) / maxf(dt, 0.001)).limit_length(15.0)
	_update_flags()


## Nobody glides across the ground: a man who is moving is on his feet (or
## crawling, deliberately) and moving his legs.
func _posture_sanity(dt: float) -> void:
	if life != Life.ALIVE or dt <= 0.0:
		_sim_prev = position
		return
	_prone_check_t -= dt
	if posture == Post.PRONE and not _room_for_prone():
		posture = Post.CROUCH
	var sp := Defs.flat(position - _sim_prev).length() / dt
	if posture == Post.CROUCH and act == Act.CRAWL:
		act = Act.WALK if sp > 0.01 else Act.IDLE
	_sim_prev = position
	if sp < 0.3 or act in _ACTS_LOW_WHILE_MOVING:
		return
	var fixed := ""
	if posture == Post.PRONE:
		posture = Post.CROUCH if sp < 3.2 else Post.STAND
		fixed = "prone"
	if act in _ACTS_STANDING_STILL:
		act = Act.RUN if sp > 3.2 else Act.WALK
		fixed += "idle"
	if fixed != "" and OS.has_environment("FL_DEBUG_PRONE"):
		world.stat("posture_fix_%s_%s_%s" % [fixed, task, goal_kind])


func _room_for_prone() -> bool:
	if _prone_query != null and _prone_check_t > 0.0 and global_transform.is_equal_approx(_prone_checked):
		return _prone_clear
	if _prone_shape == null:
		_prone_shape = BoxShape3D.new()
		# Reserve the whole kneel-to-prone sweep, including outstretched arms and boots.
		_prone_shape.size = Vector3(1.6, 1.6, 2.6)
	if _prone_query == null:
		_prone_query = PhysicsShapeQueryParameters3D.new()
		_prone_query.shape = _prone_shape
		_prone_query.collision_mask = Defs.L_COVER
	_prone_checked = global_transform
	_prone_clear = _prone_clear_at(global_position)
	_prone_check_t = 0.2
	return _prone_clear


func _prone_clear_at(at: Vector3) -> bool:
	_prone_query.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.88, -0.1))
	_prone_query.transform.origin += at - global_position
	return get_world_3d().direct_space_state.intersect_shape(_prone_query, 1).is_empty()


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
	if not space.intersect_shape(_prone_step_query, 1).is_empty(): return false
	return space.cast_motion(_prone_step_query)[0] >= 1.0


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


func _update_flags() -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_update_flags_work()
	if stamp:
		world.detail("_update_flags", stamp)


func _update_flags_work() -> void:
	var f := 0
	if suppression > 25.0:
		f |= F_SUPP
	if suppression >= 60.0:
		f |= F_PINNED
	var w := cur_weapon()
	if not w.is_empty() and int(w.ammo) < 9000:
		if total_ammo() <= 0:
			f |= F_NOAMMO
		elif total_ammo() < int(w.ammo * 0.3):
			f |= F_LOWAMMO
	if world.time - last_shot_t < 0.6:
		f |= F_SHOOTING
	if life == Life.DOWNED:
		f |= F_MEDIC
	if squad and squad.leader == self:
		f |= F_LEADER
	if at_cover and cover_type == Cov.LOW and peek_up and not blind and (cover_h > 0.0 or posture == Post.STAND):
		f |= F_OVERWALL
	flags = f


## Out of breath: rushes, sprints and dragging a man wear him down; a breather
## (lower down, sooner) brings it back.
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
		stamina = maxf(0.0, stamina - drain * dt)
	else:
		stamina = minf(1.0, stamina + (0.06 if posture != Post.STAND else 0.045) * dt)


func _alive(dt: float) -> void:
	if _down != null and _descend_tick(dt):
		return
	# A removed crossing must not leave a living man walking along the riverbed.
	if world.water and world.water.too_deep(position):
		position = world.nav.nearest_walkable(position)
		position.y = world.ground_y(position)
		_gy_t = -1.0
	if world.water and world.water.depth_at(position) > 0.15:
		dive_t = 0.0
		posture = Post.STAND
	_fatigue_tick(dt)
	if dazed_t > 0.0:
		_dazed_tick(dt)
		return
	if dive_t > 0.0:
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
		return
	if act_t > 0.0:
		act_t -= dt
		_action_tick(dt)
		if act_t <= 0.0:
			_action_done()
		return
	if flinch_t > 0.0:
		flinch_t -= dt
		act = Act.FLINCH
		if flinch_t > 0.0:
			return
		act = Act.IDLE
	if ctl_peer != 0:
		# a player's hands, not his own head: he sees, shoots and moves as
		# the player has him (but is knocked about and hurt as any man is, above)
		CommanderBody.tick(self, dt)
		return
	think_t -= dt
	if think_t <= 0.0:
		think_t = 0.24 + world.rng.randf() * 0.1
		_think()
		if act_t > 0.0 or dive_t > 0.0 or life != Life.ALIVE:
			return
	match task:
		"":
			var fight_dt := _fight_dt(dt)
			if fight_dt > 0.0:
				_fight_tick(fight_dt)
		SoldierTask.RESCUE:
			_rescue_tick(dt)
		SoldierTask.ESCORT:
			_escort_tick(dt)
		SoldierTask.HEAL:
			_heal_tick(dt)
		SoldierTask.BUILD:
			_build_tick(dt)
		SoldierTask.DEMOLISH:
			_demolish_tick(dt)
		SoldierTask.MOURN:
			_mourn_tick(dt)
		SoldierTask.FEED:
			_feed_tick(dt)
		SoldierTask.AID:
			_aid_tick(dt)
		SoldierTask.STRETCHER:
			_stretcher_tick(dt)
		SoldierTask.LIMP:
			_limp_tick(dt)
		SoldierTask.CAPTOR:
			_captor_tick(dt)
		SoldierTask.MAN:
			_man_tick(dt)
		SoldierTask.TUNNEL:
			_tunnel_tick(dt)
		SoldierTask.DUGOUT:
			_dugout_tick(dt)
		SoldierTask.BOARD:
			_board_tick(dt)
		SoldierTask.RESUPPLY:
			_resupply_tick(dt)
		SoldierTask.GRENADE_PICKUP:
			_gpick_tick(dt)
		SoldierTask.SMOTHER:
			SoldierBrain.smother_tick(self, dt)
		SoldierTask.GKICK:
			SoldierBrain.gkick_tick(self, dt)
		SoldierTask.BREACH:
			SoldierBrain.breach_tick(self, dt)
		SoldierTask.RETREAT:
			_retreat_tick(dt)
		SoldierTask.THROW:
			_throw_tick(dt)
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
	var threats: Array = squad.sector_threats(position)
	var f := _threat_dir(threats)
	if threats.is_empty():
		var watch := Defs.flat(hold_pos + hold_face * 40.0 - position)
		if watch.length() >= 0.01:
			f = watch.normalized()
	var right := Vector3(-f.z, 0, f.x)
	var mems: Array = squad.members
	if mems.size() >= 6 and mems.back() == self and not vis_targets.size():
		return -f
	var side := clampf((position - squad.centroid()).dot(right) / 5.0, -1.0, 1.0)
	return (f + right * side * 0.85).normalized()


# --- perception --------------------------------------------------------------------

func _scan() -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_scan_work()
	if stamp:
		world.detail("_scan", stamp)


func _scan_work() -> void:
	var phase := Time.get_ticks_usec() if world.measure_details else 0
	vis_targets.clear()
	if is_bearer():
		target = null
		return
	var arr := scan_candidates()
	var best: Entity = null
	if phase:
		world.detail("scan candidates", phase)
		phase = Time.get_ticks_usec()
	var best_s := -1e9
	var checked := 0
	var marksman := cur_weapon().has("aim")
	var eye := scan_eye()
	var exclude := get_exclude()
	var cache_sight := _path_pending or not is_moving()
	_near_d2 = INF
	for it in arr:
		_near_d2 = minf(_near_d2, float(it[0]))
	for it in arr:
		if checked >= 7:
			break
		checked += 1
		var e: Entity = it[1]
		if world.combat.can_see_from(eye, e, exclude, cache_sight):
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
				if e.utype in MG_TYPES:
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
	for d in world.drones:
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
	elif o.utype in MG_TYPES:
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
		for id in ids:
			var e := world.entity(id)
			if e and not e.gone:
				if e is Soldier and (e.life not in _LIVES_IN_FIGHT or (e.life == Life.DOWNED and world.time - e.last_shot_t > 2.0)):
					continue
				var diff := e.position - p
				var dd := diff.x * diff.x + diff.z * diff.z
				if night < 1.0 and e is Soldier and dd > r * r * night * night and not world.rules.seen_in_dark(e):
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
			los_ok = world.combat.can_see_from(eye_pos(), e, get_exclude(), _path_pending or not is_moving())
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
		if _seek_resupply():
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
		elif suppression > 45.0 and cover_type == Cov.HIDE and not vis_targets.is_empty():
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
	go_to(cover_pos, "cover", (2 if suppression > 35.0 else 1) if _danger() else 0)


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
			_maybe_hesitate()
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
	return suppression >= 70.0 and Defs.flat(goal - position).length() < 2.6


func _speed() -> float:
	if _crawling():
		return 0.95
	var s: float = SPEEDS[clampi(move_mode, 0, 2)]
	if utype in MG_TYPES:
		s *= 0.9
	if move_mode == 0 and posture == Post.CROUCH:
		s *= 0.8
	if stamina < 0.35:
		s *= 0.65 + stamina  # blown: the sprint becomes a stagger
	if world != null and world.time < pace_until:
		s *= pace
	return s


func set_pace(p: float) -> void:
	pace = p
	pace_until = world.time + 0.75


func _move_tick(dt: float, speed: float) -> bool:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	var result := _move_tick_work(dt, speed)
	if stamp:
		world.detail("_move_tick", stamp)
	return result


func _move_tick_work(dt: float, speed: float) -> bool:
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
			world.stat("repath")
			var g2 := path[path.size() - 1]
			path = PackedVector3Array()  # (a fresh route from here, not more of this one)
			go_to(g2, goal_kind, move_mode)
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
		var g3 := path[path.size() - 1]
		path = PackedVector3Array()
		go_to(g3, goal_kind, move_mode)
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
		if rem < 2.4 and rem > 1.2 and suppression > 10.0:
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
	_door_t = world.time + 0.12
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
		_bar = not world.combat.ray(a, a + dir * 0.9).is_empty()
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
func _ground() -> float:
	if not world.terrain.landform.heights.is_empty() or world.time > _gy_t:
		_gy_t = world.time + 0.3
		_gy = world.ground_y(position)
	return _gy


func _settle_y(dt: float) -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_settle_y_work(dt)
	if stamp:
		world.detail("_settle_y", stamp)


func _settle_y_work(dt: float) -> void:
	var settled := position
	settled.y = lerpf(position.y, base_y + _ground(), 1.0 - exp(-dt * 8.0))
	if settled != position:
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
var _quiet_dt := 0.0
var _quiet_n := -1


## A man waiting in a fight - his squad in contact, rounds about, but nobody
## in his own sights, nothing cracking past him just now, and nothing to do
## with his hands - runs his fight tick every second tick.
const ALERT_EVERY := 2
const ALERT_NEAR := 30.0  # an enemy this close, seen or not, and he's on every tick
var _near_d2 := INF  # the nearest enemy he could have seen at his last look, squared


## The time this tick's fight tick should cover: 0 to skip it.
func _fight_dt(dt: float) -> float:
	var every := _fight_every()
	if every == 1:
		var all2 := _quiet_dt + dt
		_quiet_dt = 0.0
		return all2
	if _quiet_n < 0:
		_quiet_n = eid % 6  # spread the men across the ticks
	_quiet_n += 1
	_quiet_dt += dt
	if _quiet_n % every != 0:
		return 0.0
	var all := _quiet_dt
	_quiet_dt = 0.0
	return all


## How often his fight tick runs: every tick (1), or every ALERT_EVERY or
## QUIET_EVERY ticks for a man with nothing to react to.
func _fight_every() -> int:
	if not _is_waiting():
		return 1
	if suppression <= 0.0 and (squad == null or not squad.in_combat()):
		return QUIET_EVERY
	# (close to, round a corner or through a wall from them, every moment counts)
	return ALERT_EVERY if world.time - _supp_t > 1.0 and _near_d2 > ALERT_NEAR * ALERT_NEAR else 1


## At a halt with nothing in his sights and nothing on his hands. (Quiet if
## his squad is out of contact and nothing has come near him either.)
func _is_waiting() -> bool:
	return mounted == null and riding == null and not is_moving() \
		and _prone_back_goal == Vector3.INF and _prone_settle <= 0.0 \
		and target == null and vis_targets.is_empty() and forced_target == null \
		and hit_dirt_t <= 0.0 and reload_t <= 0.0 \
		and door_wait <= 0.0 and slide_t <= 0.0 and not vaulting \
		and cf_until <= world.time and world.time - last_shot_t > 2.0 \
		and (squad == null or squad.cover_fire_until <= world.time)


func _is_quiet() -> bool:
	return _fight_every() == QUIET_EVERY


func _fight_tick(dt: float) -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_fight_tick_work(dt)
	if stamp:
		world.detail("_fight_tick", stamp)


func _fight_tick_work(dt: float) -> void:
	var moving := _move_tick(dt, _speed())
	if not moving and _prone_back_goal == Vector3.INF and _prone_settle <= 0.0:
		_apply_sep(dt)
		_settle_y(dt)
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
	_weapon_tick(dt, moving, FireMode.NORMAL)
	_choose_act(moving or _shuffle)
	if _prone_back_goal != Vector3.INF or _prone_settle > 0.0:
		act = Act.WALK if _prone_back_speed > 0.0 else Act.IDLE
	_idle_tick(dt, moving)


# --- downtime -------------------------------------------------------------------------

## When nothing has happened for a while men get bored: they chat and rib each
## other, smoke, sit down, stretch, check their kit. Anything at all - an order,
## a shot, an enemy seen - and it's over.
func _idle_tick(dt: float, moving: bool) -> void:
	var calm := not moving and not _danger() and _sector == Vector3.ZERO and reload_t <= 0.0 and world.time - last_shot_t > 12.0 and mounted == null and not _target_valid(target)
	if not calm:
		calm_t = 0.0
		if idle_act != 0:
			_end_idle()
		return
	calm_t += dt
	if _fought and calm_t >= 20.0 and calm_t - dt < 20.0:
		_after_fight()
	if strain > 0.0:
		strain = maxf(0.0, strain - dt * 0.004)  # only quiet takes the fight out of a man
	if idle_act != 0:
		var partner_gone: bool = idle_act == Act.IDLE_CHAT and (chat_with == null or not is_instance_valid(chat_with) or chat_with.gone or chat_with.chat_with != self or chat_with.life != Life.ALIVE)
		if world.time > idle_until or partner_gone:
			_end_idle()
			return
		act = idle_act
		posture = Post.STAND
		if idle_act == Act.IDLE_CHAT and chat_with != null:
			var to: Vector3 = Defs.flat(chat_with.position - position)
			if to.length() > 0.3:
				_face(to.normalized(), dt, 4.0)
			_banter_tick()
		return
	if calm_t < 12.0 or world.time < idle_next:
		return
	_start_idle()


func _start_idle() -> void:
	idle_next = world.time + world.rng.randf_range(6.0, 16.0)
	if mourn_id >= 0 and _start_mourn():
		return
	if not _mercy_done and _start_aid():
		return
	var ti := 1 if team == 1 else 0
	if world.rng.randf() < 0.35 and world.time - float(world.last_chat[ti]) > 8.0:
		var mate := _chat_mate()
		if mate:
			_start_chat(mate)
			return
	var picks := [Act.IDLE_SMOKE, Act.IDLE_SIT, Act.IDLE_STRETCH, Act.IDLE_CHECK, Act.IDLE_LOOK, Act.IDLE_LOOK]
	idle_act = picks[world.rng.randi() % picks.size()]
	var dur := {Act.IDLE_SMOKE: 16.0, Act.IDLE_SIT: 24.0, Act.IDLE_STRETCH: 3.2, Act.IDLE_CHECK: 5.0, Act.IDLE_LOOK: 6.0}
	idle_until = world.time + float(dur[idle_act]) * world.rng.randf_range(0.8, 1.3)
	if world.rng.randf() < 0.22:
		say(line(Personality.BORED, BORED[1 if team == 1 else 0]))
	_incident()


# --- who he is: what he does with a quiet moment, a kill, a friend lost ----------------

static var _debug_incidents := OS.has_environment("FL_DEBUG_INCIDENTS")  # (to see them) far more often


## Bored men with rifles do things the manual says they mustn't. A man whose
## training hasn't stuck lets a round go by accident; a hunter takes a shot at
## game he could eat, a cold one at whatever moves, a reckless one for the fun
## of it. A disciplined man does neither. Off his own random numbers, never
## the battle's.
func _incident() -> void:
	if pers == Personality.NONE or riding != null or ctl_peer != 0 or wdef.is_empty() or mag <= 1 or disc > 0.45:
		return
	var ti := 1 if team == 1 else 0
	var last: float = world.last_incident[ti]  # one every few minutes at most
	var roll := vrand() & 0x3FF
	if _debug_incidents:
		roll >>= 4
		last = -999.0
	if disc < -0.35 and roll < 4 and world.time - last > 300.0:
		world.last_incident[ti] = world.time
		_negligent_discharge()
		return
	var chance := 0
	if temper == Personality.COLD:
		chance = 40
	elif Personality.hunter(bg, heart, disc):
		chance = 25
	elif temper == Personality.RECKLESS:
		chance = 12
	if roll >= chance or world.time - last < 150.0:
		return
	world.last_incident[ti] = world.time
	# what he shoots at is each player's own wildlife round him (it's only
	# drawn, never simulated): their game finds it, or he holds his fire
	mag -= 1
	last_shot_t = world.time
	var ld: Soldier = squad.leader if squad and is_instance_valid(squad.leader) and not squad.leader.gone else null
	var rebuker := ld.eid if ld != null and ld != self and ld.life == Life.ALIVE and ld.disc > -0.2 else -1
	world.fx_event([Fx.QUARRY, eid, vrand(), rebuker])
	world.remember(team, Personality.M_QUARRY, self)
	world.stat("quarry_shot")


## A round let go by accident, into the dirt at his feet: a scare, a shout,
## and a sergeant's opinion of him.
func _negligent_discharge() -> void:
	mag -= 1
	last_shot_t = world.time
	var fwd := Defs.dir_of(rotation.y)
	var at := position + fwd * 1.7
	at.y = world.ground_y(at)
	world.fx_event([Fx.SHOT, position + Vector3(0, 1.05, 0) + fwd * 0.5, at, Fx.HIT_DIRT, String(wdef.get("snd", "rifle")), eid])
	say(String(Personality.ND_LINES[Personality.below(vrand(), Personality.ND_LINES.size())]), true)
	var ld: Soldier = squad.leader if squad and is_instance_valid(squad.leader) and not squad.leader.gone else null
	if ld != null and ld != self and ld.life == Life.ALIVE:
		ld.say(String(Personality.ND_REBUKES[Personality.below(vrand(), Personality.ND_REBUKES.size())]), true)
	world.remember(team, Personality.M_ND, self)
	world.stat("negligent_discharge")


## He put a man down. His first lands hard on anyone but a career soldier or
## a cold one: a word, and it stays with him.
func on_kill() -> void:
	kills += 1
	if pers == Personality.NONE:
		return
	if kills == 1 and bg != Personality.CAREER and temper != Personality.COLD:
		strain = minf(1.0, strain + 0.08 + 0.15 * maxf(heart, 0.0))
		remark(Personality.FIRST_KILL, [], true)
		world.emote(self, Personality.MOOD_SHAKEN)
		world.remember(team, Personality.M_FIRST_KILL, self)
		world.stat("first_kill")
		return
	var odds := 70 if temper == Personality.COLD or temper == Personality.RECKLESS else 35
	if (vrand() & 0xFF) < odds:
		remark(Personality.KILL)


## A friend killed beside him: it weighs on every man there but a cold one,
## the more the more he cares; the first to speak says so.
func on_buddy_killed(dead: Soldier, spoken: bool) -> bool:
	if pers == Personality.NONE:
		return false
	var friend := dead.eid == buddy_id
	if temper != Personality.COLD:
		strain = minf(1.0, strain + 0.06 + 0.12 * maxf(heart, 0.0) + (0.15 if friend else 0.0))
		_lost_in_fight += 1
	if friend or (heart > 0.45 and mourn_id < 0 and (vrand() & 0xFF) < 90):
		mourn_id = dead.eid  # he'll go to him when it's quiet
	if friend:
		buddy_id = -1
		if temper != Personality.COLD:
			# his mate: he says so whoever spoke first
			say(Personality.named(String(Personality.FRIEND_LOST[Personality.below(vrand(), Personality.FRIEND_LOST.size())]), dead.sname), true)
			world.emote(self, Personality.MOOD_GRIEF)
			world.stat("friend_lost")
			return true
	if spoken:
		return false
	remark(Personality.BUDDY, [], true, dead.sname)
	if heart > 0.2:
		world.emote(self, Personality.MOOD_GRIEF)
	return true


## The first quiet after a fight he came through: it changes a man. Come
## through it in one piece and he's steadier for it, and a little more of a
## soldier; lose friends beside him and come out of it worn to the bone, and
## something gives. His temper is read again off what he's become.
func _after_fight() -> void:
	_fought = false
	fights += 1
	if pers == Personality.NONE:
		_lost_in_fight = 0
		return
	var was := temper
	if _lost_in_fight > 0 and strain > 0.45 and heart > -0.45:
		nerve = maxf(-1.0, nerve - 0.08 - 0.04 * _lost_in_fight)
	elif strain < 0.5:
		nerve = minf(1.0, nerve + 0.07 * (1.0 - nerve))
		disc = minf(1.0, disc + 0.03 * (1.0 - disc))
	_lost_in_fight = 0
	pers = Personality.pack(bg, nerve, drive, heart, disc)
	nerve = Personality.axis(pers, 0)
	disc = Personality.axis(pers, 3)
	temper = Personality.temper_of(nerve, drive, heart, disc)
	world.push_props(self, {"pers": pers})
	if temper == was:
		return
	var steadier := temper == Personality.STEADY or temper == Personality.BRAVE
	var said: Array = Personality.HARDEN_LINES if steadier else Personality.BREAK_LINES
	say(String(said[Personality.below(vrand(), said.size())]), true)
	world.emote(self, Personality.MOOD_RESOLVE if steadier else Personality.MOOD_SHAKEN)
	world.remember(team, Personality.M_HARDENED if steadier else Personality.M_BROKE, self)
	world.stat("temper_hardened" if steadier else "temper_broke")


## A nervous man told to move out under heavy fire: half a beat before he
## goes, and you hear it. Not again for a while.
func _maybe_hesitate() -> void:
	if pers == Personality.NONE or ctl_peer != 0 or life != Life.ALIVE or suppression < 55.0 or world.time < _hesit_next:
		return
	if temper != Personality.NERVOUS and nerve_now() > -0.35:
		return
	_hesit_next = world.time + 20.0
	var r := vrand()
	_hesit_t = 0.3 + 0.2 * float(r & 0xFF) / 255.0
	say(String(Personality.HESITATE_LINES[Personality.below(r >> 8, Personality.HESITATE_LINES.size())]), true)
	world.emote(self, Personality.MOOD_FEAR)
	world.stat("hesitate")


## In the first real quiet he goes to a friend killed beside him, kneels a
## moment and says goodbye. Anything at all (an order, a shot) and he's back
## to it.
func _start_mourn() -> bool:
	var body := world.entity(mourn_id) as Soldier
	if body == null or body.gone or body.life != Life.DEAD or ctl_peer != 0 or riding != null or mounted != null or squad == null \
			or Defs.flat(body.position - position).length() > 35.0:
		mourn_id = -1
		return false
	_clear_task()
	task = SoldierTask.MOURN
	task_ent = body
	task_phase = 0
	_mourn_order = squad.order_n
	go_to(body.position, "task", 0)
	return true


func _mourn_tick(dt: float) -> void:
	var body := task_ent as Soldier
	if body == null or body.gone or _danger() or squad == null or squad.order_n != _mourn_order:
		mourn_id = -1
		task = ""
		stop_moving()
		return
	if task_phase == 0:
		if Defs.flat(body.position - position).length() < 1.3:
			task_phase = 1
			task_t = 6.0
			stop_moving()
			say(Personality.named(String(Personality.MOURN_LINES[Personality.below(vrand(), Personality.MOURN_LINES.size())]), body.sname), true)
			world.emote(self, Personality.MOOD_GRIEF)
			world.stat("mourn")
		else:
			if not is_moving():
				go_to(body.position, "task", 0)
			_move_tick(dt, _speed() * 0.7)
			_choose_act(true)
		return
	act = Act.HEAL  # closes his eyes, pulls something over his face
	posture = Post.CROUCH
	_face(Defs.flat(body.position - position), dt, 4.0)
	task_t -= dt
	if task_t <= 0.0:
		mourn_id = -1
		strain = maxf(0.0, strain - 0.05)  # it helps, a little
		task = ""


## A dog or a cat sat at his feet in a quiet moment, looking up at him (Pet):
## a man with any heart in him gives it something from his rations now and
## then. Enough of that and it follows him about (Pet.fed_by).
func maybe_feed(best: Pet) -> bool:
	if pers == Personality.NONE or ctl_peer != 0 or riding != null or mounted != null or heart < -0.3 or task != "" or life != Life.ALIVE:
		return false
	if best.friend_id >= 0 and best.friend_id != eid:
		return false
	# the soft-hearted and the farm boys feed it; the rest now and then
	var odds := 70 + int(80.0 * maxf(heart, 0.0)) + (40 if bg == Personality.FARM else 0) + (60 if best.friend_id == eid else 0)
	if (vrand() & 0xFF) >= odds:
		return false
	_clear_task()
	task = SoldierTask.FEED
	task_ent = best
	task_phase = 0
	go_to(best.position, "task", 0)
	return true


func _feed_tick(dt: float) -> void:
	var p := task_ent as Pet
	if p == null or p.gone or p.st == Pet.ST_FLEE or _danger():
		task = ""
		stop_moving()
		return
	if task_phase == 0:
		if Defs.flat(p.position - position).length() < 1.5:
			task_phase = 1
			task_t = 3.5
			stop_moving()
			var lines: Array = FEED_LINES[p.species]
			say(String(lines[Personality.below(vrand(), lines.size())]), true)
		else:
			if not is_moving() or Defs.flat(p.position - goal).length() > 2.0:
				go_to(p.position, "task", 0)
			_move_tick(dt, _speed() * 0.6)
			_choose_act(true)
		return
	act = Act.HEAL  # down on his heels, holding it out
	posture = Post.CROUCH
	_face(Defs.flat(p.position - position), dt, 4.0)
	task_t -= dt
	if task_t <= 0.0:
		p.fed_by(self)
		task = ""
		task_ent = null


const FEED_LINES := [
	["Here, boy. Easy.", "C'mere. You hungry?", "Here. Don't tell anyone.", "Sit. Good dog."],
	["Psst psst psst. Here, kitty.", "Here, cat. Go on.", "There you go, puss.", "Don't scratch me, I'm being nice."],
]


## A medic with a heart, once the shooting's stopped, goes over to a wounded
## man of the other side and patches him up. The man stops bleeding out and
## holds his fire; sometimes he thanks him.
func _start_aid() -> bool:
	if pers == Personality.NONE or ctl_peer != 0 or riding != null or mounted != null or not udef.get("medic", false) or heart < 0.0 or disc < -0.4:
		return false
	for o in world.soldiers_near(position, 30.0):
		if o.team == team or o.team < 0 or o.life != Life.DOWNED or o.dragged_by != null or not o.carried_by.is_empty() or o.aid_by != null:
			continue
		if (vrand() & 0xFF) >= 170:
			return false
		_clear_task()
		task = SoldierTask.AID
		task_ent = o
		task_phase = 0
		o.aid_by = self
		go_to(o.position, "task", 0)
		return true
	return false


func _aid_tick(dt: float) -> void:
	var w := task_ent as Soldier
	if w == null or w.gone or w.life != Life.DOWNED or w.aid_by != self or _danger():
		if w != null and w.aid_by == self and task_phase < 2:
			w.aid_by = null
		task = ""
		stop_moving()
		return
	if task_phase == 0:
		if Defs.flat(w.position - position).length() < 1.4:
			task_phase = 1
			task_t = heal_time() * 0.8
			stop_moving()
			say(String(Personality.MERCY_LINES[Personality.below(vrand(), Personality.MERCY_LINES.size())]), true)
			world.emote(self, Personality.MOOD_MERCY)
		else:
			if not is_moving():
				go_to(w.position, "task", 0)
			_move_tick(dt, _speed())
			_choose_act(true)
		return
	act = Act.HEAL
	posture = Post.CROUCH
	_face(Defs.flat(w.position - position), dt, 8.0)
	task_t -= dt
	if task_t <= 0.0:
		task_phase = 2
		w.bleed = w.bleed_max
		_mercy_done = true
		if (vrand() & 0xFF) < 150:
			w.say(String(Personality.MERCY_THANKS[Personality.below(vrand(), Personality.MERCY_THANKS.size())]), true)
		world.stat("mercy")
		task = ""
		task_ent = null


func _chat_mate() -> Soldier:
	for o in world.soldiers_near(position, 6.0):
		if o == self or o.team != team or o.life != Life.ALIVE or o.chat_with != null or o.calm_t < 5.0 or o.task != "" or o.is_moving():
			continue
		return o
	return null


func _start_chat(mate: Soldier) -> void:
	var lines: Array = BANTER[1 if team == 1 else 0]
	var ex: Array = lines[world.rng.randi() % lines.size()]
	# what's happened today comes up more than the old jokes do
	var talk := _memory_talk(mate)
	if not talk.is_empty():
		ex = talk
	# two men who talk in the quiet become mates
	if buddy_id < 0 and mate.buddy_id < 0 and mate.squad == squad and squad != null and pers != Personality.NONE and (vrand() & 0xFF) < 128:
		buddy_id = mate.eid
		mate.buddy_id = eid
		world.stat("buddies")
	var dur := 3.5 + ex.size() * 2.8
	for s in [self, mate]:
		s.chat_with = mate if s == self else self
		s.idle_act = Act.IDLE_CHAT
		s.idle_until = world.time + dur
		s.idle_next = world.time + dur + world.rng.randf_range(25.0, 60.0)
		s._banter.clear()
	for i in ex.size():
		var who: Soldier = self if i % 2 == 0 else mate
		var other: Soldier = mate if i % 2 == 0 else self
		var txt: String = ex[i]
		if txt.contains("%s"):
			txt = txt % other.sname
		who._banter.append([world.time + 0.3 + i * 2.8, txt])
	# the one who didn't get the last word laughs it off
	var listener: Soldier = mate if ex.size() % 2 == 1 else self
	listener._banter.append([world.time + ex.size() * 2.8 - 0.6, "!laugh"])
	world.stat("banter")
	world.last_chat[1 if team == 1 else 0] = world.time


## Something from today worth talking about: the newest thing his side
## remembers that's had a moment to sink in and hasn't been talked to death.
func _memory_talk(mate: Soldier) -> Array:
	if pers == Personality.NONE or (vrand() & 0xFF) >= 110:
		return []
	var mem: Array = world.memories[1 if team == 1 else 0]
	for i in range(mem.size() - 1, -1, -1):
		var m: Array = mem[i]
		var age: float = world.time - float(m[0])
		if age < 20.0 or age > 900.0 or int(m[5]) >= 2:
			continue
		var ex := Personality.memory_talk(m, self, mate, vrand())
		if ex.is_empty():
			continue
		m[5] = int(m[5]) + 1
		world.stat("memory_talk")
		return ex
	return []


func _banter_tick() -> void:
	while not _banter.is_empty() and world.time >= float(_banter[0][0]):
		var e: Array = _banter.pop_front()
		if String(e[1]) == "!laugh":
			_laugh_until = world.time + 1.8
			if world.rng.randf() < 0.6:
				say(_pick(Barks.LAUGHS), true)
		else:
			say(String(e[1]), true)
	if world.time < _laugh_until:
		act = Act.IDLE_LAUGH


func _end_idle() -> void:
	idle_act = 0
	_banter.clear()
	_laugh_until = 0.0
	if chat_with != null and is_instance_valid(chat_with) and chat_with.chat_with == self:
		chat_with.chat_with = null
	chat_with = null
	idle_next = world.time + world.rng.randf_range(5.0, 12.0)


func _choose_act(moving: bool) -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_choose_act_work(moving)
	if stamp:
		world.detail("_choose_act", stamp)


func _choose_act_work(moving: bool) -> void:
	if _hesit_t > 0.0:
		moving = false
	if door_wait > 0.0:
		act = Act.KICK if door_kick else Act.IDLE
	elif reload_t > 0.0:
		act = Act.RELOAD
	elif world.time - last_shot_t < 0.35:
		act = Act.SHOOT
	elif moving:
		if _crawling():
			act = Act.CRAWL
		elif slide_t > 0.0:
			act = Act.SLIDE
		elif vaulting:
			act = Act.VAULT
		else:
			act = Act.RUN if _speed() > 3.2 else Act.WALK
	else:
		act = Act.IDLE
		# blown after a long rush: bent over, hands on his knees
		if stamina < 0.3 and posture == Post.STAND and world.time - last_shot_t > 1.5 and not _target_valid(target):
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
	var calm := not want_fire and not pinned and suppression < 12.0 and world.time - _supp_t > 4.0 and reload_t <= 0.0 and hit_dirt_t <= 0.0
	if calm:
		if not peek_up:
			peek_up = true
			_peek_from = world.time
			_up_supp = suppression
		blind = false
		_watching = true
		return
	if _watching:
		_watching = false
		if want_fire and peek_up:
			# already up and looking: he opens fire from there
			peek_t = world.rng.randf_range(2.2, 4.0)
			_peek_from = world.time - 0.4
			_up_supp = suppression
			_stayed = false
		else:
			peek_up = false
			peek_t = world.rng.randf_range(0.6, 1.4)
		return
	if peek_up:
		# drew fire: once he's got a burst off, rounds start cracking round his head
		var drew := suppression - _up_supp > 28.0 and world.time - _peek_from > 1.1
		# (a pinned man's snap shot is short already: it's peek_t that ends it)
		var done := peek_t <= 0.0 or reload_t > 0.0 or not want_fire or drew or suppression >= 88.0
		var gun := w.has("deploy")
		if gun:
			# a tripod gun stays up on the wall firing for as long as there's
			# something to fire at: it's down only when it draws too much fire
			done = reload_t > 0.0 or not want_fire or drew or pinned or suppression >= 88.0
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
			peek_t = world.rng.randf_range(0.6, 1.4) * (1.8 if suppression > 30.0 else 1.0) * (2.2 if drew else 1.0)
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
	_up_supp = suppression
	_stayed = false
	if world.settings.get("debug", false):
		world.stat("t%d_peek" % team)


func _weapon_tick(dt: float, moving: bool, mode: FireMode) -> void:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_weapon_tick_work(dt, moving, mode)
	if stamp:
		world.detail("_weapon_tick", stamp)


func _weapon_tick_work(dt: float, moving: bool, mode: FireMode) -> void:
	fire_t -= dt
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0:
			_finish_reload()
	var w := cur_weapon()
	# a shaken squad is pinned sooner; a man who'll take a risk comes up
	# under fire a cautious one would wait out
	var pinned := suppression >= (squad.pin_at() if squad else 60.0) + 8.0 * drive
	var danger := _danger()
	var have_target := _target_valid(target)
	var own_cf := cf_until > world.time
	var cf := own_cf or (squad != null and squad.cover_fire_until > world.time)
	var cfp: Vector3 = cf_pos if own_cf else (squad.cover_fire_pos if squad else Vector3.ZERO)
	var fire_free := may_fire()
	var target_ok := have_target and may_engage(target)
	var want_fire := target_ok or (cf and fire_free)
	var want := Post.STAND
	var shoot_ok := false
	if mode == FireMode.ESCORT:
		want = Post.STAND
		shoot_ok = true
	elif mode == FireMode.CREW:
		# behind the gun: kneeling in a nest, standing on the fire step of a
		# trench bay; under fire too heavy to work the gun he gets down
		var bay: bool = mounted != null and mounted.variant == 1
		var down := suppression >= 88.0
		want = (Post.CROUCH if bay else Post.PRONE) if down else (Post.STAND if bay else Post.CROUCH)
		shoot_ok = not down
		peek_up = false
		if not have_target and not cf:
			_face(cover_threat, dt, 3.0)
	elif moving:
		if _crawling():
			want = Post.PRONE
		elif goal_kind == MoveGoal.COVER and danger and Defs.flat(goal - position).length() < 4.0:
			want = Post.CROUCH  # the last few metres to the wall, or along it: bent double
		else:
			want = Post.CROUCH if (move_mode == 0 and danger and suppression > 20.0) else Post.STAND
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
		elif danger:
			want = Post.PRONE if suppression > 35.0 else Post.CROUCH
		elif _sector != Vector3.ZERO:
			# out in the open at a halt: take a knee; the gun goes down on its bipod
			want = Post.PRONE if utype in MG_TYPES else Post.CROUCH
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
	if hit_dirt_t > 0.0 and mode != FireMode.ESCORT and not moving:
		want = Post.PRONE
		shoot_ok = false
	if world.water and world.water.depth_at(position) > 0.15:
		want = Post.STAND
	# A brief duck should not abandon a useful firing position.
	if want == Post.PRONE and not moving and mode == FireMode.NORMAL and (not at_cover or pinned):
		if not _prepare_prone(dt):
			want = Post.CROUCH
			if _prone_back_goal != Vector3.INF or _prone_settle > 0.0: shoot_ok = false
	else:
		_cancel_prone_backstep()
		if want == Post.PRONE and not _room_for_prone(): want = Post.CROUCH
	posture = want
	posture = want
	if not shoot_ok or reload_t > 0.0 or w.is_empty() or (fire_t > 0.0 and crew_mount() == null):
		return
	if suppression >= 88.0 and mode != FireMode.ESCORT:
		return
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
	elif not fire_free:
		return  # holding his fire: no covering fire, no shots at where they were
	elif w.has("aim"):
		return  # (a sniper fires at a man he has in his sights, never at ground)
	elif cf and Defs.flat(cfp - position).length() < float(w.range) * 1.1:
		if w.has("supp_r"):
			aim_pt = _beaten_zone(cfp)
		else:
			aim_pt = cfp + Vector3(world.rng.randf_range(-2.5, 2.5), world.rng.randf_range(0.6, 1.4), world.rng.randf_range(-2.5, 2.5))
	elif squad and (utype in MG_TYPES or not gun_override.is_empty()):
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
func _shoot(aim_pt: Vector3, aim_ent: Entity, moving: bool, cover_fire: bool, steady := 1.0, aimed := false) -> void:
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
	accm *= 0.75 + 0.25 * clampf(stamina / 0.5, 0.0, 1.0)  # the muzzle heaving with his breathing
	accm *= steady
	world.combat.fire_bullet(self, muzzle, aim_pt, aim_ent, w, accm, aimed)
	if burst_left <= 0:
		# a man under fire shoots less: longer between bursts the more rounds
		# are cracking past him (that's what winning the firefight means)
		var supp_k := 1.0 + clampf(suppression - 20.0, 0.0, 80.0) / 40.0
		fire_t = world.rng.randf_range(0.5, 1.2) * (2.4 if low else 1.0) * (0.65 if cover_fire else 1.0) * supp_k
	else:
		fire_t = float(w.interval) * world.rng.randf_range(0.9, 1.25)
	if mag <= 0 and reserve > 0 and not infinite:
		_start_reload()


func _start_reload() -> void:
	if reserve <= 0 or reload_t > 0.0:
		return
	reload_t = float(cur_weapon().get("reload", 2.0))
	burst_left = 0
	if world.rng.randf() < 0.3:
		say(line(Personality.RELOAD, Barks.RELOAD))


func _finish_reload() -> void:
	var take := mini(int(cur_weapon().get("mag", 30)), reserve)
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
			hit_dirt_t = maxf(hit_dirt_t, 1.6)  # and down
		"pickup":
			var g: Projectile = act_data.get("g")
			if g and not g.gone and g.held_by == self:
				var tp := _rethrow_target(g)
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
			world.combat.fire_mortar(self, position + Vector3(0, 1.0, 0), act_data.pos, String(act_data.kind))
		"launch_drone":
			var t2: Entity = act_data.get("target")
			if t2 and not t2.gone:
				drone_ctrl = world.combat.launch_drone(self, t2)
				if drone_ctrl:
					task = SoldierTask.PILOT


func _rethrow_target(g: Projectile) -> Vector3:
	var src: Entity = world.entity(g.thrower_id)
	if src and not src.gone and src.team != team:
		return src.position
	if squad:
		var lk: Dictionary = squad.last_known_near(position, 30.0, 10.0)
		if not lk.is_empty():
			return lk.pos
	return position + Defs.dir_of(rotation.y) * 18.0


func _try_grenade() -> bool:
	if frags <= 0 or world.time < grenade_cd or suppression > 70.0 or squad == null or squad.ambush or not may_fire():
		return false
	if is_moving():
		return false
	grenade_cd = world.time + 2.5
	var best: Soldier = null
	var best_n := 0
	for k in squad.known.values():
		var e = k.e
		if not (e is Soldier) or e.gone or e.life != Life.ALIVE:
			continue
		if world.time - float(k.t) > 6.0:
			continue
		var d := Defs.flat(e.position - position).length()
		if d < 9.0 or d > 27.0:
			continue
		var hidden: bool = not (e in vis_targets) or e.posture == Post.CROUCH or e.posture == Post.PRONE
		if not hidden:
			continue
		var n := 1
		if e.at_cover and e.cover_mat >= Cover.HARD:
			n += 1  # behind sandbags or stone a rifle won't shift him: a grenade will
		for o in world.soldiers_near(e.position, 4.0):
			if o != e and o.team == e.team and o.life == Life.ALIVE:
				n += 1
		if n > best_n:
			best_n = n
			best = e
	if best == null or world.rng.randf() > 0.3 + 0.12 * best_n:
		return false
	var d2 := Defs.flat(best.position - position).length()
	var tp := best.position + Vector3(world.rng.randf_range(-1, 1), 0, world.rng.randf_range(-1, 1)) * d2 * 0.07
	frags -= 1
	grenade_cd = world.time + world.rng.randf_range(12.0, 20.0)
	world.stat("frag_auto")
	var ck := SoldierBrain.cook_time(self, best, d2)
	if ck > 0.0:
		# held after the spoon flies, so it goes off before they can throw it back
		world.stat("frag_cooked")
		_begin_action("cook", ck, {})
		_queued_throw = {"pos": tp, "kind": "frag", "fuse": 3.4 - ck - 0.6}
		if world.rng.randf() < 0.4:
			say(_pick(Barks.COOK), true)
		return true
	_begin_action("throw", 0.6, {"pos": tp, "kind": "frag"})
	say(line(Personality.FRAG, Barks.FRAG), true)
	return true


var _queued_throw: Dictionary = {}  # the throw that follows cooking it


func _try_rocket() -> bool:
	if rockets <= 0 or world.time < rocket_cd:
		return false
	if squad and squad.ambush:
		return false
	var tgt: Entity = null
	for e in vis_targets:
		if e is Vehicle and Defs.flat(e.position - position).length() < 75.0 and may_engage(e):
			tgt = e
			break
	if tgt == null and squad:
		# down in a trench or behind a wall he can't see it himself, but his mates
		# have called it: he pops up, takes aim and fires
		var eye := position + Vector3(0, 1.6 + _ground(), 0)
		for k in squad.known.values():
			var ke = k.e
			if ke is Vehicle and not ke.gone and world.time - float(k.t) < 6.0 and Defs.flat(ke.position - position).length() < 70.0 and may_engage(ke):
				if world.combat.clear_line(eye, ke.center_point(), get_exclude() + ke.get_exclude()):
					tgt = ke
					break
	if tgt == null and forced_target is Structure and not forced_target.gone and Defs.flat(forced_target.position - position).length() < 60.0:
		tgt = forced_target
	if tgt == null:
		return false
	rockets -= 1
	rocket_cd = world.time + 4.5
	world.stat("rocket")
	_begin_action("launch", 0.8, {"target": tgt})
	say("RPG!" if team == 1 else "Rocket out! Backblast clear!", true)
	return true


## The man with the anti-aircraft launcher: an aircraft in reach, and he
## shoulders it, waits for the seeker's tone and fires. One tube, a long
## reload, a few missiles; never at anything on the ground.
func _try_manpads() -> bool:
	if manpads <= 0 or world.time < manpads_cd:
		return false
	manpads_cd = world.time + 0.5  # (he looks up again in half a second)
	if squad and squad.ambush:
		return false
	var tgt: Entity = AirDefence.of(world).gunner_target(self)
	if tgt == null or not may_engage(tgt):
		return false
	manpads -= 1
	manpads_cd = world.time + AirDefence.MANPADS_RELOAD
	_begin_action("launch", AirDefence.MANPADS_AIM, {"target": tgt, "aa": true})
	say(_pick(Barks.MANPADS[1 if team == 1 else 0]), true)
	return true


func _try_drone() -> bool:
	if drones_left <= 0 or world.time < drone_cd or drone_ctrl != null or not may_fire():
		return false
	drone_cd = world.time + 3.0
	var tgt: Entity = world.rules.fpv_target(team, position, 230.0)
	if tgt == null:
		return false
	drones_left -= 1
	drone_cd = world.time + world.rng.randf_range(18.0, 26.0)
	world.stat("drone_launch")
	_begin_action("launch_drone", 1.4, {"target": tgt})
	say("Drone up.", true)
	return true


func _try_melee() -> bool:
	if world.time < melee_cd or wdef.is_empty():
		return false
	for e in world.soldiers_near(position, 1.9):
		if e.team == team or e.team < 0 or e.life != Life.ALIVE or e.flinging:
			continue
		melee_cd = world.time + 1.4
		world.stat("melee")
		_begin_action("melee", 0.55, {"target": e})
		return true
	return false


func _react_grenade(dive_only: bool) -> bool:
	for g in world.projectiles:
		if g.ptype != ProjectileKind.FRAG or g.held_by != null:
			continue
		var d := Defs.flat(g.position - position).length()
		if d > 7.5:
			continue
		if seen_grenades.has(g.eid):
			continue
		if g.flying and g.fuse > 2.2 and d > 4.0:
			continue
		if seen_grenades.size() > 24:
			seen_grenades.clear()  # old rounds are long gone
		seen_grenades[g.eid] = true
		say(line(Personality.GRENADE, Barks.GRENADE), true)
		if not dive_only and d < 3.8 and g.fuse > 1.8 and g.thrown_back < 1 and suppression < 75.0 and world.rng.randf() < 0.25 and not wdef.is_empty():
			task = SoldierTask.GRENADE_PICKUP
			world.stat("grenade_pickup")
			task_ent = g
			stop_moving()
			return true
		_dive_from(g.position)
		return true
	return false


func _dive_from(p: Vector3) -> void:
	var d := Defs.flat(position - p)
	dive_dir = d.normalized() if d.length() > 0.1 else Defs.dir_of(world.rng.randf() * TAU)
	_face_now(dive_dir)
	dive_t = DIVE_SECONDS
	act = Act.DIVE
	world.stat("dive")
	stop_moving()
	at_cover = false
	peek_up = false


var _fire_flee_t := 0.0


## Too close to a fire: he gets back out of the heat, shouting about it, and
## finds somewhere else to fight from.
func flee_fire(from: Vector3) -> void:
	if life != Life.ALIVE or mounted != null or riding != null or task in _TASKS_CANT_FLEE or act == Act.DIVE:
		return
	if world.time < _fire_flee_t:
		return
	_fire_flee_t = world.time + 2.5
	var away := Defs.flat(position - from)
	away = away.normalized() if away.length() > 0.1 else Defs.dir_of(world.rng.randf() * TAU)
	var dest := world.nav.nearest_walkable(position + away * 7.0)
	at_cover = false
	peek_up = false
	_clear_cover()
	next_cover_eval = world.time + 2.0
	go_to(dest, "slot", 2)
	world.stat("fire_flee")
	if world.rng.randf() < 0.4:
		say(_pick(Barks.FIRE), true)


func _react_drones() -> void:
	for d in world.drones:
		if d.team == team or d.dead:
			continue
		var dist := position.distance_to(d.position)
		if dist > 45.0:
			continue
		if not heard_drones.has(d.eid):
			if heard_drones.size() > 16:
				heard_drones.clear()
			heard_drones[d.eid] = true
			say(_pick(Barks.DRONE), true)
		if d.diving and dist < 9.0 and Defs.flat(d.target_pos - position).length() < 5.5 and world.rng.randf() < 0.8:
			_dive_from(d.position)
			return


func _gpick_tick(dt: float) -> void:
	var g := task_ent as Projectile
	if g == null or g.gone or (g.held_by != null and g.held_by != self):
		task = ""
		return
	if g.fuse < 0.7:
		task = ""
		_dive_from(g.position)
		return
	var to := Defs.flat(g.position - position)
	act = Act.RUN
	posture = Post.STAND
	if to.length() < 0.9:
		g.pick_up(self)
		task = ""
		_begin_action("pickup", 0.2, {"g": g})
		return
	var np := position + to.normalized() * minf(to.length(), 5.0 * dt)
	if world.nav.can_step(position, np):
		position = np
	_face(to, dt, 14.0)


func _scavenge() -> void:
	if wdef.is_empty() or world.time < scav_t or int(wdef.ammo) >= 9000:
		return
	if total_ammo() >= int(wdef.ammo * 0.65):
		return
	scav_t = world.time + 1.5
	for s in world.soldiers_near(position, 3.2):
		if s.life == Life.DEAD and s.loot > 0:
			var need := int(wdef.ammo) - total_ammo()
			var take := mini(need, s.loot)
			s.loot -= take
			reserve += take
			out_said = false
			world.stat("scavenge")
			low_ammo_said = false
			if world.rng.randf() < 0.6:
				say(_pick(Barks.SCAVENGE))
			if mag <= 0:
				_start_reload()
			return


func _seek_resupply() -> bool:
	if world.time < resupply_t:
		return false
	resupply_t = world.time + 6.0
	var best: Soldier = null
	var bd := 25.0
	for s in world.soldiers_near(position, 25.0):
		if s.life == Life.DEAD and s.loot > 0:
			var d := Defs.flat(s.position - position).length()
			if d < bd:
				bd = d
				best = s
	if best:
		task = SoldierTask.RESUPPLY
		world.stat("resupply_body")
		task_ent = best
		go_to(best.position, "task", 1)
		return true
	var f: Structure = world.rules.nearest_fob(team, position)
	var fd := Defs.flat(f.position - position).length() if f else INF
	# a forward ammo cache, if there's one nearer than the FOB
	var cache: Structure = null
	for st in world.structures_near(position, minf(fd, 70.0)):
		if st.skind == StructureKind.AMMO_CACHE and st.team == team and st.built and not st.gone:
			var d := Defs.flat(st.position - position).length()
			if d < fd:
				fd = d
				cache = st
	if cache:
		task = SoldierTask.RESUPPLY
		task_ent = cache
		go_to(cache.position + Defs.flat(position - cache.position).normalized() * 2.2 + Vector3(world.rng.randf_range(-1, 1), 0, world.rng.randf_range(-1, 1)), "task", 1)
		say("Back to the ammo cache!", true)
		world.stat("resupply_cache")
		return true
	if f and fd < 90.0:
		task = SoldierTask.RESUPPLY
		task_ent = f
		go_to(f.position + Vector3(world.rng.randf_range(-4, 4), 0, world.rng.randf_range(-4, 4)), "task", 1)
		say("Falling back for ammo!", true)
		world.stat("resupply_fob")
		return true
	return false


func _resupply_tick(dt: float) -> void:
	var t := task_ent
	if t == null or t.gone:
		task = ""
		return
	if _move_tick(dt, _speed()):
		_choose_act(true)
		return
	act = Act.IDLE
	if t is Soldier:
		if t.loot > 0:
			var take := mini(int(wdef.ammo) - total_ammo(), t.loot)
			t.loot -= take
			reserve += take
			say("Got ammo.")
		_return_to_hold()
	elif total_ammo() >= int(wdef.ammo) - 5:
		_return_to_hold()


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


# --- orders (from Squad) ----------------------------------------------------------------

func can_take_orders() -> bool:
	if life != Life.ALIVE or ctl_peer != 0:
		return false  # (a commander in his player's hands takes them from nobody else)
	if task in _TASKS_NO_ORDERS:
		return false
	if task == SoldierTask.RESCUE and task_phase >= 1:
		return false
	return true


func cmd_move(slot: Vector3, mode: int, face: Vector3) -> void:
	if not can_take_orders():
		return
	if task == SoldierTask.BREACH and task_phase >= 1:
		# stacked on the door with the pin out: the grenade goes in first, then
		# he comes on to wherever the squad is going (see SoldierBrain)
		hold_pos = slot
		hold_face = face if face.length() > 0.1 else hold_face
		leash = 9.0
		bt_reordered = true
		return
	_clear_task()
	hold_pos = slot
	hold_face = face if face.length() > 0.1 else hold_face
	leash = 9.0
	at_cover = false
	cover_type = Cov.NONE
	_clear_cover()
	peek_up = false
	forced_target = null
	go_to(slot, "slot", mode)


## Contact: down where he is - the best cover a few metres round him - facing
## the enemy, and return fire; the squad moves on when it has the upper hand.
func cmd_halt(face: Vector3) -> void:
	if not can_take_orders() or task != "":
		return
	stop_moving()
	hold_pos = world.nav.nearest_walkable(position)
	hold_face = face if face.length() > 0.1 else hold_face
	leash = 8.0
	at_cover = false
	cover_type = Cov.NONE
	_clear_cover()
	peek_up = false
	next_cover_eval = 0.0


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
	if not can_take_orders():
		return
	_clear_task()
	forced_target = t
	hold_pos = slot
	hold_face = Defs.flat(t.position - slot).normalized()
	leash = 10.0
	at_cover = false
	go_to(slot, "slot", 0)


func cmd_retreat(p: Vector3) -> void:
	if life != Life.ALIVE or task in _TASKS_NO_ORDERS:
		return
	_clear_task()
	task = SoldierTask.RETREAT
	forced_target = null
	hold_pos = p
	at_cover = false
	go_to(p, "task", 2)


func cmd_throw(p: Vector3, kind: String) -> void:
	if not can_take_orders():
		return
	_clear_task()
	task = SoldierTask.THROW
	task_pos = p
	throw_kind = kind
	if Defs.flat(p - position).length() > 24.0:
		go_to(position + Defs.flat(p - position).normalized() * (Defs.flat(p - position).length() - 22.0), "task", 1)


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
	if kind == "stance":
		stance = clampi(value, 0, Stance.size() - 1)
		next_cover_eval = 0.0
	else:
		roe = clampi(value, 0, Roe.size() - 1)
	world.push_props(self, {kind: stance if kind == "stance" else roe})


## A direct order from the player to this one soldier. He leaves the squad's
## formation (still shares what it knows) until the squad is given an order.
func unit_order(d: Dictionary) -> void:
	if not can_take_orders():
		return
	var o := String(d.get("o", "move"))
	match o:
		"move":
			var p: Vector3 = d.pos
			var face: Vector3 = d.get("face", Vector3.ZERO)
			if face.length() < 0.1:
				face = Defs.flat(p - position).normalized()
			var q := world.terrain.best_cover_near(p, 2.0, p + face * 40.0, [])
			cmd_move(world.nav.nearest_walkable(q), int(d.get("mode", 0)), face)
			leash = 5.0
		"attack":
			var t = world.entities.get(int(d.get("target", 0)))
			if not (t is Entity) or not t.is_hostile_to(team):
				return
			var w := cur_weapon()
			var rng := float(w.get("range", 40.0)) * 0.8 if not w.is_empty() else 25.0
			var dd: Vector3 = Defs.flat(t.position - position)
			var slot: Vector3 = position if dd.length() <= rng else t.position - dd.normalized() * rng
			cmd_attack(t, world.nav.nearest_walkable(slot))
		"throw":
			var kind := String(d.get("kind", "frag"))
			if kind == "smoke" and smokes <= 0 or kind == "frag" and frags <= 0:
				say("I'm out!", true)
				return
			cmd_throw(d.pos, kind)
		"stop":
			cmd_stop()
		"retreat":
			var f: Structure = world.rules.nearest_fob(team, position)
			if f:
				cmd_retreat(world.nav.nearest_walkable(f.position + Vector3(world.rng.randf_range(-4, 4), 0, world.rng.randf_range(-4, 4))))
		"man":
			var st = world.entities.get(int(d.get("target", 0)))
			if st is Structure and st.team == team and st.built and st.is_mount() and (st.gunner == null or st.gunner.gone or st.gunner.mounted != st):
				start_man(st)
				st.gunner = self
			elif Vantage.is_vantage(st) and Vantage.free_spot(st, team) >= 0 and mounted != st:
				start_man(st)
	detached = true
	say(_pick(Barks.ORDER_ACK), true)


func cmd_stop() -> void:
	if not can_take_orders():
		return
	_clear_task()
	forced_target = null
	stop_moving()
	hold_pos = position
	at_cover = false
	next_cover_eval = 0.0


func _clear_task() -> void:
	_cancel_prone_backstep()
	match task:
		SoldierTask.RESCUE:
			if task_ent is Soldier:
				if task_ent.dragged_by == self:
					task_ent.dragged_by = null
				if task_ent.rescue_claimed == self:
					task_ent.rescue_claimed = null
		SoldierTask.MAN:
			if mounted:
				release_mount()
				return
		SoldierTask.PILOT:
			pass
		SoldierTask.BUILD:
			pass
		SoldierTask.BREACH:
			if squad and squad.breach_by == self:
				squad.breach_by = null
		SoldierTask.AID:
			if task_ent is Soldier and task_ent.aid_by == self and task_phase < 2:
				task_ent.aid_by = null
	task = ""
	task_ent = null
	task_ent2 = null
	backwards = false


func _throw_tick(dt: float) -> void:
	if Defs.flat(task_pos - position).length() <= 25.0:
		var kind := throw_kind
		if kind == "smoke" and smokes <= 0 or kind == "frag" and frags <= 0:
			task = ""
			return
		if kind == "smoke":
			smokes -= 1
			world.stat("smoke")
		else:
			frags -= 1
		task = ""
		_begin_action("throw", 0.6, {"pos": task_pos, "kind": kind})
		say("Smoke out!" if kind == "smoke" else "Frag out!", true)
		return
	if not _move_tick(dt, _speed()):
		task = ""
	_choose_act(true)


func _retreat_tick(dt: float) -> void:
	posture = Post.STAND
	if _move_tick(dt, SPEEDS[2]):
		act = Act.RUN
		return
	task = ""
	act = Act.IDLE
	hold_pos = position
	at_cover = false
	next_cover_eval = 0.0


# --- damage / states ---------------------------------------------------------------------

## Fire coming from round the side of his wall (or from behind it) passes his
## cover by: it shelters him only from the front.
func _flanked(from_pos: Vector3) -> bool:
	if cover_n == Vector3.ZERO or from_pos == Vector3.ZERO:
		return false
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
	elif posture == Post.PRONE:
		m = OPEN_PRONE_SUPP  # flat in the open: nothing between him and the gun but the ground
	if world.in_trench(position) and not world.trench_enfiladed(position, from_pos):
		m *= 0.5  # dug into a trench: the parapet takes it (unless the gun's firing straight down the bay)
	# the same fire rattles a nervous man more than a steady one, and a man
	# the fight has worn down most of all
	m *= clampf(1.0 - 0.15 * nerve_now(), 0.82, 1.25)
	var was_supp := suppression
	suppression = minf(maxf(cap, suppression), suppression + amount * m)
	# a nervous man pinned for the first time in a while: you see him start
	if was_supp < 60.0 and suppression >= 60.0 and temper == Personality.NERVOUS and world.time > _fear_t:
		_fear_t = world.time + 30.0
		world.emote(self, Personality.MOOD_FEAR)
	_supp_t = world.time
	_fought = true
	_fired_on()
	if squad and world.time > reveal_t:
		reveal_t = world.time + 1.0
		squad.report_pos(from_pos)
	if suppression >= 60.0 and world.rng.randf() < 0.05:
		say(line(Personality.PINNED, Barks.PINNED))


func take_damage(amount: float, src, _dir: Vector3, kind := "bullet") -> void:
	if life == Life.DEAD or life == Life.HIDDEN:
		return
	if world.battle:
		world.battle.soldier_hit(self, amount, src)
	_hit_dir = _dir
	_hit_kind = kind
	if life == Life.ALIVE and amount > 0.0 and kind in _HITS_THAT_HURT:
		world.fx_event([Fx.UNIT_HIT, eid, _dir, clampf(amount / 70.0, 0.12, 1.0)])
		world.stat("soldier_hit_reaction")
	if life == Life.DOWNED:
		bleed -= amount * 0.3
		if (kind == "explosion" and amount > 45.0) or bleed <= 0.0 or world.rng.randf() < amount / 300.0:
			_die()
		return
	hp -= amount
	# a side being spared (the tutorial's, while its player learns) is hurt and
	# pinned like anyone, but nobody on it goes down
	if team == world.spare_team:
		hp = maxf(hp, minf(world.spare_floor, hp + amount))
	suppression = minf(100.0, suppression + 22.0)
	if src is Entity and src.team != team and src.team >= 0:
		_fired_on()
	if src is Entity and squad and not src.gone:
		squad.report(src)
	if hp <= 0.0 and OS.has_environment("FL_DEBUG_DEATH"):
		print("DEATH %s team=%d kind=%s src=%s pos=%s in_trench=%s terrain_trench=%s posture=%d cover=%d at_cover=%s" % [sname, team, kind, (src.ekind() if src is Entity else "?"), str(position.snapped(Vector3.ONE * 0.1)), str(world.in_trench(position)), str(world.terrain.in_trench(position)), posture, cover_type, str(at_cover)])
	if world.settings.get("debug", false) and life == Life.ALIVE:
		# what he was doing when it hit him (tuning the cover game)
		var st := "moving" if is_moving() else ("up" if peek_up else ("cover" if at_cover and cover_type != Cov.NONE else "open"))
		world.stat("t%d_hitwhile_%s%s_%s" % [team, st, ("_" + task) if task != "" else "", Post.keys()[posture]])
	if hp <= 0.0 and world.settings.get("debug", false):
		var who := "unknown"
		if src is Vehicle:
			who = src.vkind
		elif src is Soldier:
			who = src.utype + ("@" + src.mounted.skind if src.mounted else "")
		world.stat("t%d_hit_by_%s_%s" % [team, who, kind])
	if hp <= 0.0 and src is Soldier and src.squad and src.team != team and life == Life.ALIVE:
		src.squad.morale = minf(100.0, src.squad.morale + 3.0)  # winning the firefight
		Veterancy.gain(src.squad, Veterancy.XP_DOWN)
		src.on_kill()
	if life == Life.ALIVE and amount > 0.0:
		strain = minf(1.0, strain + 0.12)  # being hit stays with a man
		_fought = true
	if hp <= 0.0:
		if life == Life.SURRENDER or life == Life.CAPTIVE or is_bearer() and world.rng.randf() < 0.3:
			_die()
			return
		var over := -hp
		var p_die := 0.14 + over / 150.0 + (0.25 if kind == "explosion" else 0.0)
		if times_downed >= 3:
			p_die = 1.0
		if world.rng.randf() < p_die:
			_die()
		else:
			_go_down()
	elif world.rng.randf() < 0.3:
		say(line(Personality.HIT, Barks.HIT))


func _go_down() -> void:
	_hit_kind = ""
	life = Life.DOWNED
	act = Act.IDLE
	hp = 0.0
	bleed_max = [50.0, 38.0, 26.0, 16.0][mini(times_downed, 3)]
	bleed = bleed_max
	posture = Post.PRONE
	peek_up = false
	blind = false
	_release_all()
	stop_moving()
	scream_t = 0.4
	pistol_t = 2.5
	crawl_t = 1.5
	downed_t = world.time
	world.stat("downed")
	if world.battle:
		world.battle.soldier_down(self)
	stretcher_claimed = false
	rescue_claimed = null
	if squad:
		squad.on_member_down(self)


func _die() -> void:
	if life == Life.DEAD:
		return
	_death_velocity = motion_velocity
	if world.battle:
		world.battle.soldier_died(self)
	life = Life.DEAD
	act = Act.IDLE
	hp = 0.0
	dead_t = world.time
	loot = 0
	world.stat("killed")
	if not wdef.is_empty() and int(wdef.ammo) < 9000:
		loot = maxi(30, total_ammo())
	mag = 0
	reserve = 0
	dragged_by = null
	rescue_claimed = null
	_release_all()
	stop_moving()
	if squad:
		squad.on_member_down(self)
	# once this tick's blast (if any) has thrown him: send how he goes down
	call_deferred("_death_fx")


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
	world.fx_event([Fx.DIE, eid, imp, kind, Vector3.ZERO if flinging else _death_velocity])


func _release_all() -> void:
	if task == SoldierTask.RESCUE and task_ent is Soldier:
		if task_ent.dragged_by == self:
			task_ent.dragged_by = null
		if task_ent.rescue_claimed == self:
			task_ent.rescue_claimed = null
	if task == SoldierTask.STRETCHER and task_ent is Soldier:
		task_ent.carried_by.erase(self)
	if mounted:
		if perch >= 0:
			Vantage.leave(mounted, self)
			perch = -1
		mounted = null
		gun_override = {}
		base_y = 0.0
	if _down != null:
		_down = null
		base_y = 0.0
	if drone_ctrl and not drone_ctrl.gone:
		drone_ctrl.lose_control()
	drone_ctrl = null
	if task == SoldierTask.BREACH and squad and squad.breach_by == self:
		squad.breach_by = null
	_queued_throw = {}
	task = ""
	task_ent = null
	task_ent2 = null
	backwards = false
	act_t = 0.0
	act_kind = ""


func revive(full := false) -> void:
	times_downed += 1
	world.stat("revived")
	if world.battle:
		world.battle.revived(self)
	life = Life.ALIVE
	var mult: float = [1.0, 0.8, 0.62, 0.45, 0.35][mini(times_downed, 4)]
	max_hp = base_hp * mult
	hp = max_hp * (1.0 if full else 0.85)
	act = Act.IDLE
	posture = Post.CROUCH
	suppression = 25.0
	dragged_by = null
	rescue_claimed = null
	carried_by.clear()
	stretcher_claimed = false
	at_cover = false
	next_cover_eval = 0.0
	if position.y < world.ground_y(position):
		position.y = world.ground_y(position)
	if wdef.is_empty() and Defs.WEAPONS.has(udef.weapon):
		wdef = Defs.WEAPONS[udef.weapon]
		mag = int(wdef.mag)
		reserve = 0
	world.push_props(self, {"max_hp": max_hp})
	say(line(Personality.HEALED, Barks.HEALED), true)


func fling_from(c: Vector3, power: float) -> void:
	if life == Life.HIDDEN or power <= 0.8 or not carried_by.is_empty() or flinging or chute >= 0.0:
		return
	var d := Defs.flat(position - c)
	var dir := d.normalized() if d.length() > 0.05 else Defs.dir_of(world.rng.randf() * TAU)
	fling_v = dir * power + Vector3.UP * (2.5 + power * 0.45)
	world.stat("flung")
	flinging = true
	act = Act.FLUNG
	if dragged_by:
		dragged_by = null
	if life == Life.ALIVE:
		_release_all()
	stop_moving()


func _fling_tick(dt: float) -> void:
	act = Act.FLUNG
	var np := position + fling_v * dt
	if (world.water and world.water.too_deep(np)) or (not world.nav.can_step(position, np) and np.y < world.ground_y(np) + 1.5):
		fling_v.x = -fling_v.x * 0.2
		fling_v.z = -fling_v.z * 0.2
		np = position + Vector3(0, fling_v.y * dt, 0)
	position = np
	fling_v.y -= 20.0 * dt
	if position.y <= world.ground_y(position) and fling_v.y < 0.0:
		position.y = world.ground_y(position)
		flinging = false
		act = Act.IDLE
		if life == Life.ALIVE:
			dazed_t = world.rng.randf_range(2.5, 5.0)
			world.stat("dazed")
			posture = Post.STAND
			task_t = 0.0
			if world.rng.randf() < 0.5:
				say(_pick(Barks.DAZED), true)


func flinch_from(_c: Vector3, dist: float, max_r: float) -> void:
	if life != Life.ALIVE or flinging or dazed_t > 0.0:
		return
	suppression = minf(100.0, suppression + 45.0 * (1.0 - dist / max_r))
	if dist < max_r * 0.75 and act_t <= 0.0 and dive_t <= 0.0 and task != SoldierTask.STRETCHER and not (task == SoldierTask.RESCUE and task_phase >= 1):
		flinch_t = 0.5
		act = Act.FLINCH


func _dazed_tick(dt: float) -> void:
	dazed_t -= dt
	act = Act.DAZED
	posture = Post.STAND
	task_t -= dt
	if task_t <= 0.0:
		task_t = world.rng.randf_range(0.6, 1.3)
		dive_dir = Defs.dir_of(world.rng.randf() * TAU)
	var np := position + dive_dir * 0.8 * dt
	if world.nav.can_step(position, np) and (not world.in_trench(position) or world.in_trench(np)):
		position = np
	_face(dive_dir, dt, 2.0)
	if dazed_t <= 0.0:
		act = Act.IDLE
		at_cover = false
		next_cover_eval = 0.0


func surrender() -> void:
	if life != Life.ALIVE:
		return
	_release_all()
	life = Life.SURRENDER
	world.stat("surrender")
	act = Act.HANDSUP
	posture = Post.STAND
	stop_moving()
	world.fx_event([Fx.RIFLE_DROP, position + Vector3(0, 1.2, 0), Defs.dir_of(rotation.y + PI * 0.5)])
	say(line(Personality.SURRENDER, Barks.SURRENDER), true)
	if squad:
		squad.remove(self)
	wdef = {}
	mag = 0
	reserve = 0
	world.send_msg(team, "alert", "%s has surrendered at %s." % [sname, Defs.grid_ref(position)], position)
	world.send_msg(1 - team, "info", "An enemy soldier is surrendering at %s." % Defs.grid_ref(position), position)


# --- downed / dead / captive / hidden -------------------------------------------------------

func _downed(dt: float) -> void:
	var rate := 1.0
	if dragged_by or not carried_by.is_empty():
		rate = 0.35
	if world.rules.has_upgrade(team, "medicine"):
		rate *= 0.67
	var aided := aid_by != null and is_instance_valid(aid_by) and not aid_by.gone
	if aided and aid_by.task != SoldierTask.AID:
		rate *= 0.3  # patched up by the other side's medic
	bleed -= dt * rate
	if bleed <= 0.0:
		_die()
		return
	if dragged_by and (dragged_by.gone or dragged_by.life != Life.ALIVE or dragged_by.task != SoldierTask.RESCUE):
		dragged_by = null
	if not carried_by.is_empty():
		var ok := false
		for b in carried_by:
			if is_instance_valid(b) and not b.gone and b.life == Life.ALIVE:
				ok = true
		if not ok:
			carried_by.clear()
	scream_t -= dt
	if scream_t <= 0.0:
		scream_t = world.rng.randf_range(4.0, 8.0)
		say(line(Personality.DOWNED, Barks.DOWNED), true)
	if not carried_by.is_empty():
		act = Act.CARRIED
		return
	pistol_t -= dt
	if pistol_t <= 0.0:
		pistol_t = world.rng.randf_range(0.9, 1.7)
		if not aided:  # an enemy medic's hands on him: he's done fighting
			_pistol_fire()
	if dragged_by:
		act = Act.DRAGGED
		return
	position.y = lerpf(position.y, _ground(), 1.0 - exp(-dt * 8.0))
	if goal_kind == MoveGoal.CRAWL and is_moving():
		act = Act.CRAWL
		_move_tick(dt, 0.55)
		return
	act = Act.PISTOL if world.time - last_shot_t < 0.6 else Act.IDLE
	crawl_t -= dt
	if crawl_t <= 0.0:
		crawl_t = 3.0
		if bleed > bleed_max * 0.5:
			var threats := _threats()
			if world.combat.prot_at(position, threats, 0.3) < 0.99:
				var res: Dictionary = world.combat.find_cover(self, position, 8.0, threats, true)
				if not res.is_empty() and Defs.flat(res.pos - position).length() > 0.8:
					go_to(res.pos, "crawl", 0)
					world.stat("crawl_to_cover")


func _pistol_fire() -> void:
	var eye := position + Vector3(0, 0.45, 0)
	var best: Entity = null
	var bd := 22.0
	for e in world.soldiers_near(position, 22.0):
		if e.team == team or e.team < 0 or e.life != Life.ALIVE:
			continue
		var d := Defs.flat(e.position - position).length()
		if d < bd and world.combat.can_see_from(eye, e, []):
			bd = d
			best = e
	if best == null:
		return
	if dragged_by == null:
		_face_now(Defs.flat(best.position - position))
	world.stat("pistol_while_down")
	last_shot_t = world.time
	world.combat.fire_bullet(self, eye + Defs.flat(best.position - position).normalized() * 0.4, _aim_point(best), best, PISTOL, 0.75)


func _dead(_dt: float) -> void:
	position.y = lerpf(position.y, _ground(), 0.2) if carried_by.is_empty() else position.y
	if not carried_by.is_empty():
		act = Act.CARRIED
		var ok := false
		for b in carried_by:
			if is_instance_valid(b) and not b.gone and b.life == Life.ALIVE:
				ok = true
		if not ok:
			carried_by.clear()
			act = Act.IDLE
		return
	act = Act.IDLE
	if world.time - dead_t > DEAD_LIFE and not stretcher_claimed:
		world.despawn(self)


func _captive(dt: float) -> void:
	act = Act.HANDSUP
	posture = Post.STAND
	if life == Life.CAPTIVE and is_moving():
		_move_tick(dt, 1.7)


# --- fast-roping (see Vehicle._rope_work) ------------------------------------------------

var roped: Vehicle = null  # the helicopter whose rope he's sliding down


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
	life = Life.HIDDEN
	hidden_reason = reason
	hidden_t = t
	hidden_in = where
	stop_moving()
	carried_by.clear()
	dragged_by = null
	if where:
		position = where.position


func unhide(p: Vector3) -> void:
	life = Life.ALIVE
	hidden_reason = ""
	hidden_in = null
	position = world.nav.nearest_walkable(p)
	position.y = world.ground_y(position)
	act = Act.IDLE
	at_cover = false
	next_cover_eval = 0.0
	hold_pos = position


func _hidden(dt: float) -> void:
	if hidden_reason == "vehicle":
		if riding != null and is_instance_valid(riding) and not riding.gone:
			position = riding.position
			return
		# the vehicle's gone: bail out wherever it was
		riding = null
		unhide(position)
		return
	if hidden_reason == "dugout":
		# below until the squad stands to, or the stairs come in
		var st := hidden_in
		if st == null or not is_instance_valid(st) or not TrenchNet.has_dugout(st) or squad == null or squad.drill != SquadDrill.DUGOUT:
			leave_dugout()
		return
	hidden_t -= dt
	if hidden_t > 0.0:
		return
	match hidden_reason:
		"tent":
			_leave_tent()
		"tunnel_travel":
			if hidden_in and is_instance_valid(hidden_in):
				hidden_in.inside.erase(self)
			unhide(task_pos)
		"interrogation", "held":
			world.rules.prisoner_done(self)
		_:
			hidden_t = 9999.0


func enter_tent(tent: Structure) -> void:
	tent_dead = life == Life.DEAD
	world.stat("into_tent")
	if squad:
		squad.remove(self)
	hide_in("tent", 35.0 if tent_dead else 20.0, tent)


func _leave_tent() -> void:
	var tent := hidden_in
	world.stat("out_of_tent")
	life = Life.ALIVE
	revive(true)
	var p: Vector3 = tent.exit_pos() if tent and not tent.gone else position
	unhide(p)
	var f: Structure = world.rules.nearest_fob(team, position)
	task = SoldierTask.LIMP
	go_to(f.position + Vector3(world.rng.randf_range(-5, 5), 0, world.rng.randf_range(-5, 5)) if f else position, "task", 0)
	world.send_msg(team, "info", "%s is patched up and limping back to base." % sname)


func _limp_tick(dt: float) -> void:
	posture = Post.STAND
	if _move_tick(dt, 1.3):
		act = Act.LIMP
		return
	act = Act.IDLE
	task = ""
	world.rules.rejoin_squad(self)


# --- squad tasks -----------------------------------------------------------------------------

func start_rescue(w: Soldier) -> void:
	_clear_task()
	task = SoldierTask.RESCUE
	task_ent = w
	task_phase = 0
	w.rescue_claimed = self
	posture = Post.STAND
	go_to(w.position, "task", 2)
	world.stat("rescue")


func _rescue_tick(dt: float) -> void:
	var w := task_ent as Soldier
	if w == null or w.gone or w.life != Life.DOWNED or (w.dragged_by != null and w.dragged_by != self) or not w.carried_by.is_empty():
		_end_rescue()
		return
	match task_phase:
		0:
			posture = Post.STAND
			if Defs.flat(w.position - position).length() < 1.2:
				task_phase = 1
				w.dragged_by = self
				task_pos = _safe_spot(w)
				world.stat("drag")
				go_to(task_pos, "task", 0)
				if path.is_empty():
					task_phase = 2
					task_t = heal_time()
				say(line(Personality.RESCUE, Barks.RESCUE), true)
				return
			if not is_moving() or w.position.distance_to(goal) > 1.5:
				go_to(w.position, "task", 2)
			_move_tick(dt, 4.8)
			act = Act.RUN
		1:
			backwards = true
			posture = Post.STAND
			var moved := _move_tick(dt, 1.15)
			var f := -_last_dir
			_face(f, dt, 12.0)
			w.position = position + Defs.dir_of(rotation.y) * 1.05
			w.position.y = world.ground_y(w.position)
			w.rotation.y = rotation.y
			act = Act.DRAG
			if not moved:
				task_phase = 2
				task_t = heal_time()
				backwards = false
		2:
			act = Act.HEAL
			posture = Post.CROUCH
			w.dragged_by = null
			_face(Defs.flat(w.position - position), dt, 8.0)
			task_t -= dt
			if task_t <= 0.0:
				w.revive()
				world.stat("patched_up")
				_end_rescue()


func heal_time() -> float:
	var t := 8.0 / float(udef.get("heal", 1.0))
	if world.rules.has_upgrade(team, "medicine"):
		t *= 0.67
	return t


func _end_rescue() -> void:
	var w := task_ent as Soldier
	if w:
		if w.dragged_by == self:
			w.dragged_by = null
		if w.rescue_claimed == self:
			w.rescue_claimed = null
	task = ""
	task_ent = null
	backwards = false
	at_cover = false
	next_cover_eval = 0.0


func _safe_spot(w: Soldier) -> Vector3:
	var threats := _threats()
	var away := -_threat_dir(threats)
	var anchor := w.position + away * 11.0
	if squad and squad.members.size() > 0:
		var c := squad.order_pos
		if Defs.flat(c - w.position).length() < 22.0 and Defs.flat(c - w.position).dot(away) > 0.0:
			anchor = c
	anchor = world.nav.nearest_walkable(anchor)
	var res: Dictionary = world.combat.find_cover(self, anchor, 8.0, threats, true)
	if not res.is_empty():
		return res.pos
	return anchor


func start_escort(w: Soldier, rescuer: Soldier) -> void:
	_clear_task()
	task = SoldierTask.ESCORT
	world.stat("escort")
	task_ent = w
	task_ent2 = rescuer


func _escort_tick(dt: float) -> void:
	var r := task_ent2 as Soldier
	var w := task_ent as Soldier
	if r == null or r.gone or r.life != Life.ALIVE or r.task != SoldierTask.RESCUE or r.task_phase == 2 or w == null or w.gone:
		task = ""
		backwards = false
		at_cover = false
		next_cover_eval = 0.0
		return
	var thr := _threat_dir(_threats())
	var side := thr.cross(Vector3.UP).normalized()
	if side.dot(Defs.flat(position - r.position)) < 0.0:
		side = -side
	var want := r.position + side * 1.6 + thr * 0.9
	var to := Defs.flat(want - position)
	var spd := 4.4 if to.length() > 3.0 else 1.3
	var np := position + to.normalized() * minf(to.length(), spd * dt)
	if to.length() > 0.2 and world.nav.can_step(position, np):
		position = np
	backwards = to.length() > 0.2 and to.normalized().dot(thr) < 0.0
	_face(thr, dt, 8.0)
	_weapon_tick(dt, false, FireMode.ESCORT)
	if world.time - last_shot_t < 0.35:
		act = Act.SHOOT
	else:
		act = Act.WALK if to.length() > 0.2 else Act.IDLE


func start_heal(w: Soldier) -> void:
	_clear_task()
	task = SoldierTask.HEAL
	task_ent = w
	task_phase = 0
	go_to(w.position, "task", 0)


func _heal_tick(dt: float) -> void:
	var w := task_ent as Soldier
	if w == null or w.gone or w.life != Life.ALIVE or w.hp >= w.max_hp:
		task = ""
		return
	if task_phase == 0:
		if Defs.flat(w.position - position).length() < 1.4:
			task_phase = 1
			task_t = heal_time() * 0.6
			stop_moving()
		else:
			if not is_moving():
				go_to(w.position, "task", 0)
			_move_tick(dt, _speed())
			_choose_act(true)
		return
	act = Act.HEAL
	posture = Post.CROUCH
	_face(Defs.flat(w.position - position), dt, 8.0)
	task_t -= dt
	if task_t <= 0.0:
		w.hp = w.max_hp
		task = ""


func start_build(st: Entity) -> void:
	_clear_task()
	task = SoldierTask.BUILD
	task_ent = st
	task_phase = 0
	task_pos = _work_spot(st)
	if task_pos != Vector3.INF:
		go_to(task_pos, "task", 1)


func _work_spot(st: Entity) -> Vector3:
	if st is Structure and st.skind == StructureKind.TRENCH:
		var orient := Basis(Vector3.UP, st.yaw)
		var count := maxi(1, floori(st.size.x / 1.5))
		var best := Vector3.INF
		var best_dist := INF
		var workers: Array = world.soldiers  # reservations include crews still walking to the site
		for i in count:
			for side: float in [-1.0, 1.0]:
				var p: Vector3 = st.position + orient * Vector3((i + 0.5) * st.size.x / count - st.size.x * 0.5, 0, side * (0.55 if st.trench_depth() >= 0.6 else 1.1))
				if not world.nav.walkable(p):
					continue
				var occupied := false
				for other in workers:
					if other != self and other.task == SoldierTask.BUILD and other.task_ent == st and Defs.flat(other.task_pos - p).length() < 0.9:
						occupied = true
						break
				var distance := Defs.flat(position - p).length_squared()
				if not occupied and distance < best_dist:
					best = p
					best_dist = distance
		return best
	if st is Structure and st.skind == StructureKind.BRIDGE:
		return st.bridge_work_spot(position, world.rng)
	if st is Structure and not st.cover_pts.is_empty():
		var arr := []
		for p in st.cover_pts:
			arr.append([Defs.flat(p - position).length(), p])
		arr.sort_custom(func(a, b) -> bool: return a[0] < b[0])
		var n := mini(5, arr.size())
		return arr[world.rng.randi() % n][1]
	var r: float = st.radius + 0.8 if st is Structure else 2.6
	var d := Defs.flat(position - st.position)
	if d.length() < 0.1:
		d = Vector3.FORWARD
	return world.nav.nearest_walkable(st.position + d.normalized().rotated(Vector3.UP, world.rng.randf_range(-0.8, 0.8)) * r)


func _build_tick(dt: float) -> void:
	var st := task_ent
	var done := not is_instance_valid(st) or st.gone
	if not done:
		if st is Structure:
			done = not st.needs_work()
		elif st is Vehicle:
			done = not st.needs_repair()
	if done:
		task = ""
		if squad:
			squad.on_build_done(st)
		return
	if st is Structure and st.skind == StructureKind.TRENCH and st.trench_depth() >= 0.6 and task_pos != Vector3.INF:
		var local := Basis(Vector3.UP, st.yaw).inverse() * (task_pos - st.position)
		if absf(local.z) > 0.8:
			task_pos = _work_spot(st)
	if task_pos == Vector3.INF:
		task_t -= dt
		if task_t <= 0.0:
			task_t = 1.0
			task_pos = _work_spot(st)
		act = Act.IDLE
		return
	if suppression > 55.0:
		posture = Post.CROUCH
		act = Act.IDLE
		_weapon_tick(dt, false, FireMode.NORMAL)
		return
	if is_moving():
		_move_tick(dt, _speed())
		_choose_act(true)
		return
	if Defs.flat(position - task_pos).length() > (0.55 if st is Structure and st.skind == StructureKind.TRENCH else 1.6):
		go_to(task_pos, "task", 1)
		return
	if _target_valid(target) and Defs.flat(target.position - position).length() < 18.0:
		_weapon_tick(dt, false, FireMode.NORMAL)
		_choose_act(false)
		return
	_settle_y(dt)
	var work_face := Defs.flat(st.position - position)
	if st is Structure and st.skind == StructureKind.TRENCH:
		var axis := Basis(Vector3.UP, st.yaw) * Vector3.RIGHT
		work_face -= axis * work_face.dot(axis)
	_face(work_face, dt, 8.0)
	act = Act.BUILD
	posture = Post.STAND if st is Structure and st.skind == StructureKind.TRENCH else Post.CROUCH
	var rate := float(udef.get("build", 1.0))
	if st is Structure:
		st.add_work(rate * dt)
	elif st is Vehicle:
		st.repair(rate * dt)
	build_snd_t -= dt
	if build_snd_t <= 0.0:
		build_snd_t = world.rng.randf_range(0.5, 0.9)
		world.fx_event([Fx.SOUND, "build", position])


## Out onto a bridge to lay charges under its middle spans (Squad.order_demolish).
func start_demolish(st: Structure) -> void:
	_clear_task()
	task = SoldierTask.DEMOLISH
	task_ent = st
	task_phase = 0
	task_pos = world.nav.nearest_walkable(st.charge_spot(position, world.rng))
	go_to(task_pos, "task", 1)


func _demolish_tick(dt: float) -> void:
	var st := task_ent as Structure
	if st == null or not is_instance_valid(st) or not st.can_demolish() or st.fuse_t >= 0.0 or (st.armed and st.charge_team == team):
		task = ""
		if squad:
			squad.on_charges_set(st)
		return
	if suppression > 55.0:
		posture = Post.CROUCH
		act = Act.IDLE
		_weapon_tick(dt, false, FireMode.NORMAL)
		return
	if is_moving():
		_move_tick(dt, _speed())
		_choose_act(true)
		return
	if Defs.flat(position - task_pos).length() > 1.6:
		go_to(task_pos, "task", 1)
		return
	if _target_valid(target) and Defs.flat(target.position - position).length() < 18.0:
		_weapon_tick(dt, false, FireMode.NORMAL)
		_choose_act(false)
		return
	_settle_y(dt)
	# (kneeling at the rail, lowering the charges onto the pier below)
	_face(Basis(Vector3.UP, st.yaw) * Vector3.RIGHT * signf((Basis(Vector3.UP, st.yaw).inverse() * (position - st.position)).x + 0.001), dt, 8.0)
	act = Act.BUILD
	posture = Post.CROUCH
	if not st.add_charge(float(udef.get("build", 1.0)) * dt, team, squad != null and squad.demolish_hold):
		task = ""
		if squad:
			squad.on_charges_set(st)
		return
	build_snd_t -= dt
	if build_snd_t <= 0.0:
		build_snd_t = world.rng.randf_range(0.6, 1.0)
		world.fx_event([Fx.SOUND, "build", position])


func start_stretcher(cas: Soldier, partner: Soldier, tent: Structure, front: bool) -> void:
	_clear_task()
	task = SoldierTask.STRETCHER
	task_ent = cas
	task_ent2 = partner
	task_phase = 0
	home = tent
	is_front = front
	world.stat("stretcher_job")
	var off := Vector3(1.1 if front else -1.1, 0, 0)
	go_to(cas.position + off, "task", 1)


func _stretcher_valid(cas: Soldier) -> bool:
	if cas == null or cas.gone or cas.life == Life.HIDDEN:
		return false
	if cas.life != Life.DOWNED and cas.life != Life.DEAD:
		return false
	if cas.dragged_by != null:
		return false
	return true


func _stretcher_tick(dt: float) -> void:
	var cas := task_ent as Soldier
	var partner := task_ent2 as Soldier
	var partner_ok := partner != null and not partner.gone and partner.life == Life.ALIVE and partner.task == SoldierTask.STRETCHER and partner.task_ent == cas
	if home == null or home.gone or not _stretcher_valid(cas):
		_end_stretcher(false)
		return
	posture = Post.STAND
	match task_phase:
		0:
			if is_moving():
				_move_tick(dt, 4.4)
				act = Act.RUN
				return
			if Defs.flat(cas.position - position).length() > 1.8:
				go_to(cas.position, "task", 1)
				return
			task_phase = 1
			task_t = 1.4
		1:
			act = Act.PICKUP
			task_t -= dt
			if partner_ok and partner.task_phase == 0 and task_t > -8.0:
				return
			if task_t > 0.0:
				return
			if is_front or not partner_ok:
				task_phase = 2
				cas.carried_by = [self]
				if partner_ok:
					cas.carried_by.append(partner)
					partner.task_phase = 3
				go_to(home.exit_pos(), "task", 0)
				say("Lift on three!" if partner_ok else "I've got him!", true)
		2:
			var solo := not partner_ok
			var moved := _move_tick(dt, 0.95 if solo else 1.9)
			if solo:
				backwards = true
				act = Act.DRAG
				_face(-_last_dir, dt, 10.0)
				cas.position = position + Defs.dir_of(rotation.y) * 1.5 + Vector3(0, -0.55, 0)
				cas.rotation.y = rotation.y
				if cas.carried_by.size() > 1:
					cas.carried_by = [self]
					say("Bearer down! I'll drag him!", true)
			else:
				backwards = false
				act = Act.CARRY
				cas.position = position - _last_dir * 1.15
				cas.position.y = world.ground_y(cas.position)
				cas.rotation.y = Defs.yaw_of(-_last_dir)
			if not moved:
				var c := cas
				_end_stretcher(true)
				if partner_ok:
					partner._end_stretcher(true)
				c.enter_tent(home)
		3:
			if not partner_ok or partner.task_phase != 2:
				task_phase = 2
				cas.carried_by = [self]
				go_to(home.exit_pos(), "task", 0)
				return
			var md := Defs.dir_of(partner.rotation.y)
			var want := partner.position - md * 2.3
			var next := position.lerp(want, 1.0 - exp(-dt * 10.0))
			if world.nav.can_step(position, next):
				position = next
			position.y = world.ground_y(position)
			rotation.y = partner.rotation.y
			act = Act.CARRY


func _end_stretcher(delivered: bool) -> void:
	var cas := task_ent as Soldier
	if cas and not cas.gone:
		cas.carried_by.erase(self)
		if cas.carried_by.is_empty() and not delivered:
			cas.stretcher_claimed = false
			cas.position.y = world.ground_y(cas.position)
	task = ""
	task_ent = null
	task_ent2 = null
	backwards = false
	if home and not home.gone:
		go_to(home.exit_pos() + Vector3(world.rng.randf_range(-2, 2), 0, world.rng.randf_range(-2, 2)), "slot", 0)


func start_captor(p: Soldier) -> void:
	_clear_task()
	task = SoldierTask.CAPTOR
	world.stat("captor")
	task_ent = p
	task_phase = 0
	go_to(p.position, "task", 1)


func _captor_tick(dt: float) -> void:
	var p := task_ent as Soldier
	if p == null or p.gone or (p.life != Life.SURRENDER and p.life != Life.CAPTIVE) or p.captor != self:
		_return_to_hold()
		return
	posture = Post.STAND
	match task_phase:
		0:
			if Defs.flat(p.position - position).length() < 2.6:
				task_phase = 1
				world.rules.take_prisoner(p, self)
				say(_pick(Barks.ESCORT), true)
				return
			if not is_moving():
				go_to(p.position, "task", 1)
			_move_tick(dt, 4.0)
			act = Act.RUN
		1:
			var d := Defs.flat(p.position - position)
			if d.length() > 2.3:
				var np := position + d.normalized() * minf(d.length() - 2.0, 1.9 * dt)
				if world.nav.can_step(position, np):
					position = np
				else:
					var next := position.lerp(p.position, 0.02)
					if world.nav.can_step(position, next):
						position = next
				act = Act.WALK
			else:
				act = Act.SHOOT if world.rng.randf() < 0.0 else Act.IDLE
			_face(d, dt, 8.0)


func start_man(st: Structure) -> void:
	_clear_task()
	task = SoldierTask.MAN
	world.stat("manned")
	task_ent = st
	mounted = st
	task_phase = 0
	if Vantage.is_vantage(st):
		# up a tower: a place of his own up there, then to the foot of the way up
		task_t = 0.0
		perch = Vantage.free_spot(st, team)
		if perch < 0:
			release_mount()
			return
		Vantage.claim(st, self, perch)
		go_to(Vantage.foot(st), "task", 1)
		return
	go_to(st.ladder_pos(0.0) if st.skind == StructureKind.WATCHTOWER else Vector3(st.mount_pos().x, 0, st.mount_pos().z), "task", 1)


func release_mount(fall := false) -> void:
	_pit_aim = Vector3.INF
	_mount_target = null
	_mount_scan_t = 0.0
	var st := mounted
	mounted = null
	gun_override = {}
	var tower := st != null and st.skind in Vantage.KINDS
	if tower:
		Vantage.leave(st, self)
		if not fall and not st.gone and life == Life.ALIVE and perch >= 0 and task_phase >= 1 and base_y > 0.4:
			# he comes down the way he went up, as long as that took (_descend_tick)
			_down = st
			_down_i = perch
			_down_t = (Vantage.climb_time(st) if task_phase == 2 else task_t) / Vantage.DOWN_FASTER
		elif base_y > 0.0:
			position = world.nav.nearest_walkable(Vantage.foot(st))
			base_y = 0.0
		perch = -1
	elif base_y > 0.0 and st:
		position = world.nav.nearest_walkable(st.position + Vector3(2.0, 0, 0))
	if _down == null:
		base_y = 0.0
		position.y = world.ground_y(position)
	task = ""
	task_ent = null
	at_cover = false
	cover_type = Cov.NONE
	_clear_cover()
	next_cover_eval = 0.0


func _man_tick(dt: float) -> void:
	var st := task_ent as Structure
	if st == null or st.gone or not st.built:
		release_mount()
		return
	if perch >= 0:
		_perch_tick(dt, st)
		return
	if st.skind == StructureKind.WATCHTOWER and task_phase < 2: posture = Post.STAND
	match task_phase:
		0:
			if is_moving():
				_move_tick(dt, _speed())
				_choose_act(true)
				return
			if st.skind == StructureKind.WATCHTOWER:
				task_phase = 1
				task_t = LADDER_SECONDS + LADDER_EXIT_SECONDS
				position = st.ladder_pos(0.0)
				rotation.y = st.yaw
			else:
				task_phase = 2
				position = st.mount_pos()
				gun_override = st.mount_weapon()
				match st.skind:
					StructureKind.MORTAR_PIT:
						say("On the mortar!", true)
					StructureKind.AT_POST:
						say("AT post manned!", true)
					_:
						say("Manning the gun!", true)
		1:
			task_t -= dt
			var elapsed := LADDER_SECONDS + LADDER_EXIT_SECONDS - task_t
			act = Act.CLIMB if elapsed < LADDER_SECONDS + LADDER_TRANSFER_SECONDS else Act.WALK
			position = st.ladder_pos(elapsed / LADDER_SECONDS)
			if elapsed >= LADDER_SECONDS:
				var exit_time := elapsed - LADDER_SECONDS
				var landing := st.position + Basis(Vector3.UP, st.yaw) * Vector3(0, 4.25, 1.0)
				if exit_time < LADDER_TRANSFER_SECONDS:
					position = position.lerp(landing, smoothstep(0.0, LADDER_TRANSFER_SECONDS, exit_time))
				else:
					position = landing.lerp(st.mount_pos(), clampf((exit_time - LADDER_TRANSFER_SECONDS) / (LADDER_EXIT_SECONDS - LADDER_TRANSFER_SECONDS), 0.0, 1.0))
			if task_t <= 0.0:
				task_phase = 2
				base_y = 4.25
				position = st.mount_pos()
	if task_phase != 2:
		return
	position = st.mount_pos()
	match st.skind:
		StructureKind.MORTAR_PIT:
			_mortar_pit_tick(dt, st)
			return
		StructureKind.AT_POST:
			_at_post_tick(dt, st)
			return
		StructureKind.MG_NEST, StructureKind.HMG_NEST:
			at_cover = true
			cover_type = Cov.LOW
			cover_threat = _threat_dir(_threats())
			_weapon_tick(dt, false, FireMode.CREW)
			_choose_act(false)
			return
	at_cover = true
	cover_type = Cov.LOW
	cover_threat = _threat_dir(_threats())
	_weapon_tick(dt, false, FireMode.NORMAL)
	_choose_act(false)


## Up a tower (Vantage): to the foot of its stairs or its ladder, up it, and
## out to his place at the parapet, where he keeps watch over the country and
## fights from behind it as from a wall.
func _perch_tick(dt: float, st: Structure) -> void:
	match task_phase:
		0:
			task_t += dt
			if is_moving():
				_move_tick(dt, _speed())
				_choose_act(true)
				return
			var foot := Vantage.foot(st)
			if Defs.flat(foot - position).length() > 2.5:
				if task_t > 45.0:
					world.stat("vantage_no_way")
					release_mount()
					return
				go_to(foot, "task", 1)
				return
			task_phase = 1
			task_t = 0.0
			say(_pick(Barks.GOING_UP[1 if team == 1 else 0]), true)
		1:
			task_t += dt
			var k := minf(task_t / Vantage.climb_time(st), 1.0)
			_climb_pose(st, k, perch)
			if k >= 1.0:
				task_phase = 2
				world.stat("vantage_up")
				say(_pick(Barks.UP_TOP[1 if team == 1 else 0]), true)
	if task_phase != 2:
		return
	position = Vantage.spot(st, perch)
	base_y = position.y - world.ground_y(position)
	at_cover = true
	cover_type = Cov.LOW
	cover_threat = _threat_dir(_threats())
	if not _target_valid(target):
		_face(Vantage.facing(st, perch), dt, 3.0)
	_weapon_tick(dt, false, FireMode.NORMAL)
	_choose_act(false)


## On the way up or down a tower (Vantage), `k` of the way up: up the ladder
## facing into it, or the stairs inside.
func _climb_pose(st: Structure, k: float, i: int) -> void:
	posture = Post.STAND
	position = Vantage.climb_point(st, k, i)
	base_y = position.y - world.ground_y(position)
	var on_ladder := Vantage.ladder(st) and k < 0.88
	act = Act.CLIMB if on_ladder else Act.WALK
	if on_ladder:
		var into := Defs.flat(st.position - position)
		if into.length_squared() > 0.01:
			rotation.y = Defs.yaw_of(into)


## Coming down a tower after being given something else to do (release_mount):
## true while he's still on the way down, his orders waiting.
func _descend_tick(dt: float) -> bool:
	if _down == null:
		return false
	var st := _down
	if not is_instance_valid(st) or st.gone or life != Life.ALIVE:
		_down = null
		base_y = 0.0
		position = world.nav.nearest_walkable(position)
		position.y = world.ground_y(position)
		return false
	_down_t -= dt
	var T := Vantage.climb_time(st) / Vantage.DOWN_FASTER
	if _down_t > 0.0:
		_climb_pose(st, _down_t / T, _down_i)
		return true
	_down = null
	base_y = 0.0
	position = world.nav.nearest_walkable(Vantage.foot(st))
	position.y = world.ground_y(position)
	world.stat("vantage_down")
	if is_moving():
		# (the way to where he's going was worked out from up top)
		if Defs.flat(goal - position).length() > 1.0:
			go_to(goal, goal_kind, move_mode)
	return false


func _mortar_pit_tick(dt: float, st: Structure) -> void:
	posture = Post.CROUCH
	act = Act.LAUNCH if world.time - last_shot_t < 0.7 else Act.IDLE
	if world.time < mortar_cd:
		return
	if _pit_aim == Vector3.INF:
		_pit_kind = "he"
		_pit_delay = 2.2 if not st.fire_queue.is_empty() else 5.0
		if not st.fire_queue.is_empty():
			var fm: Array = st.fire_queue.pop_front()
			_pit_aim = fm[0]
			_pit_kind = fm[1]
		else:
			_pit_aim = world.rules.mortar_target(team, st.position, 30.0, 160.0)
		if _pit_aim == Vector3.INF:
			mortar_cd = world.time + 2.0
			_face(st.front_dir(), dt, 3.0)
			return
	var dir := Defs.flat(_pit_aim - position)
	_face(dir, dt)
	if absf(wrapf(Defs.yaw_of(dir) - rotation.y, -PI, PI)) > 0.035:
		return
	# (the second star shell waits till the first is well alight: one burns as the next comes)
	mortar_cd = world.time + (ILLUM_GAP if _pit_kind == "illum" and _next_illum(st.fire_queue) else _pit_delay)
	last_shot_t = world.time
	world.combat.fire_mortar(self, st.position + Vector3(0, 1.0, 0), _pit_aim, _pit_kind)
	_pit_aim = Vector3.INF


func _at_post_tick(dt: float, st: Structure) -> void:
	posture = Post.CROUCH
	act = Act.LAUNCH if world.time - last_shot_t < 1.0 else Act.IDLE
	var eye := st.position + Vector3(0, 1.3, 0)
	_mount_scan_t -= dt
	if _mount_scan_t <= 0.0:
		_mount_scan_t = 0.7
		_mount_target = null
		var bd := 130.0
		for v in world.vehicles:
			if v.team == team or v.team < 0 or not v.visible_to_team(team):
				continue
			var d: float = Defs.flat(v.position - st.position).length()
			if d > bd or not world.combat.can_see_from(eye, v, []):
				continue
			bd = d
			_mount_target = v
	if not is_instance_valid(_mount_target) or _mount_target.gone:
		return
	var dir := Defs.flat(_mount_target.position - st.position).normalized()
	_face(dir, dt)
	if world.time < rocket_cd or absf(wrapf(Defs.yaw_of(dir) - rotation.y, -PI, PI)) > 0.035:
		return
	if not world.combat.can_see_from(eye, _mount_target, []):
		return
	rocket_cd = world.time + 7.0
	last_shot_t = world.time
	world.combat.fire_at(self, eye + dir * 0.9, _mount_target, team == Defs.ARMY)
	say("Missile away!" if team == Defs.ARMY else "Recoilless, fire!")


## Seconds between one star shell of a fire mission and the next: the next
## goes up as the first is half burnt, so the ground stays lit.
const ILLUM_GAP := 18.0


static func _next_illum(queue: Array) -> bool:
	return not queue.is_empty() and String(queue[0][1]) == "illum"


## Mobile mortar teams: fire missions first, otherwise shell spotted enemies.
func _try_mortar() -> bool:
	if mortar_rounds <= 0 or world.time < mortar_cd or is_moving() or squad == null:
		return false
	var tp := Vector3.INF
	var kind := "he"
	if not squad.fire_queue.is_empty():
		var fm: Array = squad.fire_queue.pop_front()
		tp = fm[0]
		kind = fm[1]
		var d := Defs.flat(tp - position).length()
		if d < 25.0 or d > 140.0:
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
	mortar_cd = world.time + (ILLUM_GAP if kind == "illum" and _next_illum(squad.fire_queue) else 3.5)
	_begin_action("mortar", 1.0, {"pos": tp, "kind": kind})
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
		suppression = minf(100.0, suppression + 20.0)
		if d < 4.5 and not dive_only:
			_dive_from(g.target)
			return true
		hit_dirt_t = 2.5
	return false


func cmd_garrison(st: Structure) -> void:
	if not can_take_orders():
		return
	cmd_move(st.position, 1, st.front_dir())
	leash = 2.6


## Go and climb into a friendly vehicle.
func order_board(v: Vehicle) -> void:
	if not can_take_orders():
		return
	_clear_task()
	task = SoldierTask.BOARD
	task_ent = v
	go_to(v.position, "task", 1)


func _board_tick(dt: float) -> void:
	var v := task_ent as Vehicle
	if v == null or v.gone or v.seats_free() <= 0 or (v.is_heli() and v.position.y - world.ground_y(v.position) > 1.0):
		task = ""
		return
	var d := Defs.flat(v.position - position).length()
	var boat := v.is_boat()
	if d < 3.6 or (boat and (d < 8.0 or (d < 18.0 and not is_moving()))):
		task = ""
		v.board(self)
		return
	var moving := _move_tick(dt, _speed())
	if boat and not moving and Defs.flat(v.position - position).length() < 18.0:
		# waded out as far as he can: hauled over the side
		task = ""
		v.board(self)
		return
	if not moving or Defs.flat(goal - v.position).length() > 3.0:
		go_to(v.position, "task", 1)
	_choose_act(true)


func order_tunnel(st: Structure) -> void:
	if not can_take_orders():
		return
	_clear_task()
	task = SoldierTask.TUNNEL
	task_ent = st
	go_to(st.position, "task", 1)


func _tunnel_tick(dt: float) -> void:
	var st := task_ent as Structure
	if st == null or st.gone or not st.built:
		task = ""
		return
	if _move_tick(dt, _speed()):
		_choose_act(true)
		return
	if Defs.flat(st.position - position).length() > 2.5:
		go_to(st.position, "task", 1)
		return
	task = ""
	hide_in("tunnel_wait", 9999.0, st)
	world.stat("tunnel_in")
	st.inside.append(self)
	st.net_dirty = true


## Down the dugout stairs while the shells come over (see SquadBrain.shelter).
func order_dugout(st: Structure) -> void:
	if not can_take_orders():
		return
	_clear_task()
	task = SoldierTask.DUGOUT
	task_ent = st
	go_to(TrenchNet.dugout_door(st), "task", 2)


func _dugout_tick(dt: float) -> void:
	var st := task_ent as Structure
	if st == null or not TrenchNet.has_dugout(st) or TrenchNet.dugout_room(st) <= 0 or squad == null or squad.drill != SquadDrill.DUGOUT:
		task = ""
		return
	var door := TrenchNet.dugout_door(st)
	if _move_tick(dt, _speed()):
		_choose_act(true)
		return
	if Defs.flat(door - position).length() > 1.8:
		go_to(door, "task", 2)
		return
	task = ""
	hide_in("dugout", 9999.0, st)
	position = door
	st.inside.append(self)
	st.net_dirty = true
	world.stat("dugout_in")


## Up the stairs and out into the trench. A section brought in on top of the
## dugout buries its entrance: the men dig themselves out, bruised and cut.
func leave_dugout() -> void:
	var st := hidden_in
	var door := position
	var along := Vector3.RIGHT
	var buried := false
	if st != null and is_instance_valid(st):
		st.inside.erase(self)
		st.net_dirty = true
		door = TrenchNet.dugout_door(st)
		along = Basis(Vector3.UP, st.yaw) * Vector3.RIGHT
		buried = st.gone or (st.built and st.trench_depth() < 0.85)
	unhide(door + along * world.rng.randf_range(-1.2, 1.2))
	if buried:
		world.stat("dugout_buried")
		take_damage(world.rng.randf_range(12.0, 35.0), null, Vector3.UP, "explosion")


func _pilot_tick(dt: float) -> void:
	posture = Post.CROUCH
	act = Act.LAUNCH
	if drone_ctrl == null or drone_ctrl.gone or drone_ctrl.dead:
		drone_ctrl = null
		task = ""
		return
	_face(Defs.flat(drone_ctrl.position - position), dt, 4.0)


# --- replication -------------------------------------------------------------------------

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
	b.put_u8(int(suppression))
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
var _body_pos := Vector3.INF
var _body_yaw := 0.0
var body_offset := Transform3D.IDENTITY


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
	body_offset.origin += transform.basis.inverse() * lag
	body_offset.basis = body_offset.basis.rotated(Vector3.UP, angle_difference(yaw, _body_yaw))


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
	var st = mounted if srv else world.entity(doing_ent)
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
	return suppression if srv else supp_net


# --- view ----------------------------------------------------------------------------------

var _corpse_t := 0.0


func _process(dt: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_view_process(dt)
	if world:
		world.vp("soldiers", _t0)


## How much larger a man is drawn this far from the camera (VIEW_GROW).
static func view_grow(distance: float) -> float:
	if view_plain:
		return 1.0
	return 1.0 + (VIEW_GROW - 1.0) * smoothstep(VIEW_GROW_NEAR, VIEW_GROW_FAR, distance)


func _view_process(dt: float, blend := -1.0) -> void:
	if not world.has_view:
		return
	# a body that has come to rest only needs a look now and then
	if model and life == Life.DEAD and model._baked and is_static():
		_corpse_t -= dt
		if _corpse_t > 0.0:
			return
		_corpse_t = 0.4
	if not srv:
		if blend < 0.0:
			blend = 1.0 - exp(-dt * 14.0)
		if absf(net_pos.y - position.y) > 0.01 or position.distance_to(net_pos) > 0.01:
			net_smooth(dt, blend)
		else:
			var facing := rotation
			facing.y = lerp_angle(facing.y, net_yaw, blend)
			if facing != rotation:
				rotation = facing
	if act == Act.CHUTE and not is_instance_valid(_canopy):
		_canopy = Paradrop.Canopy.make(self)
	var v := life != Life.HIDDEN and seen_by_local()
	if v != _vis:
		visible = v
		_vis = v
	if not v:
		_body_pos = Vector3.INF
		view_lod = false
		_last_view_pos = position
		return
	_update_body(dt)
	var view_camera := get_viewport().get_camera_3d()
	if view_camera != null and world.soldier_view and debug_pose.is_empty():
		var distance := view_camera.global_position.distance_to(position)
		view_scale = view_grow(distance)
		view_lod = distance > (80.0 if view_lod else 90.0) or not view_camera.is_position_in_frustum(position + Vector3(0, 1.0, 0))
		if not view_lod and model == null and not world.soldier_view.acquire_detail_slot():
			view_lod = true  # keep the shared model visible while detail warms up
	else:
		view_lod = false
		view_scale = 1.0
	if view_scale != 1.0:
		body_offset = body_offset.scaled_local(Vector3.ONE * view_scale)
	if view_lod:
		if model:
			model.visible = false
		# The distant figure strides when he actually moves (firing on the move
		# included) and stands when he stops, whatever he is doing meanwhile.
		var lod_pos := _body_pos if _body_pos.is_finite() else position
		if dt > 0.0:
			_view_speed = lerpf(_view_speed, Defs.flat(lod_pos - _last_view_pos).length() / dt, 1.0 - exp(-dt * 8.0))
		_last_view_pos = lod_pos
		return
	if model == null:
		var lt := Time.get_ticks_usec()
		model = SoldierModel.new()
		add_child(model)
		model.build(utype, team, eid * 31 + 7)
		if World.load_prof:
			World.lacc("models: soldiers (full)", lt)
	model.visible = not hide_model
	# off-screen men are posed a few times a second, distant ones every other
	# or third frame, close ones every frame
	_pose_dt += dt
	var station := crew_mount(true) if life == Life.ALIVE else null
	var at_pit := station != null and station.skind == StructureKind.MORTAR_PIT
	var cm := station if not at_pit else null
	if view_camera != null and cm == null:
		var every := 1
		var cd := view_camera.global_position.distance_to(position)
		if not view_camera.is_position_in_frustum(position + Vector3(0, 1.0, 0)):
			every = 6
		else:
			every = 3 if cd > 90.0 else (2 if cd > 50.0 else 1)
		_pose_skip += 1
		# Beyond arm's length he also waits while the frame's posing time is
		# spent (SoldierViewBatch.may_pose): his time adds up, and his next pose
		# catches it up. A slower computer poses the middle distance less often
		# rather than every frame taking longer.
		if _pose_skip < every or (cd > 25.0 and world.soldier_view != null and not world.soldier_view.may_pose()):
			if station == null and not model.crew:
				var offset := body_offset
				offset.origin.y += _view_vault_lift
				if not model.transform.is_equal_approx(offset):
					model.transform = offset
			return
	_pose_skip = 0
	var pdt := _pose_dt
	_pose_dt = 0.0
	# He is posed at his own size (his feet planted, his hands on his rifle:
	# the rigs work in the world's metres, and can't take a scale), and drawn
	# at view_scale once posed.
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
	var on_gun := false
	if cm != null:
		cm.crew_aim(rotation.y, (flags & F_SHOOTING) != 0, pdt)
		var gr: Array = cm.crew_grips()
		on_gun = not gr.is_empty() and posture != Post.PRONE and not (cm.variant == 1 and posture == Post.CROUCH)
		if on_gun:
			# he's on the gun: behind its grips wherever it's laid, hands on them
			model.global_transform = cm.crew_stance(position.y)
			model.crew_r = gr[0]
			model.crew_l = gr[1]
	# At the fixed mortar the gunner puts his carried tube down and uses both hands.
	if at_pit:
		model.global_transform = station.global_transform.translated_local(Vector3(0, 0, 0.30))
		model.crew_r = station.to_global(WorksModels.MORTAR_PALM_R)
		model.crew_l = station.to_global(WorksModels.MORTAR_PALM_L)
	if model.tube:
		model.tube.visible = not at_pit
	model.crew = on_gun or at_pit
	if not model.crew and not model.transform.is_equal_approx(frame_offset):
		model.transform = frame_offset
	if model.crew:
		_body_yaw = model.global_rotation.y
	var view_act := Act.IDLE if at_pit and act == Act.LAUNCH else act
	if model.skinned != null:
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
		if _view_vault: view_act = Act.VAULT
	var ladder_target = task_ent if srv else world.entity(doing_ent)
	model.ladder = ladder_target if is_instance_valid(ladder_target) and ladder_target is Structure and ladder_target.skind == StructureKind.WATCHTOWER and view_act == Act.CLIMB else null
	var pose_started := Time.get_ticks_usec()
	model.pose(pdt, life, posture, view_act, _view_speed, back, (flags & F_SHOOTING) != 0)
	if view_scale != 1.0 and not model.crew:
		model.transform = model.transform.scaled_local(Vector3.ONE * view_scale)
	if world.soldier_view != null:
		world.soldier_view.posed(Time.get_ticks_usec() - pose_started)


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
const _LIVES_IN_FIGHT := [Life.ALIVE, Life.DOWNED]
const _TASKS_HANDS_FULL := ["stretcher", "captor"]
const _TASKS_CANT_FLEE := ["smother", "stretcher", "tunnel"]
const _TASKS_NO_ORDERS := ["stretcher", "captor", "limp", "tunnel"]
const _HITS_THAT_HURT := ["bullet", "melee", "explosion"]
const _HITS_CLOSE := ["bullet", "melee"]
const _ACTS_NO_GROUND_SETTLE := [Act.DIVE, Act.FLUNG, Act.VAULT, Act.CLIMB, Act.ROPE]
const _ACTS_STEPPING := [Act.WALK, Act.RUN, Act.VAULT]
const _ACTS_WALKING := [Act.WALK, Act.RUN]
const _DRAIN_BY_MOVE_MODE: Array[float] = [0.0, 0.022, 0.045]
