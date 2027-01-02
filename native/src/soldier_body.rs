use std::cell::RefCell;
use std::collections::HashMap;

use godot::classes::Node3D;
use godot::prelude::*;
use godot::sys;

use crate::ground_view::GroundView;
use crate::sight_lines::Bind;

mod draw;
mod view;

// as Soldier
pub(crate) const LIFE_ALIVE: i32 = 0;
const LIFE_DOWNED: i32 = 1;
pub(crate) const LIFE_DEAD: i32 = 2;
pub(crate) const LIFE_HIDDEN: i32 = 5;
const POST_STAND: i32 = 0;
const POST_CROUCH: i32 = 1;
const POST_PRONE: i32 = 2;
const ACT_IDLE: i32 = 0;
const ACT_WALK: i32 = 1;
const ACT_RUN: i32 = 2;
const ACT_SHOOT: i32 = 3;
const ACT_RELOAD: i32 = 4;
const ACT_DRAG: i32 = 9;
const ACT_CARRY: i32 = 10;
const ACT_CRAWL: i32 = 11;
const ACT_VAULT: i32 = 14;
const ACT_SLIDE: i32 = 16;
const ACT_KICK: i32 = 33;
const ACT_CHUTE: i32 = 37;
const COV_NONE: i32 = 0;
const COV_LOW: i32 = 1;
const COV_LEAN: i32 = 2;
const COV_HIDE: i32 = 3;
const ALERT_EVERY: i32 = 2;
const QUIET_EVERY: i32 = 6;
const ALERT_NEAR: f64 = 30.0;
const SIMULATION_STEP: f64 = 1.0 / 30.0;
/// as Soldier._DRAIN_BY_MOVE_MODE
const DRAIN_BY_MOVE_MODE: [f64; 3] = [0.0, 0.022, 0.045];
/// his work, as Soldier sets it from his task
const WORK_HEAVY: i32 = 1; // rescue, smother: heavy going on the move
const WORK_STRETCHER: i32 = 2; // heavy going, on the move or not
                               // as Soldier.F_*
const F_SUPP: i32 = 1;
const F_PINNED: i32 = 2;
const F_LOWAMMO: i32 = 4;
const F_NOAMMO: i32 = 8;
const F_SHOOTING: i32 = 16;
const F_MEDIC: i32 = 32;
const F_LEADER: i32 = 64;
const F_OVERWALL: i32 = 128;
// as Cover.SUPP_CAP
const SUPP_CAP: [f64; 4] = [100.0, 86.0, 68.0, 62.0];

/// What upkeep_all found for one man: his GDScript tick runs, and his
/// "doing" label is due.
const RUN: u8 = 1;
const DOING_DUE: u8 = 2;

/// own()'s `bits`: at_cover, peek_up, vaulting, proning (backing off or
/// settling into prone), blind, cover_up
const OWN_AT_COVER: i32 = 1;
const OWN_PEEK_UP: i32 = 2;
const OWN_VAULTING: i32 = 4;
const OWN_PRONING: i32 = 8;
const OWN_BLIND: i32 = 16;
const OWN_COVER_UP: i32 = 32;
/// the end of his tick: own() checks his posture against how fast he went
/// (Soldier._posture_sanity)
const OWN_END: i32 = 64;
/// (with OWN_END) a man lying down has had his room to lie down looked at
/// (a physics query, left to his script), his prone_check_t counted down first
const OWN_ROOM_ASKED: i32 = 128;
/// (with OWN_END) what he's doing is worked out here, before his posture is
/// checked (Man::choose_act): on the move or stepping aside, and kicking in
/// the door he's stopped at
const OWN_ACT: i32 = 256;
const OWN_ACT_MOVING: i32 = 512;
const OWN_ACT_KICK: i32 = 1024;
/// carry()'s answer: his posture (POST_*) in the low three bits; he could
/// fire from it; he comes down off the barrier (Soldier.peek_up); he stops
/// firing blind (Soldier.blind); he asked for room to lie down as
/// Soldier._prepare_prone does (its wait between tries runs down)
const CARRY_SHOOT: i32 = 8;
const CARRY_DOWN: i32 = 16;
const CARRY_SIGHTED: i32 = 32;
const CARRY_PRONE_ASKED: i32 = 64;
/// run_men()'s answer: the man's place in the list in the low bits, what his
/// script must do for him from MEN_WHAT up, and for MEN_WRITE what from
/// MEN_HOLDS up (his posture in three bits, his act in eight, then whether he
/// comes down off his barrier and stops firing blind: Soldier.peek_up, blind)
const MEN_WHAT: i64 = 24;
const MEN_HOLDS: i64 = 32;
/// no man left; his whole tick; his "doing" label, then ask again; the rest
/// of his tick from his weapon on; only the fields that changed
const MEN_DONE: i64 = 0;
const MEN_TICK: i64 = 1;
const MEN_DOING: i64 = 2;
const MEN_WEAPON: i64 = 3;
const MEN_WRITE: i64 = 4;
/// the rest of his tick from the step he has just taken on (march)
const MEN_WALKED: i64 = 5;
/// the rest of his tick from his weapon on, on the move
const MEN_WEAPON_MOVING: i64 = 6;
/// may_stand()'s `bits`: he's a step off his spot by the barrier, others
/// stand too close to him, he's waiting to look for room to lie down again
const STAND_CREEPS: i32 = 1;
const STAND_CROWDED: i32 = 2;
const STAND_PRONE_WAIT: i32 = 4;
/// up over the top of his barrier keeping watch (Soldier._watching)
const STAND_WATCHING: i32 = 8;
/// he fires at will (Soldier.roe)
const STAND_FREE: i32 = 16;
/// he has stepped aside for others this tick (fight_here)
const STAND_STEPPED: i32 = 32;
/// as Soldier.DOOR_LOOK, and the side of World.door_cells' squares
const DOOR_LOOK: f64 = 0.12;
const DOOR_CELL: f64 = 1.5;
/// as Soldier.PINS_NOBODY
const PINS_NOBODY: f64 = 20.0;
/// as Soldier.SPEEDS
const SPEEDS: [f64; 3] = [3.4, 4.6, 5.3];
/// walk()'s `flags`: a route is on its way, he's heading for cover, he's
/// walking backwards, a door may be in his way (Soldier._door_tick to ask)
const WALK_PENDING: i32 = 1;
const WALK_COVER: i32 = 2;
const WALK_BACKWARDS: i32 = 4;
const WALK_DOORS: i32 = 8;
/// walk()'s answer, in its low four bits: what Soldier._move_tick_work
/// does or returns then (see there)
const WALKED_FALSE: i64 = 0;
const WALKED_TRUE: i64 = 1;
const WALKED_PATH_WAIT: i64 = 2;
const WALKED_STUCK: i64 = 3;
const WALKED_ARRIVED: i64 = 4;
const WALKED_SCRIPTS: i64 = 5;
const WALKED_BLOCKED: i64 = 6;
/// or'd with one of those: he's on ground whose height he found here (floor_y),
/// not asked of Soldier._ground
const WALKED_FLOOR: i64 = 8;
/// and above them: `vaulting` is as WALKED_VAULTING says; he slid into
/// cover; path_i moved on (to the answer's bits from 8 up)
const WALKED_VAULT_SET: i64 = 16;
const WALKED_VAULTING: i64 = 32;
const WALKED_SLIDE: i64 = 64;
const WALKED_PATH_I: i64 = 128;
// as Nav's kinds
const NAV_LOW: u8 = 1;
const NAV_SLOW: u8 = 2;

/// Defs.flat(v).length(), in single precision as Vector3 has it.
#[inline(always)]
fn flat_len(v: Vector3) -> f32 {
    (v.x * v.x + v.z * v.z).sqrt()
}

/// Vector3.normalized(), as the engine does it.
fn unit(v: Vector3) -> Vector3 {
    let l2 = v.x * v.x + v.y * v.y + v.z * v.z;
    if l2 == 0.0 {
        return Vector3::ZERO;
    }
    let l = l2.sqrt();
    Vector3::new(v.x / l, v.y / l, v.z / l)
}

/// Defs.flat(v)
#[inline(always)]
fn flat(v: Vector3) -> Vector3 {
    Vector3::new(v.x, 0.0, v.z)
}

/// Godot's lerp_angle (in double precision, as GDScript calls it).
#[inline(always)]
fn lerp_angle(from: f64, to: f64, weight: f64) -> f64 {
    let difference = (to - from) % std::f64::consts::TAU;
    let distance = (2.0 * difference) % std::f64::consts::TAU - difference;
    from + distance * weight
}

/// as Soldier._ACTS_LOW_WHILE_MOVING: CRAWL, DIVE, FLUNG, SLIDE, DRAGGED,
/// CARRIED, VAULT, SMOTHER
const ACTS_LOW_WHILE_MOVING: [i32; 8] = [11, 15, 17, 16, 12, 13, 14, 34];
/// as Soldier._ACTS_STANDING_STILL: IDLE, IDLE_CHAT, IDLE_LOOK, IDLE_CHECK,
/// FLINCH
const ACTS_STANDING_STILL: [i32; 5] = [0, 26, 32, 31, 19];

/// A man at a halt on a war footing, or on the move, as his script left him at
/// the end of a full tick (Soldier._stand_on, _march_on): what it takes, beside
/// the rest of his row, to run his next ticks here (stand, march).
#[derive(Clone, Copy, Default)]
struct Stand {
    /// where he stands, on dry ground, and how high the ground is there
    /// (he may still be settling down onto it)
    at: Vector3,
    floor: f64,
    /// which way he watches (Soldier._sector)
    sector: Vector3,
    /// how much more fire than his squad it takes to pin him
    caution: f64,
    /// TerrainMap.heights_rev and Water.version his ground was looked at
    /// under, and on level country until when it holds
    ground_rev: i64,
    ground_t: f64,
    water: i64,
    /// STAND_*
    bits: i32,
    /// when he came up over his barrier, and the fire about him then
    /// (Soldier._peek_from, _up_supp)
    up_from: f64,
    up_supp: f64,
    /// he's on the move (march): of the rest only `caution` and `base_y` hold
    marches: bool,
    base_y: f64,
    /// he's dead and has settled where he lies (lie), till this time: of the
    /// rest only `at`, `ground_rev` and `ground_t` hold (0: he isn't)
    lies_till: f64,
}

/// The part of a soldier's state his every-tick upkeep needs: the timers
/// that count down every tick (owned here; Soldier reads them through his
/// SoldierBody), and a copy of what decides how often his fight tick runs
/// (Soldier sets each copy as the field itself changes).
struct Man {
    doing_t: f64,
    suppression: f64,
    say_cd: f64,
    hit_dirt_t: f64,
    think_t: f64,
    prone_check_t: f64,
    stamina: f64,
    quiet_dt: f64,
    quiet_n: i32,
    /// fight_every as settle() found it this tick (0: not asked)
    every_now: i32,
    eid: i32,
    frozen: bool,
    /// picked out by his commander (Entity.selected): white on the minimap
    selected: bool,
    life: i32,
    posture: i32,
    on_task: bool,
    /// on a rope, under a canopy, flung, coming down a tower
    special: bool,
    ctl: bool,
    mounted: bool,
    riding: bool,
    moving: bool,
    /// backing off or settling into prone
    proning: bool,
    has_target: bool,
    has_forced: bool,
    sees_any: bool,
    /// and nothing of it is anything he'd fire at (a tank, from a rifleman)
    sees_no_mark: bool,
    vaulting: bool,
    /// a machine gunner, or on a gun not his own
    gunner: bool,
    /// how far his weapon reaches (its range and a tenth), or -1 with none
    reach: f64,
    /// where he stood at his last full tick, flat (x, z)
    x: f64,
    z: f64,
    dazed_t: f64,
    dive_t: f64,
    act_t: f64,
    flinch_t: f64,
    reload_t: f64,
    fire_t: f64,
    peek_t: f64,
    peek_up: bool,
    door_wait: f64,
    slide_t: f64,
    cf_until: f64,
    last_shot_t: f64,
    supp_t: f64,
    near_d2: f64,
    at_cover: bool,
    cover_type: i32,
    cover_mat: i32,
    nerve: f64,
    strain: f64,
    disc: f64,
    act: i32,
    move_mode: i32,
    /// what his task asks of his breath (WORK_*; 0: nothing much)
    work: i32,
    mag: i32,
    reserve: i32,
    /// below how many rounds he is low on them (-1: his gun never runs dry)
    ammo_low: i32,
    blind: bool,
    /// the barrier he is at has some height (Soldier.cover_h > 0)
    cover_up: bool,
    /// what shows of him (Soldier.flags), as finish worked it out
    flags: i32,
    /// his squad's row, if he has one
    squad: Option<Row>,
    /// where he stood at the end of his last tick (Soldier._sim_prev), flat
    prev_x: f32,
    prev_z: f32,
    /// his side, and his posture, whether he is at cover and when he last
    /// fired as they stand this moment: the Soldier's setters write these
    /// whenever the fields change, whoever changes them (posture, at_cover
    /// and last_shot_t above are as his own() last left them). The spatial
    /// hash reads them (grid_rows).
    team: i32,
    posture_now: i32,
    at_cover_now: bool,
    /// what shows of him to a man looking (Soldier.exposed_points), copied
    /// as the script writes it: peek_up, blind, cover_type, cover_h,
    /// cover_n, lean_dir, and whether the gun he's on is a machine-gun nest
    show_peek: bool,
    show_blind: bool,
    show_cover_type: i32,
    show_cover_h: f64,
    show_cover_n: Vector3,
    show_lean: Vector3,
    show_nest: bool,
    /// a machine gunner by trade (Soldier.is_mg)
    show_mg: bool,
    last_shot_now: f64,
    /// his walking step's own (SoldierBody.walk): a nervous man's beat of
    /// hesitation before he moves out, the stuck watchdog's time and where
    /// it last saw him get somewhere, when he may next slide into cover,
    /// and which way his last step went. slide_t above is his too.
    hesit_t: f64,
    stuck_t: f64,
    stuck_p: Vector3,
    slide_cd: f64,
    /// the ground's height where his last step took him (walk)
    floor_y: f64,
    last_dir: Vector3,
    /// the pace his squad asks of him to keep his place, and until when
    /// (Soldier.set_pace)
    pace: f64,
    pace_until: f64,
    /// his gun's next round, how long his reload and his spell up or down
    /// behind his barrier have left, and what he's doing, as they stand this
    /// moment (fire_t, reload_t, peek_t and act above are as his last tick
    /// left them)
    fire_now: f64,
    reload_now: f64,
    peek_now: f64,
    act_now: i32,
    /// his gun has to be set up before it fires (Soldier._gun_ready)
    deploys: bool,
    /// what upkeep_all found for him this tick (RUN, DOING_DUE)
    due: u8,
    /// how fast he went last tick, up to 15 m/s (Soldier.motion_velocity)
    motion: Vector3,
    /// his ticks can run here till something changes (Stand holds what for);
    /// `may_stand`: they will from the end of the tick he's in
    standing: bool,
    may_stand: bool,
    stand: Stand,
    /// his target (Soldier.target), if it's a man (his row), or a vehicle or a
    /// structure; and till when he's known to have no line of sight to it
    /// (Soldier._has_los_now; -1: he has, or isn't known to)
    mark: Option<Row>,
    mark_node: Option<Gd<Node3D>>,
    no_los_till: f64,
    /// what players are shown he's doing (Soldier.doing; -1: that has someone
    /// or something to it)
    label: i32,
    /// where he is on his route (Soldier.path_i), whether another is on its
    /// way, whether he walks backwards, and when he next looks for a door
    path_i: i64,
    pending: bool,
    backwards: bool,
    door_t: f64,
    /// the ground's height as he last found it, till when it holds on level
    /// country and the TerrainMap.heights_rev it holds for (-1: none)
    /// (Soldier._ground)
    gy: f64,
    gy_t: f64,
    gy_rev: i64,
    /// what march's step answered (WALKED_*), for Soldier.sim_from_walk
    walked: i64,
    /// where he stood as his tick here began
    stood_from: Vector3,
    /// the time his fight tick covers, when only the start of it ran here
    rest_dt: f64,
    /// out of the battle (Entity.gone)
    gone: bool,
    /// the Soldier himself, and his route (Soldier.path, as his setter
    /// leaves it), for walk()
    me: Option<Gd<Node3D>>,
    path: Option<PackedVector3Array>,
    /// his last look for room to lie down (Soldier._room_for_prone): where
    /// he was then (None: never looked) and whether there was room; and
    /// where he is as a look is asked (prone_room, for prone_room_at)
    prone_pose: Option<Transform3D>,
    prone_clear: bool,
    prone_ask: Transform3D,
    /// what else his snapshot record says of him (wire_state), copied as the
    /// script writes it: his health, his bleeding, his squad's number, who sees
    /// him, what he's busy with and with whom, and a full load of rounds for
    /// his weapon (-1: it never runs dry, or he has none)
    hp: f64,
    max_hp: f64,
    bleed: f64,
    bleed_max: f64,
    sid: i32,
    vis_mask: i32,
    doing: i32,
    doing_ent: i64,
    ammo_full: f64,
    /// how he's seen (SoldierBody.view_men)
    view: view::View,
}

impl Default for Man {
    fn default() -> Self {
        Self {
            doing_t: 0.0,
            suppression: 0.0,
            say_cd: 0.0,
            hit_dirt_t: 0.0,
            think_t: 0.0,
            prone_check_t: 0.0,
            stamina: 1.0,
            quiet_dt: 0.0,
            quiet_n: -1,
            every_now: 0,
            eid: 0,
            frozen: false,
            selected: false,
            life: LIFE_ALIVE,
            posture: POST_STAND,
            on_task: false,
            special: false,
            ctl: false,
            mounted: false,
            riding: false,
            moving: false,
            proning: false,
            has_target: false,
            has_forced: false,
            sees_any: false,
            sees_no_mark: false,
            vaulting: false,
            gunner: false,
            reach: -1.0,
            x: 0.0,
            z: 0.0,
            dazed_t: 0.0,
            dive_t: 0.0,
            act_t: 0.0,
            flinch_t: 0.0,
            reload_t: 0.0,
            fire_t: 0.0,
            peek_t: 0.0,
            peek_up: false,
            door_wait: 0.0,
            slide_t: 0.0,
            cf_until: 0.0,
            last_shot_t: -99.0,
            supp_t: -99.0,
            near_d2: f64::INFINITY,
            at_cover: false,
            cover_type: COV_NONE,
            cover_mat: -1,
            nerve: 0.0,
            strain: 0.0,
            disc: 0.0,
            act: 0,
            move_mode: 0,
            work: 0,
            mag: 0,
            reserve: 0,
            ammo_low: -1,
            blind: false,
            cover_up: false,
            flags: 0,
            squad: None,
            prev_x: 0.0,
            prev_z: 0.0,
            team: -1,
            posture_now: POST_STAND,
            at_cover_now: false,
            show_peek: false,
            show_blind: false,
            show_cover_type: COV_NONE,
            show_cover_h: 0.0,
            show_cover_n: Vector3::ZERO,
            show_lean: Vector3::ZERO,
            show_nest: false,
            show_mg: false,
            last_shot_now: -99.0,
            hesit_t: 0.0,
            stuck_t: 0.0,
            stuck_p: Vector3::ZERO,
            slide_cd: 0.0,
            floor_y: 0.0,
            last_dir: Vector3::FORWARD,
            pace: 1.0,
            pace_until: -1.0,
            fire_now: 0.0,
            reload_now: 0.0,
            peek_now: 0.0,
            act_now: 0,
            deploys: false,
            due: 0,
            motion: Vector3::ZERO,
            standing: false,
            may_stand: false,
            stand: Stand::default(),
            mark: None,
            mark_node: None,
            no_los_till: -1.0,
            label: -1,
            path_i: 0,
            pending: false,
            backwards: false,
            door_t: 0.0,
            gy: 0.0,
            gy_t: -1.0,
            gy_rev: -1,
            walked: 0,
            stood_from: Vector3::ZERO,
            rest_dt: 0.0,
            gone: false,
            me: None,
            path: None,
            prone_pose: None,
            prone_clear: false,
            prone_ask: Transform3D::IDENTITY,
            hp: 100.0,
            max_hp: 100.0,
            bleed: 0.0,
            bleed_max: 45.0,
            sid: 0,
            vis_mask: 0,
            doing: 0,
            doing_ent: 0,
            ammo_full: -1.0,
            view: view::View::default(),
        }
    }
}

/// A squad's part of its men's fight-rate choice: when its covering fire
/// runs out, and a copy of Squad.in_combat as the squad last worked it out
/// (Squad sets both as they change). A man who needs it when the copy is
/// from an earlier tick asks the squad, as Soldier did.
struct SquadRow {
    cover_fire_until: f64,
    /// how much fire pins its men (Squad._pin_at; under 0: not worked out)
    pin_at: f64,
    /// where its covering fire goes, flat (x, z)
    cover_fire_x: f64,
    cover_fire_z: f64,
    /// the world time `combat` is good for (else ask the squad), or
    /// COMBAT_HOLDS: good until the squad sets it again
    combat_t: f64,
    combat: bool,
    owner: Option<InstanceId>,
    /// the man leading it
    leader: Option<Row>,
    /// its men, in the order they joined (Squad.members; a man puts himself
    /// on it and takes himself off as his squad is set)
    roll: Vec<Row>,
    /// running from a lost fight (Squad.drill)
    routed: bool,
    /// where its middle is, and the world time that was worked out for
    middle: Vector3,
    middle_t: f64,
}

impl Default for SquadRow {
    fn default() -> Self {
        Self {
            cover_fire_until: 0.0,
            pin_at: -1.0,
            cover_fire_x: 0.0,
            cover_fire_z: 0.0,
            combat_t: -1.0,
            combat: false,
            owner: None,
            leader: None,
            roll: Vec::new(),
            routed: false,
            middle: Vector3::ZERO,
            middle_t: -1.0,
        }
    }
}

/// A row of one of the tables: its index, and which use of that index (a
/// freed row is reused, and a man may outlive his squad's handle).
#[derive(Clone, Copy, PartialEq, Eq)]
pub(crate) struct Row {
    slot: usize,
    gen: u32,
}

/// Rows for every man and squad, side by side in memory, so the world can
/// run the upkeep over all its men in one cache-friendly pass. (Walking a
/// native object per man costs more than the upkeep itself.) The
/// simulation runs on the main thread only.
#[derive(Default)]
struct Table {
    men: Vec<Man>,
    men_gen: Vec<u32>,
    free_men: Vec<usize>,
    squads: Vec<SquadRow>,
    squads_gen: Vec<u32>,
    free_squads: Vec<usize>,
    /// each Squad's row, by the Squad itself
    squad_slots: HashMap<InstanceId, usize>,
    /// each man's row, by his entity id (World._register sets it)
    by_eid: HashMap<i32, usize>,
}

thread_local! {
    static TABLE: RefCell<Table> = RefCell::default();
    /// the physics query every look for room to lie down asks, and what it
    /// fills in (SoldierBody.hold_prone)
    static PRONE: RefCell<Option<ProneQuery>> = const { RefCell::new(None) };
    /// the ground walk() reads (World.bind_ground)
    static GROUND: RefCell<Option<Gd<GroundView>>> = const { RefCell::new(None) };
    /// the rows of the men whose ticks run_men is running (upkeep_all)
    static PASS: RefCell<Vec<usize>> = const { RefCell::new(Vec::new()) };
}

impl Table {
    fn add_man(&mut self) -> Row {
        if let Some(slot) = self.free_men.pop() {
            self.men[slot] = Man::default();
            Row {
                slot,
                gen: self.men_gen[slot],
            }
        } else {
            self.men.push(Man::default());
            self.men_gen.push(0);
            Row {
                slot: self.men.len() - 1,
                gen: 0,
            }
        }
    }

    fn add_squad(&mut self) -> Row {
        if let Some(slot) = self.free_squads.pop() {
            self.squads[slot] = SquadRow::default();
            Row {
                slot,
                gen: self.squads_gen[slot],
            }
        } else {
            self.squads.push(SquadRow::default());
            self.squads_gen.push(0);
            Row {
                slot: self.squads.len() - 1,
                gen: 0,
            }
        }
    }

    /// His squad's row, if it is still that squad's.
    fn squad_of(&self, m: &Man) -> Option<&SquadRow> {
        m.squad
            .filter(|r| self.squads_gen[r.slot] == r.gen)
            .map(|r| &self.squads[r.slot])
    }

    /// Puts the man in this slot on a squad's roll, and takes him off the one
    /// he was on.
    fn join(&mut self, slot: usize, squad: Option<Row>) {
        let me = Row {
            slot,
            gen: self.men_gen[slot],
        };
        let was = self.men[slot].squad;
        if was != squad {
            if let Some(r) = was.filter(|r| self.squads_gen[r.slot] == r.gen) {
                self.squads[r.slot].roll.retain(|m| *m != me);
            }
        }
        self.men[slot].squad = squad;
        if let Some(r) = squad.filter(|r| self.squads_gen[r.slot] == r.gen) {
            let roll = &mut self.squads[r.slot].roll;
            if !roll.contains(&me) {
                roll.push(me);
            }
        }
    }

    /// The men on a squad's roll who are still about.
    fn men_of(&self, squad: usize) -> impl Iterator<Item = &Man> {
        (self.squads[squad].roll.iter())
            .filter(|r| self.men_gen[r.slot] == r.gen)
            .map(|r| &self.men[r.slot])
            .filter(|m| !m.gone)
    }

    /// Where a squad's middle is (Squad.centroid): its men's, but the dead
    /// and the hidden, kept for the rest of the tick. `alone` with none.
    fn middle(&mut self, squad: usize, time: f64, alone: Vector3) -> Vector3 {
        let s = &self.squads[squad];
        if s.middle_t == time {
            return s.middle;
        }
        let mut sum = Vector3::ZERO;
        let mut n = 0;
        for m in self.men_of(squad) {
            if m.life == LIFE_DEAD || m.life == LIFE_HIDDEN {
                continue;
            }
            if let Some(e) = m.me.as_ref().filter(|e| e.is_instance_valid()) {
                sum += e.get_position();
                n += 1;
            }
        }
        let s = &mut self.squads[squad];
        s.middle_t = time;
        s.middle = if n == 0 {
            alone
        } else {
            let n = n as f32;
            Vector3::new(sum.x / n, sum.y / n, sum.z / n)
        };
        s.middle
    }

    /// Whether the man in this slot leads his squad.
    fn leads(&self, slot: usize) -> bool {
        let me = Row {
            slot,
            gen: self.men_gen[slot],
        };
        self.squad_of(&self.men[slot])
            .is_some_and(|s| s.leader == Some(me))
    }

    /// What his GDScript tick would do first that needs nothing of it: his
    /// breath (as Soldier._fatigue_tick; a man coming down a tower, or
    /// on a rope, a canopy or flung, is left to his script).
    fn run(&mut self, slot: usize, dt: f64) {
        let m = &mut self.men[slot];
        if m.life == LIFE_ALIVE && !m.special {
            m.tire(dt);
        }
    }

    /// What shows of him at the end of the tick (as Soldier._update_flags).
    fn finish(&mut self, slot: usize, time: f64) {
        if self.men[slot].frozen {
            return; // (the test gallery's pose has its own)
        }
        let leads = self.leads(slot);
        let m = &mut self.men[slot];
        m.flags = m.shows(time, leads);
    }

    /// His squad is in contact (Squad.in_combat; false with none);
    /// Err(squad slot) when it has not worked that out this tick.
    fn squad_fights(&self, m: &Man, time: f64) -> Result<bool, usize> {
        match self.squad_of(m) {
            None => Ok(false),
            Some(s) if s.combat_t == time || s.combat_t == COMBAT_HOLDS => Ok(s.combat),
            Some(_) => Err(m.squad.map_or(0, |r| r.slot)),
        }
    }

    /// The fire about him pins him (Soldier._weapon_tick_work). None when his
    /// squad has to work out what it takes first.
    fn pinned(&self, m: &Man) -> Option<bool> {
        if m.suppression <= PINS_NOBODY {
            return Some(false);
        }
        let pin_at = self.squad_of(m).map_or(60.0, |q| q.pin_at);
        (pin_at >= 0.0).then_some(m.suppression >= pin_at + m.stand.caution)
    }

    /// His gun's ready and there may be something to fire at, `after` this much
    /// time: only his script knows (Soldier._weapon_tick_work, when he's in a
    /// posture to fire from).
    fn may_shoot(&self, m: &Man, after: f64, time: f64) -> bool {
        m.reload_now <= 0.0
            && m.reach >= 0.0
            && m.fire_now - after <= 0.0
            && m.suppression < 88.0
            && (m.gunner
                || m.deploys
                || self.covers(m, time)
                // (with only a target he can't see just now, he holds his fire)
                || (m.has_target && (m.show_blind || time > m.no_los_till)))
    }

    /// As Soldier._target_valid of his target; None if only his script can say.
    fn marked(&self, m: &Man) -> Option<bool> {
        if !m.has_target {
            return Some(false);
        }
        if let Some(r) = m.mark {
            let o = &self.men[r.slot];
            return (self.men_gen[r.slot] == r.gen)
                .then_some(!o.gone && (o.life == LIFE_ALIVE || o.life == LIFE_DOWNED));
        }
        let e = m.mark_node.as_ref().filter(|e| e.is_instance_valid())?;
        e.get("gone").try_to::<bool>().ok().map(|gone| !gone)
    }

    /// Covering fire is asked for, of him or his squad, that he may give.
    fn covers(&self, m: &Man, time: f64) -> bool {
        m.cf_until > time || (self.squad_of(m)).is_some_and(|s| s.cover_fire_until > time)
    }

    /// As Soldier._fight_every; Err(squad slot) when it hangs on his
    /// squad's contact and the squad has not worked that out this tick.
    fn every(&self, m: &Man, time: f64) -> Result<i32, usize> {
        let sq = self.squad_of(m);
        let squad_cf = sq.map_or(f64::NEG_INFINITY, |s| s.cover_fire_until);
        if !m.waiting(time, squad_cf) {
            // (covering fire on a spot out of his reach he never fires at)
            let hold_cf = match sq {
                Some(s)
                    if s.cover_fire_until > time && !m.reaches(s.cover_fire_x, s.cover_fire_z) =>
                {
                    f64::NEG_INFINITY
                }
                _ => squad_cf,
            };
            return Ok(if m.holding(time, hold_cf) {
                ALERT_EVERY
            } else {
                1
            });
        }
        if m.suppression <= 0.0 && !self.squad_fights(m, time)? {
            return Ok(QUIET_EVERY);
        }
        // (close to, round a corner or through a wall from them, every moment counts)
        Ok(
            if time - m.supp_t > 1.0 && m.near_d2 > ALERT_NEAR * ALERT_NEAR {
                ALERT_EVERY
            } else {
                1
            },
        )
    }

    /// As Soldier._settled_tick, short of his last position and motion (a
    /// settled man has not moved since his last full tick).
    fn settle(&mut self, slot: usize, dt: f64, time: f64) -> Result<bool, usize> {
        let m = &self.men[slot];
        if m.needs_script(dt) {
            self.men[slot].every_now = 0;
            return Ok(false);
        }
        let every = self.every(m, time)?;
        let m = &mut self.men[slot];
        m.every_now = 0;
        if every == 1 {
            m.every_now = every;
            return Ok(false);
        }
        if m.quiet_n < 0 {
            m.quiet_n = m.eid % 6; // (as fight_dt)
        }
        if (m.quiet_n + 1) % every == 0 {
            m.every_now = every; // his fight tick runs: a full tick
            return Ok(false);
        }
        m.quiet_n += 1;
        m.quiet_dt += dt;
        m.think_t -= dt;
        m.prone_check_t -= dt;
        // (where he stood: as Soldier._sim_prev, for his next full tick)
        m.prev_x = m.x as f32;
        m.prev_z = m.z as f32;
        // (at a halt: as _fatigue_tick, and his posture holds till his next full tick)
        let rest = if m.posture != POST_STAND { 0.06 } else { 0.045 };
        m.stamina = (m.stamina + rest * dt).min(1.0);
        Ok(true)
    }
}

impl Man {
    fn needs_script(&self, dt: f64) -> bool {
        self.life != LIFE_ALIVE
            || self.on_task
            || self.think_t - dt <= 0.0
            || self.special
            || self.dazed_t > 0.0
            || self.dive_t > 0.0
            || self.act_t > 0.0
            || self.flinch_t > 0.0
            || self.ctl
    }

    /// As Soldier._update_doing_work, for a man on no task and at nothing out of
    /// the ordinary; None if only his script can say.
    fn plain_label(&self) -> Option<i32> {
        if self.life != LIFE_ALIVE || self.on_task || !(0..=ACT_RUN).contains(&self.act_now) {
            return None;
        }
        if self.hit_dirt_t > 0.0 {
            return Some(50);
        }
        for (flag, label) in [(F_PINNED, 5), (F_NOAMMO, 25), (F_SUPP, 4)] {
            if self.flags & flag != 0 {
                return Some(label);
            }
        }
        // (moving along his cover, or lying in ambush)
        if self.has_target || (self.moving && !(self.standing && self.stand.marches)) {
            return None;
        }
        Some(match (self.act_now, self.show_cover_type) {
            (ACT_RUN, _) => 2,
            (ACT_WALK, _) => 1,
            (_, COV_HIDE) => 32,
            (_, COV_NONE) => 0,
            _ => 8,
        })
    }

    /// He's dead, and another tick of his script (Soldier._dead) would find him
    /// lying as he did after his last.
    fn lies(&self, now: &Now) -> bool {
        let s = &self.stand;
        self.life == LIFE_DEAD
            && !self.special
            && now.time <= s.lies_till
            && self.act_now == ACT_IDLE
            && self.posture_now == self.posture
            && !s.ground_moved(now)
            && (self.me.as_ref()).is_some_and(|me| me.get_position() == s.at)
    }

    fn take_fight_dt(&mut self, dt: f64, every: i32) -> f64 {
        self.every_now = 0;
        if every == 1 {
            let all = self.quiet_dt + dt;
            self.quiet_dt = 0.0;
            return all;
        }
        if self.quiet_n < 0 {
            self.quiet_n = self.eid % 6; // spread the men across the ticks
        }
        self.quiet_n += 1;
        self.quiet_dt += dt;
        if self.quiet_n % every != 0 {
            return 0.0;
        }
        let all = self.quiet_dt;
        self.quiet_dt = 0.0;
        all
    }

    /// His weapon reaches the spot (the test Soldier._weapon_tick_work makes
    /// before he aims at his squad's covering fire).
    fn reaches(&self, x: f64, z: f64) -> bool {
        let (dx, dz) = (x - self.x, z - self.z);
        self.reach >= 0.0 && dx * dx + dz * dz < self.reach * self.reach
    }

    /// As Soldier._is_waiting.
    fn waiting(&self, time: f64, squad_cf: f64) -> bool {
        !self.mounted
            && !self.riding
            && !self.moving
            && !self.proning
            && !self.has_target
            && !self.sees_any
            && !self.has_forced
            && self.hit_dirt_t <= 0.0
            && self.reload_t <= 0.0
            && self.door_wait <= 0.0
            && self.slide_t <= 0.0
            && !self.vaulting
            && self.cf_until <= time
            && time - self.last_shot_t > 2.0
            && squad_cf <= time
    }

    /// Whether, at a halt over or round a barrier, his spell of the cover
    /// cycle goes on as it is through this fight tick, whatever he'd fire at
    /// (Soldier._cover_cycle): down till his next look over it or his gun is
    /// loaded, up over the top keeping watch, or up with something to fire at.
    /// `covers`: there's covering fire he might give (Table::covers); `marked`:
    /// Table::marked.
    fn keeps_cover(
        &self,
        dt: f64,
        time: f64,
        pinned: bool,
        covers: bool,
        marked: Option<bool>,
    ) -> bool {
        let low = self.show_cover_type == COV_LOW && self.show_cover_h > 0.0;
        if !self.at_cover_now || !(low || self.show_cover_type == COV_LEAN) || self.show_blind {
            return false;
        }
        // (once his reload is run down: a tick that ends it is his script's)
        let calm = !pinned
            && self.suppression < 12.0
            && time - self.supp_t > 4.0
            && self.reload_now <= 0.0
            && self.hit_dirt_t <= 0.0;
        if self.stand.bits & STAND_WATCHING != 0 {
            return calm && low && self.show_peek && !self.has_target && !covers;
        }
        if self.show_peek {
            let wants = self.stand.bits & STAND_FREE != 0 && (covers || marked == Some(true));
            let drew =
                self.suppression - self.stand.up_supp > 28.0 && time - self.stand.up_from > 1.1;
            return low
                && wants
                && !drew
                && !self.deploys
                && self.peek_now - dt > 0.0
                && self.reload_now <= 0.0
                && self.suppression < 88.0;
        }
        !calm && (self.peek_now - dt > 0.0 || self.reload_now > 0.0)
    }

    /// As Soldier._holding_fire.
    fn holding(&self, time: f64, squad_cf: f64) -> bool {
        if self.mounted
            || self.riding
            || self.moving
            || self.proning
            || self.door_wait > 0.0
            || self.slide_t > 0.0
            || self.vaulting
            || self.hit_dirt_t > 0.0
        {
            return false;
        }
        let soon = 2.0 * SIMULATION_STEP;
        if self.reload_t > 0.0 && self.reload_t <= soon {
            return false;
        }
        if self.fire_t > soon {
            return true;
        }
        if self.at_cover
            && (self.cover_type == COV_LOW || self.cover_type == COV_LEAN)
            && !self.peek_up
            && self.peek_t > soon
        {
            return true;
        }
        // (what he sees but would never fire at doesn't keep him on every
        // tick: he only takes on something new at his next look, a full tick)
        !self.has_target
            && !self.has_forced
            && (!self.sees_any || self.sees_no_mark)
            && self.cf_until <= time
            && squad_cf <= time
            && !self.gunner
    }

    /// As Soldier._posture_sanity, at the end of his tick, after his script
    /// has looked at his room to lie down (OWN_ROOM_ASKED; prone_check_t is
    /// counted down here otherwise): nobody glides across the ground, a man
    /// who is moving is on his feet (or crawling, deliberately) and moving
    /// his legs. `pos` is where he stands now.
    fn check_posture(&mut self, dt: f64, pos: Vector3, bits: i32) {
        if self.life != LIFE_ALIVE || dt <= 0.0 {
            self.prev_x = pos.x;
            self.prev_z = pos.z;
            return;
        }
        if bits & OWN_ROOM_ASKED == 0 {
            self.prone_check_t -= dt;
        }
        // (as Defs.flat(position - _sim_prev).length(), in its single
        // precision, then over the tick's time)
        let (dx, dz) = (pos.x - self.prev_x, pos.z - self.prev_z);
        let sp = f64::from((dx * dx + dz * dz).sqrt()) / dt;
        if self.posture == POST_CROUCH && self.act == ACT_CRAWL {
            self.act = if sp > 0.01 { ACT_WALK } else { ACT_IDLE };
        }
        self.prev_x = pos.x;
        self.prev_z = pos.z;
        if sp < 0.3 || ACTS_LOW_WHILE_MOVING.contains(&self.act) {
            return;
        }
        if self.posture == POST_PRONE {
            self.posture = if sp < 3.2 { POST_CROUCH } else { POST_STAND };
        }
        if ACTS_STANDING_STILL.contains(&self.act) {
            self.act = if sp > 3.2 { ACT_RUN } else { ACT_WALK };
        }
    }

    /// What he's doing at the end of his fight tick, as
    /// Soldier._choose_act_work has it for a man who isn't crawling, nor
    /// blown at a halt (his script asks those itself).
    fn choose_act(&self, bits: i32, time: f64) -> i32 {
        if self.door_wait > 0.0 {
            return if bits & OWN_ACT_KICK != 0 {
                ACT_KICK
            } else {
                ACT_IDLE
            };
        }
        if self.reload_t > 0.0 {
            return ACT_RELOAD;
        }
        if time - self.last_shot_t < 0.35 {
            return ACT_SHOOT;
        }
        if bits & OWN_ACT_MOVING == 0 {
            return ACT_IDLE;
        }
        if self.slide_t > 0.0 {
            return ACT_SLIDE;
        }
        if self.vaulting {
            return ACT_VAULT;
        }
        if self.speed(time) > 3.2 {
            ACT_RUN
        } else {
            ACT_WALK
        }
    }

    /// How fast he walks, as Soldier._speed (upright).
    fn speed(&self, time: f64) -> f64 {
        let mut s = SPEEDS[self.move_mode.clamp(0, 2) as usize];
        if self.show_mg {
            s *= 0.9;
        }
        if self.move_mode == 0 && self.posture == POST_CROUCH {
            s *= 0.8;
        }
        if self.stamina < 0.35 {
            s *= 0.65 + self.stamina;
        }
        if time < self.pace_until {
            s *= self.pace;
        }
        s
    }

    /// As Soldier._fatigue_tick: rushes, sprints and dragging a man wear
    /// him down; a breather (lower down, sooner) brings it back.
    fn tire(&mut self, dt: f64) {
        let mut drain = 0.0;
        if self.moving || self.dive_t > 0.0 {
            drain = DRAIN_BY_MOVE_MODE[self.move_mode.clamp(0, 2) as usize];
            if self.act == ACT_CRAWL {
                drain = 0.012;
            }
            if self.work >= WORK_HEAVY {
                drain += 0.025;
            }
        } else if self.work == WORK_STRETCHER || self.act == ACT_DRAG || self.act == ACT_CARRY {
            drain = 0.025;
        }
        if drain > 0.0 {
            self.stamina = (self.stamina - drain * dt).max(0.0);
        } else {
            let rest = if self.posture != POST_STAND {
                0.06
            } else {
                0.045
            };
            self.stamina = (self.stamina + rest * dt).min(1.0);
        }
    }

    /// As Soldier._update_flags.
    fn shows(&self, time: f64, leads: bool) -> i32 {
        let mut f = 0;
        if self.suppression > 25.0 {
            f |= F_SUPP;
        }
        if self.suppression >= 60.0 {
            f |= F_PINNED;
        }
        if self.ammo_low >= 0 {
            let total = self.mag + self.reserve;
            if total <= 0 {
                f |= F_NOAMMO;
            } else if total < self.ammo_low {
                f |= F_LOWAMMO;
            }
        }
        if time - self.last_shot_t < 0.6 {
            f |= F_SHOOTING;
        }
        if self.life == LIFE_DOWNED {
            f |= F_MEDIC;
        }
        if leads {
            f |= F_LEADER;
        }
        if self.at_cover
            && self.cover_type == COV_LOW
            && self.peek_up
            && !self.blind
            && (self.cover_up || self.posture == POST_STAND)
        {
            f |= F_OVERWALL;
        }
        f
    }

    /// The top of Soldier.sim, short of his "doing" label (the result says
    /// whether that is due): his nerves settle, his timers run down.
    fn upkeep(&mut self, dt: f64, time: f64) -> u8 {
        let mut out = 0;
        self.doing_t -= dt;
        if self.doing_t <= 0.0 {
            self.doing_t = 0.25;
            out |= DOING_DUE;
        }
        if self.suppression > 0.0 && time - self.supp_t > 1.4 {
            let mut rec = if self.suppression > 50.0 { 8.0 } else { 13.0 };
            if self.at_cover && self.cover_type != COV_NONE {
                rec *= 1.15;
            }
            // old hands shake it off sooner
            rec *= 1.0 + 0.12 * (self.nerve - self.strain * 0.8) + 0.08 * self.disc;
            self.suppression = (self.suppression - dt * rec).max(0.0);
        }
        if self.at_cover && self.cover_mat >= 0 && !self.peek_up {
            let cap = SUPP_CAP[(self.cover_mat as usize).min(SUPP_CAP.len() - 1)];
            if self.suppression > cap {
                // as move_toward
                let d = dt * 16.0;
                self.suppression = if self.suppression - cap <= d {
                    cap
                } else {
                    self.suppression - d
                };
            }
        }
        self.say_cd -= dt;
        if self.hit_dirt_t > 0.0 {
            self.hit_dirt_t -= dt;
        }
        out
    }
}

/// The row of the soldier this is (his body is his for life), if he is one.
pub(crate) fn row_of(man: &Gd<Node3D>) -> Option<Row> {
    let body = man.get("body").try_to::<Gd<SoldierBody>>().ok()?;
    let row = body.bind().row;
    Some(row)
}

/// A neighbour's current side and life, even if he changed sides or
/// fell after the grid was built. A reused slot is no longer his.
pub(crate) fn neighbour(row: Row) -> Option<(i32, i32)> {
    TABLE.with_borrow(|t| {
        let m = &t.men[row.slot];
        (t.men_gen[row.slot] == row.gen).then_some((m.team, m.life))
    })
}

/// A shot can only suppress a living man on another side. He may have
/// fallen or changed sides since the grid was built. Leave unknown rows
/// for the caller to check.
pub(crate) fn skips_round(man: Row, team: i32) -> bool {
    neighbour(man).is_some_and(|(side, life)| side == team || life != LIFE_ALIVE)
}

/// The row of the squad of the man in this row, if his life is `life`: None
/// if it isn't or he has none, Err if either row has since been freed.
pub(crate) fn squad_row(man: Row, life: i32) -> Result<Option<Row>, ()> {
    TABLE.with_borrow(|t| {
        if t.men_gen[man.slot] != man.gen {
            return Err(());
        }
        let m = &t.men[man.slot];
        match m.squad {
            Some(r) if t.squads_gen[r.slot] != r.gen => Err(()),
            squad => Ok(squad.filter(|_| m.life == life)),
        }
    })
}

/// In a squad row's `combat_t`: its answer stands until the squad sets it
/// again (Squad.COMBAT_HOLDS: out of contact, nothing new about).
const COMBAT_HOLDS: f64 = f64::INFINITY;

/// Has the squad in this row work out whether it is in contact this tick
/// (Squad.in_combat, which refreshes the row's copy). The table must not be
/// borrowed: the squad's script sets the copy.
fn ask_squad(slot: usize, time: f64) {
    let owner = TABLE.with_borrow(|t| t.squads[slot].owner);
    let answer = owner
        .and_then(|id| Gd::<Object>::try_from_instance_id(id).ok())
        .map(|mut o| o.call("in_combat", &[]).try_to::<bool>().unwrap_or(false))
        .unwrap_or(false);
    TABLE.with_borrow_mut(|t| {
        let s = &mut t.squads[slot];
        if s.combat_t != time && s.combat_t != COMBAT_HOLDS {
            // (no script to set it: take the answer as it came)
            s.combat_t = time;
            s.combat = answer;
        }
    });
}

/// Runs `f` on the table, asking a squad and trying again whenever it needs
/// that squad's contact for this tick.
fn with_squads<R>(time: f64, mut f: impl FnMut(&mut Table) -> Result<R, usize>) -> R {
    loop {
        match TABLE.with_borrow_mut(&mut f) {
            Ok(r) => return r,
            Err(slot) => ask_squad(slot, time),
        }
    }
}

/// A handle's API: getters and setters onto its table row's fields, for its
/// properties (each `#[var]` field of the handle names them), then the rest
/// of its functions.
macro_rules! row_api {
    ($class:ident, $table:ident,
     [$( $field:ident, $get:ident, $set:ident: $ty:ty; )*]
     $($rest:tt)*) => {
        #[godot_api]
        impl $class {
            $(
                #[func]
                fn $get(&self) -> $ty {
                    let slot = self.row.slot;
                    TABLE.with_borrow(|t| t.$table[slot].$field)
                }
                #[func]
                fn $set(&self, v: $ty) {
                    let slot = self.row.slot;
                    TABLE.with_borrow_mut(|t| t.$table[slot].$field = v);
                }
            )*
            $($rest)*
        }
    };
}

/// See SoldierBody.prone_room.
fn prone_room(slot: usize) -> i32 {
    let Some(me) = TABLE.with_borrow(|t| t.men[slot].me.clone()) else {
        return -1;
    };
    let pose = me.get_global_transform();
    TABLE.with_borrow_mut(|t| {
        let m = &mut t.men[slot];
        if let Some(p) = &m.prone_pose {
            if m.prone_check_t > 0.0 && near_pose(&pose, p) {
                return i32::from(m.prone_clear);
            }
        }
        m.prone_ask = pose;
        -1
    })
}

/// See SoldierBody.prone_room_at (None: no query is held).
fn prone_room_at(slot: usize, space: &Gd<Object>) -> Option<bool> {
    let pose = TABLE.with_borrow(|t| t.men[slot].prone_ask);
    let shape = pose_at(&pose, Vector3::new(0.0, 0.88, -0.1));
    PRONE.with_borrow(|p| {
        let p = p.as_ref()?;
        let (space_p, q_p, o_p) = (space.obj_sys(), p.query.obj_sys(), p.overlap.obj_sys());
        let one: i64 = 1;
        let objs = [q_p, o_p];
        let mut hit: sys::GDExtensionBool = 0;
        // SAFETY: query is a PhysicsShapeQueryParameters3D and overlap a
        // PhysicsIntersectShapeResult3D (hold_prone checked them), space
        // the caller's PhysicsDirectSpaceState3D; each call gets its
        // arguments in the engine's layout.
        unsafe {
            p.set_transform.call(
                q_p,
                &[&shape as *const Transform3D as sys::GDExtensionConstTypePtr],
                std::ptr::null_mut(),
            );
            p.set_max.call(
                o_p,
                &[&one as *const i64 as sys::GDExtensionConstTypePtr],
                std::ptr::null_mut(),
            );
            p.shape_into.call(
                space_p,
                &[
                    &objs[0] as *const sys::GDExtensionObjectPtr as sys::GDExtensionConstTypePtr,
                    &objs[1] as *const sys::GDExtensionObjectPtr as sys::GDExtensionConstTypePtr,
                ],
                &mut hit as *mut sys::GDExtensionBool as sys::GDExtensionTypePtr,
            );
        }
        Some(hit == 0)
    })
}

/// See SoldierBody.prone_room_held.
fn prone_room_held(slot: usize, room: bool) -> bool {
    TABLE.with_borrow_mut(|t| {
        let m = &mut t.men[slot];
        m.prone_pose = Some(m.prone_ask);
        m.prone_clear = room;
        m.prone_check_t = 0.2;
    });
    room
}

/// See SoldierBody.carry (`room`: prone_room; `over`: over or round a barrier
/// he goes on as he is, up or down, see Man::keeps_cover).
#[allow(clippy::too_many_arguments)]
fn carry(
    slot: usize,
    moving: bool,
    pinned: bool,
    shifting: bool,
    sector: bool,
    dry: bool,
    settling: bool,
    over: bool,
    time: f64,
    room: impl Fn() -> i32,
) -> i32 {
    if settling {
        return -1;
    }
    let chosen = with_squads(time, |t| {
        let m = &t.men[slot];
        if moving {
            let post = if m.move_mode == 0 && m.suppression > PINS_NOBODY || pinned {
                POST_CROUCH
            } else {
                POST_STAND
            };
            let shoot = m.move_mode == 0 && !shifting;
            return Ok(Some((post, shoot, m.at_cover_now)));
        }
        let (post, shoot) = match m.show_cover_type {
            COV_LOW if m.at_cover_now && m.show_cover_h <= 0.0 && !m.mounted => {
                // (in the trees or a fold of ground: nothing to get behind)
                (if pinned { POST_PRONE } else { POST_CROUCH }, true)
            }
            COV_LOW | COV_LEAN if m.at_cover_now => {
                if !over {
                    return Ok(None);
                }
                let post = if m.show_cover_type == COV_LEAN {
                    POST_STAND
                } else {
                    over_post(m.show_cover_h, m.show_peek)
                };
                let low = pinned && post == POST_STAND;
                (if low { POST_CROUCH } else { post }, m.show_peek)
            }
            COV_HIDE if m.at_cover_now => (POST_CROUCH, true),
            _ => {
                let post = if pinned {
                    POST_PRONE
                } else if m.suppression > 5.0 || m.sees_any || t.squad_fights(m, time)? {
                    if m.suppression > 35.0 {
                        POST_PRONE
                    } else {
                        POST_CROUCH
                    }
                } else if sector {
                    if m.show_mg {
                        POST_PRONE
                    } else {
                        POST_CROUCH
                    }
                } else {
                    POST_STAND
                };
                // (pinned flat in the open, now and then he lifts his head)
                let beat = (time + f64::from(m.eid % 13) * 0.37) % 4.0;
                (post, !pinned || beat < 1.3)
            }
        };
        Ok(Some(if m.hit_dirt_t > 0.0 {
            (POST_PRONE, false, m.at_cover_now)
        } else {
            (post, shoot, m.at_cover_now)
        }))
    });
    let Some((mut post, shoot, at_cover)) = chosen else {
        return -1;
    };
    if post != POST_STAND && !dry {
        return -1;
    }
    let mut out = if shoot { CARRY_SHOOT } else { 0 };
    if post == POST_PRONE {
        let backs_off = !at_cover || pinned; // (Soldier._prepare_prone)
        match room() {
            1 => {
                if backs_off {
                    out |= CARRY_PRONE_ASKED;
                }
            }
            0 if !backs_off => post = POST_CROUCH,
            _ => return -1,
        }
    }
    TABLE.with_borrow(|t| {
        let m = &t.men[slot];
        let ground = m.at_cover_now && m.show_cover_type == COV_LOW && m.show_cover_h <= 0.0;
        if m.show_peek && (moving || ground) {
            out |= CARRY_DOWN;
        }
        if m.show_blind && moving {
            out |= CARRY_SIGHTED;
        }
    });
    out | post
}

/// Whether a man has room to lie down where he stands (Soldier._room_for_prone):
/// as his last look had it while it holds (prone_room), else a new look. -1 if
/// there's no query to look with yet.
fn room_to_lie(slot: usize, space: &Gd<Object>) -> i32 {
    match prone_room(slot) {
        -1 => prone_room_at(slot, space).map_or(-1, |r| i32::from(prone_room_held(slot, r))),
        held => held,
    }
}

/// The battle as run_men's caller has it this tick.
struct Now<'a> {
    dt: f64,
    time: f64,
    /// TerrainMap.heights_rev, whether there are hills, and Water.version
    /// (-1: no water)
    ground_rev: i64,
    hilly: bool,
    water: i64,
    /// the squares doors are in (World.door_cells)
    doors: &'a VarDictionary,
    /// PhysicsDirectSpaceState3D
    space: &'a Gd<Object>,
}

impl Stand {
    /// The ground may have changed under him since he had its height.
    fn ground_moved(&self, now: &Now) -> bool {
        self.ground_rev != now.ground_rev && (now.hilly || now.time > self.ground_t)
    }
}

/// One tick of a man standing his ground (Man::standing): what
/// Soldier.sim_after_upkeep does for him, sum for sum, short of what only his
/// script can do. Answers MEN_TICK with nothing changed when it's not for
/// here at all; MEN_WEAPON when his script has to carry on from his weapon
/// (Soldier.sim_from_weapon); MEN_WRITE with what's to be written back; or
/// MEN_DONE.
/// `begun`: his script has run the start of this tick, down to how long his
/// fight tick covers and his stepping aside for others; and where he stood as
/// it began.
fn stand(slot: usize, now: &Now, begun: Option<(f64, Vector3)>) -> i64 {
    let (dt, time) = (now.dt, now.time);
    struct Plan {
        me: Gd<Node3D>,
        /// which way he turns, and how fast (0: he doesn't)
        way: Vector3,
        rate: f64,
        pinned: bool,
        fight_dt: f64,
    }
    let plan = TABLE.with_borrow_mut(|t| {
        let m = &t.men[slot];
        let s = m.stand;
        if s.marches
            || (m.every_now == 0 && begun.is_none())
            || m.needs_script(dt)
            || m.moving
            || m.mounted
            || m.hesit_t > 0.0
            || m.vaulting
            || (s.bits & STAND_CROWDED != 0 && m.posture_now != POST_PRONE && begun.is_none())
            || s.water != now.water
            || s.ground_moved(now)
        {
            return None;
        }
        let me = m.me.clone()?;
        let from = me.get_position();
        if from != s.at {
            return None;
        }
        // which way he turns (Soldier._fight_tick_work)
        let (mut way, mut rate) = (Vector3::ZERO, 0.0);
        let since = time - m.last_shot_now;
        if m.at_cover_now && m.show_cover_n != Vector3::ZERO {
            if s.bits & STAND_CREEPS != 0 {
                return None;
            }
            if since > 1.0 && m.show_cover_type != COV_LEAN && !(m.show_peek && t.marked(m)?) {
                (way, rate) = (m.show_cover_n, 5.0);
            }
        } else if since > 1.2
            && !(m.at_cover_now && m.show_cover_type != COV_NONE)
            && !t.marked(m)?
        {
            (way, rate) = (s.sector, 3.0);
        }
        let pinned = t.pinned(m)?;
        let m = &mut t.men[slot];
        m.stood_from = begun.map_or(from, |b| b.1);
        let fight_dt = begun.map(|b| b.0).unwrap_or_else(|| {
            m.think_t -= dt;
            m.take_fight_dt(dt, m.every_now)
        });
        Some(Plan {
            me,
            way,
            rate,
            pinned,
            fight_dt,
        })
    });
    let Some(mut plan) = plan else {
        return MEN_TICK;
    };
    let fights = plan.fight_dt > 0.0;
    let mut down = false;
    if fights {
        // (_settle_y_work)
        let (mut at, floor) = TABLE.with_borrow(|t| {
            let s = &t.men[slot].stand;
            (s.at, s.floor)
        });
        let from = f64::from(at.y);
        if from != floor {
            at.y = (from + (floor - from) * (1.0 - (-plan.fight_dt * 8.0).exp())) as f32;
            if f64::from(at.y) != from {
                plan.me.set_position(at);
                TABLE.with_borrow_mut(|t| t.men[slot].stand.at = at);
            }
        }
        // (_face)
        let w = plan.way;
        if plan.rate > 0.0 && w.x * w.x + w.y * w.y + w.z * w.z >= 0.0001 {
            let mut r = plan.me.get_rotation();
            let yaw = (-f64::from(w.x)).atan2(-f64::from(w.z));
            let k = 1.0 - (-plan.fight_dt * plan.rate).exp();
            r.y = lerp_angle(f64::from(r.y), yaw, k) as f32;
            plan.me.set_rotation(r);
        }
        let over = TABLE.with_borrow(|t| {
            let m = &t.men[slot];
            m.keeps_cover(
                plan.fight_dt,
                time,
                plan.pinned,
                t.covers(m, time),
                t.marked(m),
            )
        });
        let carried = carry(
            slot,
            false,
            plan.pinned,
            false,
            true,
            true,
            false,
            over,
            time,
            || room_to_lie(slot, now.space),
        );
        let done = TABLE.with_borrow_mut(|t| {
            let m = &t.men[slot];
            let post = carried & 7;
            if carried < 0
                || (carried & CARRY_PRONE_ASKED != 0 && m.stand.bits & STAND_PRONE_WAIT != 0)
                || (post == POST_STAND && m.stamina < 0.3)
                || (m.reload_now > 0.0 && m.reload_now - plan.fight_dt <= 0.0)
            {
                return false;
            }
            if carried & CARRY_SHOOT != 0 && t.may_shoot(m, plan.fight_dt, time) {
                return false;
            }
            let m = &mut t.men[slot];
            m.fire_now -= plan.fight_dt;
            if m.reload_now > 0.0 {
                m.reload_now -= plan.fight_dt;
            }
            if over {
                m.peek_now -= plan.fight_dt;
            }
            m.posture = post;
            true
        });
        if !done {
            TABLE.with_borrow_mut(|t| t.men[slot].rest_dt = plan.fight_dt);
            return MEN_WEAPON;
        }
        down = carried & CARRY_DOWN != 0;
    }
    close(slot, now, plan.me.get_position(), fights, down, false)
}

/// The end of a man's tick that ran here (Soldier._posture_sanity, _push_own):
/// `at` is where he stands now, `fights` whether his fight tick ran, `down` and
/// `sighted` as CARRY_*. Answers MEN_DONE, or MEN_WRITE and what changed.
fn close(slot: usize, now: &Now, at: Vector3, fights: bool, down: bool, sighted: bool) -> i64 {
    let (dt, time) = (now.dt, now.time);
    let prone = TABLE.with_borrow_mut(|t| {
        let m = &mut t.men[slot];
        if !fights {
            m.posture = m.posture_now;
        }
        if m.posture == POST_PRONE {
            m.prone_check_t -= dt;
        }
        m.posture == POST_PRONE
    });
    // (-1, no query held: his posture can't have been let through to here)
    let no_room = prone && room_to_lie(slot, now.space) == 0;
    TABLE.with_borrow_mut(|t| {
        let m = &mut t.men[slot];
        let moving = m.stand.marches || m.stand.bits & STAND_STEPPED != 0;
        if no_room {
            m.posture = POST_CROUCH;
        }
        m.cover_type = m.show_cover_type;
        m.fire_t = m.fire_now;
        m.reload_t = m.reload_now;
        m.peek_t = m.peek_now;
        m.last_shot_t = m.last_shot_now;
        m.at_cover = m.at_cover_now;
        m.peek_up = m.show_peek && !down;
        m.blind = m.show_blind && !sighted;
        m.cover_up = m.show_cover_h > 0.0;
        m.act = if fights {
            m.choose_act(if moving { OWN_ACT_MOVING } else { 0 }, time)
        } else {
            m.act_now
        };
        m.x = f64::from(at.x);
        m.z = f64::from(at.z);
        m.check_posture(dt, at, if prone { OWN_ROOM_ASKED } else { 0 });
        m.motion = pace_of(at - m.stood_from, dt);
        if m.posture == m.posture_now && m.act == m.act_now && !down && !sighted {
            return MEN_DONE;
        }
        let holds = m.posture | m.act << 3 | i32::from(down) << 11 | i32::from(sighted) << 12;
        MEN_WRITE | i64::from(holds) << (MEN_HOLDS - MEN_WHAT)
    })
}

/// `gone` in a tick of `dt` as a speed, up to 15 m/s (Soldier.motion_velocity),
/// in a Vector3's floats.
fn pace_of(gone: Vector3, dt: f64) -> Vector3 {
    let mut v = gone / dt.max(0.001) as f32;
    let l = (v.x * v.x + v.y * v.y + v.z * v.z).sqrt();
    if l > 15.0 {
        v /= l;
        v *= 15.0;
    }
    v
}

/// World.door_cell
fn door_cell(p: Vector3) -> Vector2i {
    let cell = |v: f32| (f64::from(v) / DOOR_CELL).floor() as i32;
    Vector2i::new(cell(p.x), cell(p.z))
}

/// Whether he's on a cell of water or shallows at `p` (Soldier._on_water_cell);
/// None with no ground held.
fn wet(p: Vector3) -> Option<bool> {
    GROUND.with_borrow(|g| g.as_ref().and_then(|v| v.bind().wet(p)))
}

/// One tick of a man on the move, on no way to cover (Man::standing,
/// Stand::marches), as `stand` is for one at a halt. Answers what stand does,
/// or MEN_WALKED when it's for his script to act on what his step came to, or
/// MEN_WEAPON_MOVING.
fn march(slot: usize, now: &Now) -> i64 {
    let (dt, time) = (now.dt, now.time);
    let plan = TABLE.with_borrow_mut(|t| {
        let m = &t.men[slot];
        if m.every_now == 0 || m.needs_script(dt) || !m.moving || m.mounted || m.hesit_t > 0.0 {
            return None;
        }
        let pinned = t.pinned(m)?;
        let me = m.me.clone()?;
        let from = me.get_position();
        if now.water >= 0 && wet(from) != Some(false) {
            return None;
        }
        // (a door in his way is one listed under the square he stands on; with
        // none there his look for one is over: Soldier._move_tick_work)
        let looks = time > m.door_t && !now.doors.is_empty();
        if looks && now.doors.contains_key(&door_cell(from).to_variant()) {
            return None;
        }
        let m = &mut t.men[slot];
        m.stood_from = from;
        m.think_t -= dt;
        m.rest_dt = m.take_fight_dt(dt, m.every_now);
        m.posture = m.posture_now;
        let flags =
            if m.pending { WALK_PENDING } else { 0 } | if m.backwards { WALK_BACKWARDS } else { 0 };
        let step = (m.path_i, flags, m.speed(time), m.stand.base_y, m.gy, m.gy_t);
        Some((me, pinned, m.rest_dt, m.vaulting, looks, step))
    });
    let Some((me, pinned, fight_dt, vaulting, looks, (path_i, flags, speed, base_y, gy, gy_t))) =
        plan
    else {
        return MEN_TICK;
    };
    if fight_dt <= 0.0 {
        return close(slot, now, me.get_position(), false, false, false);
    }
    let walked = walk(slot, path_i, flags, fight_dt, speed, time, base_y, gy, gy_t);
    if looks && walked & WALKED_VAULT_SET != 0 {
        // (he got as far as the step: he has looked)
        TABLE.with_borrow_mut(|t| t.men[slot].door_t = time + DOOR_LOOK);
    }
    let vaults = walked & WALKED_VAULT_SET != 0 && (walked & WALKED_VAULTING != 0) != vaulting;
    if walked & 7 != WALKED_TRUE || vaults || walked & WALKED_SLIDE != 0 {
        TABLE.with_borrow_mut(|t| t.men[slot].walked = walked);
        return MEN_WALKED;
    }
    TABLE.with_borrow_mut(|t| {
        let m = &mut t.men[slot];
        if walked & WALKED_PATH_I != 0 {
            m.path_i = walked >> 8; // (short of the end: he's still moving)
        }
        if walked & WALKED_FLOOR != 0 {
            m.gy = m.floor_y;
            m.gy_rev = -1;
        }
    });
    let at = me.get_position();
    let dry = now.water < 0 || wet(at) == Some(false);
    let room = || prone_room(slot); // (never asked: he's on his feet)
    let carried = carry(
        slot, true, pinned, false, true, dry, false, false, time, room,
    );
    let done = TABLE.with_borrow_mut(|t| {
        let m = &t.men[slot];
        if carried < 0
            || (m.reload_now > 0.0 && m.reload_now - fight_dt <= 0.0)
            || (carried & CARRY_SHOOT != 0 && t.may_shoot(m, fight_dt, time))
        {
            return false;
        }
        let m = &mut t.men[slot];
        m.fire_now -= fight_dt;
        if m.reload_now > 0.0 {
            m.reload_now -= fight_dt;
        }
        m.posture = carried & 7;
        true
    });
    if !done {
        return MEN_WEAPON_MOVING;
    }
    close(
        slot,
        now,
        at,
        true,
        carried & CARRY_DOWN != 0,
        carried & CARRY_SIGHTED != 0,
    )
}

/// SoldierBody.walk.
#[allow(clippy::too_many_arguments)]
fn walk(
    slot: usize,
    path_i: i64,
    flags: i32,
    dt: f64,
    speed: f64,
    time: f64,
    base_y: f64,
    gy: f64,
    gy_t: f64,
) -> i64 {
    let mut pi = path_i;
    // the route's bookkeeping
    let start = TABLE.with_borrow_mut(|t| {
        let m = &mut t.men[slot];
        if m.hesit_t > 0.0 {
            m.hesit_t -= dt;
            return Err(WALKED_TRUE);
        }
        let pts = m.path.as_ref().map_or(&[][..], |p| p.as_slice());
        let n = pts.len() as i64;
        if flags & WALK_PENDING != 0 && pi >= n {
            return Err(WALKED_PATH_WAIT);
        }
        if pi >= n {
            return Err(WALKED_FALSE);
        }
        let Some(me) = m.me.clone() else {
            return Err(WALKED_SCRIPTS);
        };
        let pos = me.get_position();
        m.stuck_t += dt;
        if m.stuck_t > 3.0 {
            if f64::from(flat_len(pos - m.stuck_p)) < 0.8 && m.slide_t <= 0.0 {
                return Err(WALKED_STUCK);
            }
            m.stuck_t = 0.0;
            m.stuck_p = pos;
        }
        let at = |i: i64| pts.get(i as usize).copied();
        Ok((
            me,
            pos,
            n,
            at(pi),
            at(pi + 1),
            pts[(n - 1) as usize],
            m.life,
            m.mounted,
        ))
    });
    let (mut me, pos, n, here, after, last, life, mounted) = match start {
        Ok(v) => v,
        Err(code) => return code,
    };
    let mut to = flat(here.unwrap_or(last) - pos);
    let mut d = f64::from(flat_len(to));
    let mut moved_on = 0;
    if d < 0.3 {
        pi += 1;
        moved_on = WALKED_PATH_I | pi << 8;
        if pi >= n {
            return moved_on
                | if flags & WALK_PENDING != 0 {
                    WALKED_TRUE
                } else {
                    WALKED_ARRIVED
                };
        }
        to = flat(after.unwrap_or(last) - pos);
        d = f64::from(flat_len(to));
        if d < 0.001 {
            return moved_on | WALKED_TRUE;
        }
    }
    let df = d as f32;
    let dir = Vector3::new(to.x / df, to.y / df, to.z / df);
    // what the scripts must walk: a door, trench works or trench ground
    // (The held ground and its cells are read through the thread's own
    // handle, borrowed, rather than a new one taken and dropped each
    // step. No script is asked anything while it's borrowed, and none a
    // step asks changes which ground is held: World._soldiers_tick sets
    // it before the men's ticks and clears it after.)
    let first = GROUND.with_borrow(|g| {
        let ground = g.as_ref()?.bind();
        let cells = ground.nav()?;
        let k = {
            let c = cells.bind();
            if !c.ready() {
                return None;
            }
            c.kind_at(pos)
        };
        if flags & WALK_DOORS != 0 || ground.trench_works(pos) {
            return None;
        }
        match ground.look(pos, pos + dir * 0.4) {
            Some(l) if !l.trench_near => Some((l, k, ground.hilly())),
            _ => None,
        }
    });
    let Some((look, kind, hilly)) = first else {
        return moved_on | WALKED_SCRIPTS;
    };
    let vaulting = kind == NAV_LOW
        && life == LIFE_ALIVE
        && me
            .call("_barrier_ahead", &[dir.to_variant()])
            .try_to::<bool>()
            .unwrap_or(false);
    let mut out = moved_on | WALKED_VAULT_SET | if vaulting { WALKED_VAULTING } else { 0 };
    let mut mul = 1.0;
    if kind == NAV_SLOW {
        mul = 0.3;
    } else if vaulting {
        mul = 0.7;
    }
    TABLE.with_borrow_mut(|t| {
        let m = &mut t.men[slot];
        if m.slide_t > 0.0 {
            m.slide_t -= dt;
            mul = 1.3;
        }
        m.last_dir = dir;
    });
    mul *= look.foot_mul;
    let step = d.min(speed * mul * dt);
    let mut next = pos + dir * step as f32;
    // (-1: no cells held, which can't be after the look above)
    let stepped = GROUND.with_borrow(|g| {
        g.as_ref()
            .and_then(|v| {
                v.bind()
                    .nav()
                    .map(|c| c.bind().step(pos, next, false, false))
            })
            .unwrap_or(-1)
    });
    let ok = match stepped {
        -1 => return out | WALKED_SCRIPTS,
        0 => false,
        1 => true,
        _ => me
            .call("_step_ok", &[next.to_variant()])
            .try_to::<bool>()
            .unwrap_or(false),
    };
    if !ok {
        return out | WALKED_BLOCKED;
    }
    let floor_y = if hilly || time > gy_t {
        let found = if hilly {
            let lent = GROUND.with_borrow(|g| g.as_ref().is_some_and(|v| v.bind().lent()));
            if !lent {
                me.call("_lend_heights", &[]);
            }
            GROUND.with_borrow(|g| g.as_ref().and_then(|v| v.bind().height(next)))
        } else {
            None
        };
        if let Some(y) = found {
            out |= WALKED_FLOOR;
            y
        } else {
            me.set_position(next);
            me.call("_ground", &[]).try_to::<f64>().unwrap_or(gy)
        }
    } else {
        gy
    };
    let ty = base_y + (if vaulting { 0.5 } else { 0.0 }) + floor_y;
    let y = f64::from(next.y);
    next.y = (y + (ty - y) * (1.0 - (-dt * 12.0).exp())) as f32;
    me.set_position(next);
    if flags & WALK_BACKWARDS == 0 {
        if mounted {
            me.call(
                "_face",
                &[dir.to_variant(), dt.to_variant(), 10.0.to_variant()],
            );
        } else {
            // (_face; a step's way is never too short to face)
            let mut r = me.get_rotation();
            let yaw = (-f64::from(dir.x)).atan2(-f64::from(dir.z));
            r.y = lerp_angle(f64::from(r.y), yaw, 1.0 - (-dt * 10.0).exp()) as f32;
            me.set_rotation(r);
        }
    }
    // slide into cover when dashing under fire
    TABLE.with_borrow_mut(|t| {
        let m = &mut t.men[slot];
        m.floor_y = floor_y;
        if flags & WALK_COVER != 0
            && m.move_mode >= 1
            && pi == n - 1
            && m.slide_t <= 0.0
            && time > m.slide_cd
        {
            let rem = f64::from(flat_len(last - next));
            if rem < 2.4 && rem > 1.2 && m.suppression > 10.0 {
                m.slide_t = 0.45;
                out |= WALKED_SLIDE;
                m.slide_cd = time + 4.0;
            }
        }
    });
    out | WALKED_TRUE
}

/// Frees a handle's row when the handle goes (unless the table is busy just
/// then: the row is left unused).
fn free_row(row: Row, men: bool) {
    let _ = TABLE.try_with(|t| {
        if let Ok(mut t) = t.try_borrow_mut() {
            let t = &mut *t;
            if men {
                t.join(row.slot, None); // (off his squad's roll)
            } else if let Some(owner) = t.squads[row.slot].owner {
                t.squad_slots.remove(&owner);
            }
            let (gen, free) = if men {
                (&mut t.men_gen, &mut t.free_men)
            } else {
                (&mut t.squads_gen, &mut t.free_squads)
            };
            gen[row.slot] = gen[row.slot].wrapping_add(1);
            free.push(row.slot);
            if men {
                let eid = t.men[row.slot].eid;
                if t.by_eid.get(&eid) == Some(&row.slot) {
                    t.by_eid.remove(&eid);
                }
                let m = &mut t.men[row.slot];
                m.me = None;
                m.path = None;
                m.mark_node = None;
                m.view.let_go();
            }
        }
    });
}

/// Lets go of what the table holds of the engine's (the men's nodes and
/// routes, the ground, the query for room to lie down), before the engine
/// goes.
pub(crate) fn let_go_of_the_engine() {
    let _ = PRONE.try_with(|p| {
        if let Ok(mut p) = p.try_borrow_mut() {
            *p = None;
        }
    });
    let _ = GROUND.try_with(|g| {
        if let Ok(mut g) = g.try_borrow_mut() {
            *g = None;
        }
    });
    let _ = TABLE.try_with(|t| {
        if let Ok(mut t) = t.try_borrow_mut() {
            for m in t.men.iter_mut() {
                m.me = None;
                m.path = None;
                m.mark_node = None;
                m.view.let_go();
            }
        }
    });
}

const POST_LEAN_L: i32 = 3;
const POST_LEAN_R: i32 = 4;
const COVER_PRONE_MAX: f64 = 0.62; // Cover.PRONE_MAX
const COVER_KNEEL_MAX: f64 = 1.12; // Cover.KNEEL_MAX

/// The posture for fighting over a barrier `h` high, up or down behind it
/// (Soldier._over_post).
fn over_post(h: f64, up: bool) -> i32 {
    if h < COVER_PRONE_MAX || (h < COVER_KNEEL_MAX && !up && h < 0.8) {
        POST_PRONE
    } else if h < COVER_KNEEL_MAX || !up {
        POST_CROUCH
    } else {
        POST_STAND
    }
}

/// What shows of the man in this row to a man looking at him
/// (Soldier.exposed_points, sum for sum in a Vector3's floats, its heights
/// summed in double as GDScript's floats are): one or two points, or None if
/// his row has gone or he has no node.
pub(crate) fn shown_points(row: Row) -> Option<([Vector3; 2], usize)> {
    TABLE.with_borrow(|t| {
        if t.men_gen[row.slot] != row.gen {
            return None;
        }
        let m = &t.men[row.slot];
        let p = m.me.as_ref()?.get_position();
        let up = |h: f64| p + Vector3::new(0.0, h as f32, 0.0);
        let one = |v: Vector3| Some(([v, v], 1));
        let two = |a: Vector3, b: Vector3| Some(([a, b], 2));
        if m.life == LIFE_DOWNED || m.life == LIFE_DEAD {
            return one(up(0.22));
        }
        let h = m.show_cover_h;
        // Soldier._over: at a low barrier with some height, on no gun
        if m.at_cover_now && m.show_cover_type == COV_LOW && h > 0.0 && !m.mounted {
            if m.show_peek && !m.show_blind {
                // only his head and shoulders show over the top
                let top = p + m.show_cover_n * 0.1;
                return two(
                    top + Vector3::new(0.0, (h + 0.1) as f32, 0.0),
                    top + Vector3::new(0.0, (h + 0.26) as f32, 0.0),
                );
            }
            if m.posture_now == POST_PRONE {
                return one(up(0.22));
            }
            if (COVER_PRONE_MAX..COVER_KNEEL_MAX).contains(&h) {
                return two(up(h - 0.34), up(h - 0.16));
            }
        }
        match m.posture_now {
            POST_CROUCH if m.mounted && m.show_nest => two(up(1.15), up(1.35)),
            POST_CROUCH => two(up(0.8), up(1.05)),
            POST_PRONE => one(up(0.25)),
            POST_LEAN_L | POST_LEAN_R => one(p + m.show_lean * 0.65 + Vector3::new(0.0, 1.45, 0.0)),
            _ => two(up(1.3), up(1.6)),
        }
    })
}

/// What the target search asks of a man, by his entity id: his row, where
/// he stands (his node's place), his life, when he last fired, whether he
/// has left the battle and whether he's a machine gunner. None if no live
/// row has that id or he has no node.
pub(crate) struct Contact {
    pub(crate) row: Row,
    pub(crate) pos: Vector3,
    pub(crate) life: i32,
    pub(crate) last_shot: f64,
    pub(crate) gone: bool,
    pub(crate) is_mg: bool,
    pub(crate) me: Gd<Node3D>,
}

pub(crate) fn man_by_eid(eid: i32) -> Option<Contact> {
    TABLE.with_borrow(|t| {
        let &slot = t.by_eid.get(&eid)?;
        let m = &t.men[slot];
        if m.eid != eid {
            return None;
        }
        let me = m.me.clone()?;
        Some(Contact {
            row: Row {
                slot,
                gen: t.men_gen[slot],
            },
            pos: me.get_position(),
            life: m.life,
            last_shot: m.last_shot_now,
            gone: m.gone,
            is_mg: m.show_mg,
            me,
        })
    })
}

/// Who a snapshot record is of, and what decides which side gets it.
pub(crate) struct WireMan {
    pub(crate) eid: i32,
    pub(crate) team: i32,
    pub(crate) vis_mask: i32,
}

/// Entity.put_ang: a bearing in 16 bits (Godot's wrapf to one turn first).
fn wire_angle(a: f64) -> u16 {
    let turn = std::f64::consts::TAU;
    let mut a = a - turn * (a / turn).floor();
    if (a - turn).abs() < 0.00001 * turn {
        a = 0.0;
    }
    (a / turn * 65535.0) as i64 as u16
}

/// A share of 0 to 1, in a byte.
fn wire_share(v: f64) -> u8 {
    (v.clamp(0.0, 1.0) * 255.0) as u8
}

/// Soldier.write_state for each of these men (slots as for upkeep_all),
/// from his row: byte for byte what the script writes. He stands where his
/// node does.
pub(crate) fn with_wire_men(slots: &[i32], mut f: impl FnMut(WireMan, &[u8; 31])) {
    TABLE.with_borrow(|t| {
        for &slot in slots {
            let m = &t.men[slot as usize];
            let Some(me) = m.me.as_ref().filter(|e| !m.gone && e.is_instance_valid()) else {
                continue;
            };
            let pos = me.get_position();
            let mut w = [0u8; 31];
            w[0..4].copy_from_slice(&pos.x.to_le_bytes());
            w[4..8].copy_from_slice(&pos.y.to_le_bytes());
            w[8..12].copy_from_slice(&pos.z.to_le_bytes());
            let yaw = wire_angle(f64::from(me.get_rotation().y));
            w[12..14].copy_from_slice(&yaw.to_le_bytes());
            w[14] = m.life as u8;
            w[15] = m.posture_now as u8;
            w[16] = m.act_now as u8;
            w[17] = m.flags as u8;
            w[18] = if m.life == LIFE_ALIVE {
                wire_share(m.hp / m.max_hp.max(1.0))
            } else {
                wire_share(m.bleed / m.bleed_max.max(1.0))
            };
            w[19..21].copy_from_slice(&(m.sid as u16).to_le_bytes());
            w[21] = m.vis_mask as u8;
            w[22] = m.suppression as i64 as u8;
            w[23] = if m.ammo_full < 0.0 {
                255
            } else {
                wire_share(f64::from(m.mag + m.reserve) / m.ammo_full)
            };
            w[24] = m.team as u8;
            w[25] = m.doing as u8;
            w[26..30].copy_from_slice(&(m.doing_ent as u32).to_le_bytes());
            // (Soldier.cov_code)
            w[30] = if !m.at_cover_now || m.show_cover_h <= 0.0 || m.mounted || m.moving {
                0
            } else {
                let h = (m.show_cover_h / 0.04).round().clamp(1.0, 63.0) as u8;
                h | if m.show_blind { 2 } else { 1 } << 6
            };
            let man = WireMan {
                eid: m.eid,
                team: m.team,
                vis_mask: m.vis_mask,
            };
            f(man, &w);
        }
    });
}

/// One squad's row in the table; the Squad holds it for life.
#[derive(GodotClass)]
#[class(base=RefCounted)]
pub struct SquadBody {
    base: Base<RefCounted>,
    row: Row,
    #[var(get = get_cover_fire_until, set = set_cover_fire_until)]
    cover_fire_until: PhantomVar<f64>,
    #[var(get = get_pin_at, set = set_pin_at)]
    pin_at: PhantomVar<f64>,
    #[var(get = get_combat_t, set = set_combat_t)]
    combat_t: PhantomVar<f64>,
    #[var(get = get_combat, set = set_combat)]
    combat: PhantomVar<bool>,
    #[var(get = get_routed, set = set_routed)]
    routed: PhantomVar<bool>,
    #[var(get = get_middle_t, set = set_middle_t)]
    middle_t: PhantomVar<f64>,
}

#[godot_api]
impl IRefCounted for SquadBody {
    fn init(base: Base<RefCounted>) -> Self {
        Self {
            base,
            row: TABLE.with_borrow_mut(|t| t.add_squad()),
            cover_fire_until: PhantomVar::default(),
            pin_at: PhantomVar::default(),
            combat_t: PhantomVar::default(),
            combat: PhantomVar::default(),
            routed: PhantomVar::default(),
            middle_t: PhantomVar::default(),
        }
    }
}

impl Drop for SquadBody {
    fn drop(&mut self) {
        free_row(self.row, false);
    }
}

row_api!(SquadBody, squads, [
    cover_fire_until, get_cover_fire_until, set_cover_fire_until: f64;
    pin_at, get_pin_at, set_pin_at: f64;
    combat_t, get_combat_t, set_combat_t: f64;
    combat, get_combat, set_combat: bool;
    routed, get_routed, set_routed: bool;
    middle_t, get_middle_t, set_middle_t: f64;
]
    /// The man leading it (none: nobody).
    #[func]
    fn set_leader(&mut self, man: Option<Gd<SoldierBody>>) {
        let slot = self.row.slot;
        let row = man.map(|m| m.bind().row);
        TABLE.with_borrow_mut(|t| t.squads[slot].leader = row);
    }

    /// Where its covering fire goes (Squad.cover_fire_pos).
    #[func]
    fn set_cover_fire_pos(&mut self, pos: Vector3) {
        let slot = self.row.slot;
        TABLE.with_borrow_mut(|t| {
            let s = &mut t.squads[slot];
            s.cover_fire_x = f64::from(pos.x);
            s.cover_fire_z = f64::from(pos.z);
        });
    }

    #[constant]
    const SHORTLIST: i32 = 4;

    /// Which of a squad's contacts (Squad._tp_pos, _tp_t) it has had word of
    /// in the last `max_age` seconds and within `reach` of `origin` on the
    /// ground, by their places in its lists, the nearest first (those as far
    /// off as each other in the lists' order). For a sector check keep
    /// just the first four: three threats and a spare if one has fallen.
    #[func]
    fn nearest_contacts(
        at: PackedVector3Array,
        seen: PackedFloat64Array,
        origin: Vector3,
        now: f64,
        max_age: f64,
        reach: f64,
        shortlist: bool,
    ) -> PackedInt32Array {
        let (ox, oz) = (f64::from(origin.x), f64::from(origin.z));
        let candidates = at.as_slice().iter()
            .zip(seen.as_slice())
            .enumerate()
            .filter_map(|(i, (p, t))| {
                if now - t > max_age {
                    return None;
                }
                let (dx, dz) = (f64::from(p.x) - ox, f64::from(p.z) - oz);
                let d2 = dx * dx + dz * dz;
                (d2 <= reach * reach).then_some((d2, i as i32))
            });
        if shortlist {
            let mut best = [(f64::INFINITY, i32::MAX); Self::SHORTLIST as usize];
            let mut len = 0;
            for candidate in candidates {
                if candidate >= best[best.len() - 1] {
                    continue;
                }
                let mut i = len.min(best.len() - 1);
                while i > 0 && candidate < best[i - 1] {
                    best[i] = best[i - 1];
                    i -= 1;
                }
                best[i] = candidate;
                len = (len + 1).min(best.len());
            }
            return best[..len].iter().map(|&(_, i)| i).collect();
        }
        let mut near: Vec<_> = candidates.collect();
        near.sort_unstable_by(|a, b| a.0.total_cmp(&b.0).then(a.1.cmp(&b.1)));
        near.iter().map(|&(_, i)| i).collect()
    }

    /// The squad to ask when the copy is out of date.
    #[func]
    fn set_owner(&mut self, owner: Gd<Object>) {
        let slot = self.row.slot;
        let id = owner.instance_id();
        TABLE.with_borrow_mut(|t| {
            t.squads[slot].owner = Some(id);
            t.squad_slots.insert(id, slot);
        });
    }

    /// Where its middle is this tick (Squad.centroid); `alone`: with nobody
    /// left to take it from.
    #[func]
    fn middle(&self, time: f64, alone: Vector3) -> Vector3 {
        let slot = self.row.slot;
        TABLE.with_borrow_mut(|t| t.middle(slot, time, alone))
    }

    /// How many of `squads` (the Squads of its side, itself among them) have
    /// their middle within `reach` of `at` on the ground, not routed and with
    /// someone still standing, up to three. A squad's middle is worked out
    /// when it thinks, twice a second, and that one does here: only a middle
    /// older than a second is worked out again. (Working out every squad's
    /// each tick was 0.1 ms of it with 480 men.)
    #[func]
    fn friends_near(&self, squads: VarArray, at: Vector3, reach: f64, time: f64) -> i32 {
        let me = self.row.slot;
        TABLE.with_borrow_mut(|t| {
            let mut n = 0;
            for squad in squads.iter_shared() {
                let id = squad.object_id_unchecked();
                let Some(&o) = id.and_then(|id| t.squad_slots.get(&id)) else {
                    continue;
                };
                if o == me || t.squads[o].routed || !t.men_of(o).any(|m| m.life == LIFE_ALIVE) {
                    continue;
                }
                let kept = &t.squads[o];
                let c = if (0.0..=1.0).contains(&(time - kept.middle_t)) {
                    kept.middle
                } else {
                    t.middle(o, time, Vector3::ZERO)
                };
                if f64::from(flat_len(c - at)) < reach {
                    n += 1;
                    if n == 3 {
                        break;
                    }
                }
            }
            n
        })
    }
);

/// One soldier's row in the table, and his part of the per-tick upkeep the
/// world runs over all its men at once (upkeep_all): the upkeep at the top
/// of Soldier.sim, and settling a man with nothing to do this tick (as
/// Soldier._settled_tick did) without calling into GDScript at all. The
/// Soldier holds it for life.
#[derive(GodotClass)]
#[class(base=RefCounted)]
pub struct SoldierBody {
    base: Base<RefCounted>,
    pub(crate) row: Row,
    #[var(get = get_doing_t, set = set_doing_t)]
    doing_t: PhantomVar<f64>,
    #[var(get = get_suppression, set = set_suppression)]
    suppression: PhantomVar<f64>,
    #[var(get = get_say_cd, set = set_say_cd)]
    say_cd: PhantomVar<f64>,
    #[var(get = get_hit_dirt_t, set = set_hit_dirt_t)]
    hit_dirt_t: PhantomVar<f64>,
    #[var(get = get_think_t, set = set_think_t)]
    think_t: PhantomVar<f64>,
    #[var(get = get_prone_check_t, set = set_prone_check_t)]
    prone_check_t: PhantomVar<f64>,
    #[var(get = get_stamina, set = set_stamina)]
    stamina: PhantomVar<f64>,
    #[var(get = get_quiet_dt, set = set_quiet_dt)]
    quiet_dt: PhantomVar<f64>,
    #[var(get = get_quiet_n, set = set_quiet_n)]
    quiet_n: PhantomVar<i32>,
    #[var(get = get_every_now, set = set_every_now)]
    every_now: PhantomVar<i32>,
    #[var(get = get_eid, set = set_eid)]
    eid: PhantomVar<i32>,
    #[var(get = get_frozen, set = set_frozen)]
    frozen: PhantomVar<bool>,
    #[var(get = get_selected, set = set_selected)]
    selected: PhantomVar<bool>,
    #[var(get = get_life, set = set_life)]
    life: PhantomVar<i32>,
    #[var(get = get_gone, set = set_gone)]
    gone: PhantomVar<bool>,
    #[var(get = get_posture, set = set_posture)]
    posture: PhantomVar<i32>,
    #[var(get = get_on_task, set = set_on_task)]
    on_task: PhantomVar<bool>,
    #[var(get = get_special, set = set_special)]
    special: PhantomVar<bool>,
    #[var(get = get_ctl, set = set_ctl)]
    ctl: PhantomVar<bool>,
    #[var(get = get_mounted, set = set_mounted)]
    mounted: PhantomVar<bool>,
    #[var(get = get_riding, set = set_riding)]
    riding: PhantomVar<bool>,
    #[var(get = get_moving, set = set_moving)]
    moving: PhantomVar<bool>,
    #[var(get = get_proning, set = set_proning)]
    proning: PhantomVar<bool>,
    #[var(get = get_has_target, set = set_has_target)]
    has_target: PhantomVar<bool>,
    #[var(get = get_has_forced, set = set_has_forced)]
    has_forced: PhantomVar<bool>,
    #[var(get = get_sees_any, set = set_sees_any)]
    sees_any: PhantomVar<bool>,
    #[var(get = get_sees_no_mark, set = set_sees_no_mark)]
    sees_no_mark: PhantomVar<bool>,
    #[var(get = get_vaulting, set = set_vaulting)]
    vaulting: PhantomVar<bool>,
    #[var(get = get_gunner, set = set_gunner)]
    gunner: PhantomVar<bool>,
    #[var(get = get_reach, set = set_reach)]
    reach: PhantomVar<f64>,
    #[var(get = get_dazed_t, set = set_dazed_t)]
    dazed_t: PhantomVar<f64>,
    #[var(get = get_dive_t, set = set_dive_t)]
    dive_t: PhantomVar<f64>,
    #[var(get = get_act_t, set = set_act_t)]
    act_t: PhantomVar<f64>,
    #[var(get = get_flinch_t, set = set_flinch_t)]
    flinch_t: PhantomVar<f64>,
    #[var(get = get_reload_t, set = set_reload_t)]
    reload_t: PhantomVar<f64>,
    #[var(get = get_fire_t, set = set_fire_t)]
    fire_t: PhantomVar<f64>,
    #[var(get = get_peek_t, set = set_peek_t)]
    peek_t: PhantomVar<f64>,
    #[var(get = get_peek_up, set = set_peek_up)]
    peek_up: PhantomVar<bool>,
    #[var(get = get_door_wait, set = set_door_wait)]
    door_wait: PhantomVar<f64>,
    #[var(get = get_slide_t, set = set_slide_t)]
    slide_t: PhantomVar<f64>,
    #[var(get = get_cf_until, set = set_cf_until)]
    cf_until: PhantomVar<f64>,
    #[var(get = get_last_shot_t, set = set_last_shot_t)]
    last_shot_t: PhantomVar<f64>,
    #[var(get = get_supp_t, set = set_supp_t)]
    supp_t: PhantomVar<f64>,
    #[var(get = get_near_d2, set = set_near_d2)]
    near_d2: PhantomVar<f64>,
    #[var(get = get_at_cover, set = set_at_cover)]
    at_cover: PhantomVar<bool>,
    #[var(get = get_cover_type, set = set_cover_type)]
    cover_type: PhantomVar<i32>,
    #[var(get = get_cover_mat, set = set_cover_mat)]
    cover_mat: PhantomVar<i32>,
    #[var(get = get_nerve, set = set_nerve)]
    nerve: PhantomVar<f64>,
    #[var(get = get_strain, set = set_strain)]
    strain: PhantomVar<f64>,
    #[var(get = get_disc, set = set_disc)]
    disc: PhantomVar<f64>,
    #[var(get = get_act, set = set_act)]
    act: PhantomVar<i32>,
    #[var(get = get_move_mode, set = set_move_mode)]
    move_mode: PhantomVar<i32>,
    #[var(get = get_work, set = set_work)]
    work: PhantomVar<i32>,
    #[var(get = get_mag, set = set_mag)]
    mag: PhantomVar<i32>,
    #[var(get = get_reserve, set = set_reserve)]
    reserve: PhantomVar<i32>,
    #[var(get = get_ammo_low, set = set_ammo_low)]
    ammo_low: PhantomVar<i32>,
    #[var(get = get_blind, set = set_blind)]
    blind: PhantomVar<bool>,
    #[var(get = get_cover_up, set = set_cover_up)]
    cover_up: PhantomVar<bool>,
    #[var(get = get_flags, set = set_flags)]
    flags: PhantomVar<i32>,
    #[var(get = get_team, set = set_team)]
    team: PhantomVar<i32>,
    #[var(get = get_posture_now, set = set_posture_now)]
    posture_now: PhantomVar<i32>,
    #[var(get = get_show_peek, set = set_show_peek)]
    show_peek: PhantomVar<bool>,
    #[var(get = get_show_blind, set = set_show_blind)]
    show_blind: PhantomVar<bool>,
    #[var(get = get_show_cover_type, set = set_show_cover_type)]
    show_cover_type: PhantomVar<i32>,
    #[var(get = get_show_cover_h, set = set_show_cover_h)]
    show_cover_h: PhantomVar<f64>,
    #[var(get = get_show_cover_n, set = set_show_cover_n)]
    show_cover_n: PhantomVar<Vector3>,
    #[var(get = get_show_lean, set = set_show_lean)]
    show_lean: PhantomVar<Vector3>,
    #[var(get = get_show_nest, set = set_show_nest)]
    show_nest: PhantomVar<bool>,
    #[var(get = get_show_mg, set = set_show_mg)]
    show_mg: PhantomVar<bool>,
    #[var(get = get_at_cover_now, set = set_at_cover_now)]
    at_cover_now: PhantomVar<bool>,
    #[var(get = get_last_shot_now, set = set_last_shot_now)]
    last_shot_now: PhantomVar<f64>,
    #[var(get = get_hesit_t, set = set_hesit_t)]
    hesit_t: PhantomVar<f64>,
    #[var(get = get_stuck_t, set = set_stuck_t)]
    stuck_t: PhantomVar<f64>,
    #[var(get = get_stuck_p, set = set_stuck_p)]
    stuck_p: PhantomVar<Vector3>,
    #[var(get = get_slide_cd, set = set_slide_cd)]
    slide_cd: PhantomVar<f64>,
    #[var(get = get_last_dir, set = set_last_dir)]
    last_dir: PhantomVar<Vector3>,
    #[var(get = get_act_now, set = set_act_now)]
    act_now: PhantomVar<i32>,
    #[var(get = get_hp, set = set_hp)]
    hp: PhantomVar<f64>,
    #[var(get = get_max_hp, set = set_max_hp)]
    max_hp: PhantomVar<f64>,
    #[var(get = get_bleed, set = set_bleed)]
    bleed: PhantomVar<f64>,
    #[var(get = get_bleed_max, set = set_bleed_max)]
    bleed_max: PhantomVar<f64>,
    #[var(get = get_sid, set = set_sid)]
    sid: PhantomVar<i32>,
    #[var(get = get_vis_mask, set = set_vis_mask)]
    vis_mask: PhantomVar<i32>,
    #[var(get = get_doing, set = set_doing)]
    doing: PhantomVar<i32>,
    #[var(get = get_doing_ent, set = set_doing_ent)]
    doing_ent: PhantomVar<i64>,
    #[var(get = get_ammo_full, set = set_ammo_full)]
    ammo_full: PhantomVar<f64>,
    #[var(get = get_fire_now, set = set_fire_now)]
    fire_now: PhantomVar<f64>,
    #[var(get = get_reload_now, set = set_reload_now)]
    reload_now: PhantomVar<f64>,
    #[var(get = get_peek_now, set = set_peek_now)]
    peek_now: PhantomVar<f64>,
    #[var(get = get_motion, set = set_motion)]
    motion: PhantomVar<Vector3>,
    #[var(get = get_path_i, set = set_path_i)]
    path_i: PhantomVar<i64>,
    #[var(get = get_pending, set = set_pending)]
    pending: PhantomVar<bool>,
    #[var(get = get_backwards, set = set_backwards)]
    backwards: PhantomVar<bool>,
    #[var(get = get_door_t, set = set_door_t)]
    door_t: PhantomVar<f64>,
    #[var(get = get_gy, set = set_gy)]
    gy: PhantomVar<f64>,
    #[var(get = get_gy_t, set = set_gy_t)]
    gy_t: PhantomVar<f64>,
    #[var(get = get_gy_rev, set = set_gy_rev)]
    gy_rev: PhantomVar<i64>,
    #[var(get = get_no_los_till, set = set_no_los_till)]
    no_los_till: PhantomVar<f64>,
    #[var(get = get_walked, set = set_walked)]
    walked: PhantomVar<i64>,
    #[var(get = get_stood_from, set = set_stood_from)]
    stood_from: PhantomVar<Vector3>,
    #[var(get = get_deploys, set = set_deploys)]
    deploys: PhantomVar<bool>,
    #[var(get = get_standing, set = set_standing)]
    standing: PhantomVar<bool>,
    #[var(get = get_rest_dt, set = set_rest_dt)]
    rest_dt: PhantomVar<f64>,
}

#[godot_api]
impl IRefCounted for SoldierBody {
    fn init(base: Base<RefCounted>) -> Self {
        Self {
            base,
            row: TABLE.with_borrow_mut(|t| t.add_man()),
            doing_t: PhantomVar::default(),
            suppression: PhantomVar::default(),
            say_cd: PhantomVar::default(),
            hit_dirt_t: PhantomVar::default(),
            think_t: PhantomVar::default(),
            prone_check_t: PhantomVar::default(),
            stamina: PhantomVar::default(),
            quiet_dt: PhantomVar::default(),
            quiet_n: PhantomVar::default(),
            every_now: PhantomVar::default(),
            eid: PhantomVar::default(),
            frozen: PhantomVar::default(),
            selected: PhantomVar::default(),
            life: PhantomVar::default(),
            gone: PhantomVar::default(),
            posture: PhantomVar::default(),
            on_task: PhantomVar::default(),
            special: PhantomVar::default(),
            ctl: PhantomVar::default(),
            mounted: PhantomVar::default(),
            riding: PhantomVar::default(),
            moving: PhantomVar::default(),
            proning: PhantomVar::default(),
            has_target: PhantomVar::default(),
            has_forced: PhantomVar::default(),
            sees_any: PhantomVar::default(),
            sees_no_mark: PhantomVar::default(),
            vaulting: PhantomVar::default(),
            gunner: PhantomVar::default(),
            reach: PhantomVar::default(),
            dazed_t: PhantomVar::default(),
            dive_t: PhantomVar::default(),
            act_t: PhantomVar::default(),
            flinch_t: PhantomVar::default(),
            reload_t: PhantomVar::default(),
            fire_t: PhantomVar::default(),
            peek_t: PhantomVar::default(),
            peek_up: PhantomVar::default(),
            door_wait: PhantomVar::default(),
            slide_t: PhantomVar::default(),
            cf_until: PhantomVar::default(),
            last_shot_t: PhantomVar::default(),
            supp_t: PhantomVar::default(),
            near_d2: PhantomVar::default(),
            at_cover: PhantomVar::default(),
            cover_type: PhantomVar::default(),
            cover_mat: PhantomVar::default(),
            nerve: PhantomVar::default(),
            strain: PhantomVar::default(),
            disc: PhantomVar::default(),
            act: PhantomVar::default(),
            move_mode: PhantomVar::default(),
            work: PhantomVar::default(),
            mag: PhantomVar::default(),
            reserve: PhantomVar::default(),
            ammo_low: PhantomVar::default(),
            blind: PhantomVar::default(),
            cover_up: PhantomVar::default(),
            flags: PhantomVar::default(),
            team: PhantomVar::default(),
            posture_now: PhantomVar::default(),
            show_peek: PhantomVar::default(),
            show_blind: PhantomVar::default(),
            show_cover_type: PhantomVar::default(),
            show_cover_h: PhantomVar::default(),
            show_cover_n: PhantomVar::default(),
            show_lean: PhantomVar::default(),
            show_nest: PhantomVar::default(),
            show_mg: PhantomVar::default(),
            at_cover_now: PhantomVar::default(),
            last_shot_now: PhantomVar::default(),
            hesit_t: PhantomVar::default(),
            stuck_t: PhantomVar::default(),
            stuck_p: PhantomVar::default(),
            slide_cd: PhantomVar::default(),
            last_dir: PhantomVar::default(),
            act_now: PhantomVar::default(),
            hp: PhantomVar::default(),
            max_hp: PhantomVar::default(),
            bleed: PhantomVar::default(),
            bleed_max: PhantomVar::default(),
            sid: PhantomVar::default(),
            vis_mask: PhantomVar::default(),
            doing: PhantomVar::default(),
            doing_ent: PhantomVar::default(),
            ammo_full: PhantomVar::default(),
            fire_now: PhantomVar::default(),
            reload_now: PhantomVar::default(),
            peek_now: PhantomVar::default(),
            motion: PhantomVar::default(),
            path_i: PhantomVar::default(),
            pending: PhantomVar::default(),
            backwards: PhantomVar::default(),
            door_t: PhantomVar::default(),
            gy: PhantomVar::default(),
            gy_t: PhantomVar::default(),
            gy_rev: PhantomVar::default(),
            no_los_till: PhantomVar::default(),
            walked: PhantomVar::default(),
            stood_from: PhantomVar::default(),
            deploys: PhantomVar::default(),
            standing: PhantomVar::default(),
            rest_dt: PhantomVar::default(),
        }
    }
}

impl Drop for SoldierBody {
    fn drop(&mut self) {
        free_row(self.row, true);
    }
}

row_api!(SoldierBody, men, [
    doing_t, get_doing_t, set_doing_t: f64;
    suppression, get_suppression, set_suppression: f64;
    say_cd, get_say_cd, set_say_cd: f64;
    hit_dirt_t, get_hit_dirt_t, set_hit_dirt_t: f64;
    think_t, get_think_t, set_think_t: f64;
    prone_check_t, get_prone_check_t, set_prone_check_t: f64;
    stamina, get_stamina, set_stamina: f64;
    quiet_dt, get_quiet_dt, set_quiet_dt: f64;
    quiet_n, get_quiet_n, set_quiet_n: i32;
    every_now, get_every_now, set_every_now: i32;
    frozen, get_frozen, set_frozen: bool;
    selected, get_selected, set_selected: bool;
    life, get_life, set_life: i32;
    gone, get_gone, set_gone: bool;
    posture, get_posture, set_posture: i32;
    on_task, get_on_task, set_on_task: bool;
    special, get_special, set_special: bool;
    ctl, get_ctl, set_ctl: bool;
    mounted, get_mounted, set_mounted: bool;
    riding, get_riding, set_riding: bool;
    moving, get_moving, set_moving: bool;
    proning, get_proning, set_proning: bool;
    has_target, get_has_target, set_has_target: bool;
    has_forced, get_has_forced, set_has_forced: bool;
    sees_any, get_sees_any, set_sees_any: bool;
    sees_no_mark, get_sees_no_mark, set_sees_no_mark: bool;
    vaulting, get_vaulting, set_vaulting: bool;
    gunner, get_gunner, set_gunner: bool;
    reach, get_reach, set_reach: f64;
    dazed_t, get_dazed_t, set_dazed_t: f64;
    dive_t, get_dive_t, set_dive_t: f64;
    act_t, get_act_t, set_act_t: f64;
    flinch_t, get_flinch_t, set_flinch_t: f64;
    reload_t, get_reload_t, set_reload_t: f64;
    fire_t, get_fire_t, set_fire_t: f64;
    peek_t, get_peek_t, set_peek_t: f64;
    peek_up, get_peek_up, set_peek_up: bool;
    door_wait, get_door_wait, set_door_wait: f64;
    slide_t, get_slide_t, set_slide_t: f64;
    cf_until, get_cf_until, set_cf_until: f64;
    last_shot_t, get_last_shot_t, set_last_shot_t: f64;
    supp_t, get_supp_t, set_supp_t: f64;
    near_d2, get_near_d2, set_near_d2: f64;
    at_cover, get_at_cover, set_at_cover: bool;
    cover_type, get_cover_type, set_cover_type: i32;
    cover_mat, get_cover_mat, set_cover_mat: i32;
    nerve, get_nerve, set_nerve: f64;
    strain, get_strain, set_strain: f64;
    disc, get_disc, set_disc: f64;
    act, get_act, set_act: i32;
    move_mode, get_move_mode, set_move_mode: i32;
    work, get_work, set_work: i32;
    mag, get_mag, set_mag: i32;
    reserve, get_reserve, set_reserve: i32;
    ammo_low, get_ammo_low, set_ammo_low: i32;
    blind, get_blind, set_blind: bool;
    cover_up, get_cover_up, set_cover_up: bool;
    flags, get_flags, set_flags: i32;
    team, get_team, set_team: i32;
    posture_now, get_posture_now, set_posture_now: i32;
    show_peek, get_show_peek, set_show_peek: bool;
    show_blind, get_show_blind, set_show_blind: bool;
    show_cover_type, get_show_cover_type, set_show_cover_type: i32;
    show_cover_h, get_show_cover_h, set_show_cover_h: f64;
    show_cover_n, get_show_cover_n, set_show_cover_n: Vector3;
    show_lean, get_show_lean, set_show_lean: Vector3;
    show_nest, get_show_nest, set_show_nest: bool;
    show_mg, get_show_mg, set_show_mg: bool;
    at_cover_now, get_at_cover_now, set_at_cover_now: bool;
    last_shot_now, get_last_shot_now, set_last_shot_now: f64;
    hesit_t, get_hesit_t, set_hesit_t: f64;
    stuck_t, get_stuck_t, set_stuck_t: f64;
    stuck_p, get_stuck_p, set_stuck_p: Vector3;
    slide_cd, get_slide_cd, set_slide_cd: f64;
    last_dir, get_last_dir, set_last_dir: Vector3;
    act_now, get_act_now, set_act_now: i32;
    hp, get_hp, set_hp: f64;
    max_hp, get_max_hp, set_max_hp: f64;
    bleed, get_bleed, set_bleed: f64;
    bleed_max, get_bleed_max, set_bleed_max: f64;
    sid, get_sid, set_sid: i32;
    vis_mask, get_vis_mask, set_vis_mask: i32;
    doing, get_doing, set_doing: i32;
    doing_ent, get_doing_ent, set_doing_ent: i64;
    ammo_full, get_ammo_full, set_ammo_full: f64;
    fire_now, get_fire_now, set_fire_now: f64;
    reload_now, get_reload_now, set_reload_now: f64;
    peek_now, get_peek_now, set_peek_now: f64;
    motion, get_motion, set_motion: Vector3;
    backwards, get_backwards, set_backwards: bool;
    door_t, get_door_t, set_door_t: f64;
    gy, get_gy, set_gy: f64;
    gy_t, get_gy_t, set_gy_t: f64;
    gy_rev, get_gy_rev, set_gy_rev: i64;
    walked, get_walked, set_walked: i64;
    no_los_till, get_no_los_till, set_no_los_till: f64;
    stood_from, get_stood_from, set_stood_from: Vector3;
    deploys, get_deploys, set_deploys: bool;
    standing, get_standing, set_standing: bool;
    rest_dt, get_rest_dt, set_rest_dt: f64;
]
    /// His snapshot record as the host sends it from his row (what
    /// Soldier.write_state writes), for checking one against the other.
    #[func]
    fn wire_state(slot: i32) -> PackedByteArray {
        let mut out = PackedByteArray::new();
        with_wire_men(&[slot], |_, whole| {
            out = PackedByteArray::from(whole.as_slice());
        });
        out
    }

    /// What shows of him to a man looking (shown_points): what
    /// Soldier.exposed_points gives, worked out from his row.
    #[func]
    fn shown(&self) -> PackedVector3Array {
        match shown_points(self.row) {
            Some((pts, n)) => pts[..n].iter().copied().collect(),
            None => PackedVector3Array::new(),
        }
    }

    /// His entity id (World._register sets it); the table finds his row by it.
    #[func]
    fn get_eid(&self) -> i32 {
        let slot = self.row.slot;
        TABLE.with_borrow(|t| t.men[slot].eid)
    }
    #[func]
    fn set_eid(&self, v: i32) {
        let slot = self.row.slot;
        TABLE.with_borrow_mut(|t| {
            let old = t.men[slot].eid;
            if t.by_eid.get(&old) == Some(&slot) {
                t.by_eid.remove(&old);
            }
            t.men[slot].eid = v;
            t.by_eid.insert(v, slot);
        });
    }

    /// Soldier._room_for_prone, the part without the physics: 1 if his last
    /// look for room to lie down holds (made under 0.2 s ago, prone_check_t,
    /// from where he stands now, to within Transform3D.is_equal_approx) and
    /// found room, 0 if it holds and found none, -1 if he must look again
    /// (prone_room_at).
    #[func]
    fn prone_room(&self) -> i32 {
        prone_room(self.row.slot)
    }

    /// The look prone_room asked for, in `space` (his world's
    /// PhysicsDirectSpaceState3D): the box a man needs to go down, from his
    /// knees to his outstretched arms, set 0.88 up and 0.1 forward of where
    /// he stands; true if it touches no cover (false if no query is held).
    #[func]
    fn prone_room_at(&self, space: Gd<Object>) -> bool {
        prone_room_at(self.row.slot, &space).unwrap_or(false)
    }

    /// Keeps the look prone_room asked for (whether there was `room`) for
    /// 0.2 s, from where he stood; answers `room`.
    #[func]
    fn prone_room_held(&self, room: bool) -> bool {
        prone_room_held(self.row.slot, room)
    }

    /// The query every man's look for room to lie down asks (its box and
    /// mask set) and the result it fills: false if they aren't a
    /// PhysicsShapeQueryParameters3D and a PhysicsIntersectShapeResult3D or
    /// the engine lacks their methods.
    #[func]
    fn hold_prone(query: Gd<Object>, overlap: Gd<Object>) -> bool {
        if !query.is_class("PhysicsShapeQueryParameters3D")
            || !overlap.is_class("PhysicsIntersectShapeResult3D")
        {
            return false;
        }
        let (Some(set_transform), Some(set_max), Some(shape_into)) = (
            Bind::of("PhysicsShapeQueryParameters3D", "set_transform", 2952846383),
            Bind::of("PhysicsIntersectShapeResult3D", "set_max_intersections", 1286410249),
            Bind::of("PhysicsDirectSpaceState3D", "intersect_shape_into", 2386936143),
        ) else {
            return false;
        };
        PRONE.with_borrow_mut(|p| {
            *p = Some(ProneQuery {
                query,
                overlap,
                set_transform,
                set_max,
                shape_into,
            })
        });
        true
    }

    /// His row in the table, for the world's list of rows to run.
    #[func]
    fn slot(&self) -> i32 {
        self.row.slot as i32
    }

    /// What his own tick changes on nearly every tick, once at the end of it:
    /// `bits` packs at_cover, peek_up, vaulting, proning, blind and cover_up
    /// (OWN_*), and `pos` is where he stands. With OWN_END (at the end of his
    /// tick, `dt` its time) his posture is checked against how fast he went
    /// (Man::check_posture), after what he's doing is worked out if OWN_ACT
    /// asks for it (Man::choose_act, `time` the battle's clock): the result is his posture and act as they must
    /// be (posture | act << 8), or -1 when they stand.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn own(
        &self,
        posture: i32,
        cover_type: i32,
        cover_mat: i32,
        door_wait: f64,
        last_shot_t: f64,
        pos: Vector3,
        act: i32,
        bits: i32,
        dt: f64,
        time: f64,
    ) -> i32 {
        let slot = self.row.slot;
        TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[slot];
            m.posture = posture;
            m.cover_type = cover_type;
            m.cover_mat = cover_mat;
            m.peek_t = m.peek_now;
            m.fire_t = m.fire_now;
            m.reload_t = m.reload_now;
            m.door_wait = door_wait;
            m.last_shot_t = last_shot_t;
            m.act = act;
            m.at_cover = bits & OWN_AT_COVER != 0;
            m.peek_up = bits & OWN_PEEK_UP != 0;
            m.vaulting = bits & OWN_VAULTING != 0;
            m.proning = bits & OWN_PRONING != 0;
            m.blind = bits & OWN_BLIND != 0;
            m.cover_up = bits & OWN_COVER_UP != 0;
            m.x = f64::from(pos.x);
            m.z = f64::from(pos.z);
            if bits & OWN_END == 0 {
                return -1;
            }
            if bits & OWN_ACT != 0 {
                m.act = m.choose_act(bits, time);
            }
            m.standing = m.may_stand;
            m.may_stand = false;
            m.check_posture(dt, pos, bits);
            if m.posture == posture && m.act == act {
                -1
            } else {
                m.posture | m.act << 8
            }
        })
    }

    /// How he carries himself this fight tick, and whether he could fire
    /// from it: the choices Soldier._weapon_tick_work makes for a man on no
    /// stance order, no gun post and not heading for cover, sum for sum.
    /// `moving` he's on the move, `pinned` the fire about him pins him,
    /// `shifting` along a wall, `sector` he has one to watch, `dry` there is
    /// no water underfoot, `settling` he's backing off or settling into
    /// prone. Answers his posture and CARRY_* bits, or -1 when only the
    /// script can tell (over or round a barrier, water, a new look for room
    /// to lie down), with nothing changed.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn carry(
        &self,
        moving: bool,
        pinned: bool,
        shifting: bool,
        sector: bool,
        dry: bool,
        settling: bool,
        time: f64,
    ) -> i32 {
        let slot = self.row.slot;
        carry(slot, moving, pinned, shifting, sector, dry, settling, false, time, || prone_room(slot))
    }

    /// The pace his squad asks of him, until `until` (Soldier.set_pace).
    #[func]
    fn set_pace(&self, pace: f64, until: f64) {
        TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[self.row.slot];
            m.pace = pace;
            m.pace_until = until;
        });
    }

    /// The ground every man's walk() reads from now on (World.bind_ground).
    #[func]
    fn walk_on(ground: Option<Gd<GroundView>>) {
        GROUND.with_borrow_mut(|g| *g = ground);
    }

    /// The Soldier this body is (for walk()).
    #[func]
    fn set_me(&self, me: Option<Gd<Node3D>>) {
        let slot = self.row.slot;
        TABLE.with_borrow_mut(|t| t.men[slot].me = me);
    }

    /// His route, as Soldier.path is set.
    #[func]
    fn set_path(&self, path: PackedVector3Array) {
        self.on_his_way(|m| m.path = Some(path));
    }

    /// Where he keeps watch at a halt (Soldier._sector_dir), of a squad:
    /// `threats` are those his squad knows of, `rear` whether he covers its
    /// rear, `alone` as for SquadBody.middle. Vector3.INF with nothing worked
    /// out if he's further than `reach` from its middle.
    #[func]
    fn sector(
        &self,
        threats: VarArray,
        hold_pos: Vector3,
        hold_face: Vector3,
        rear: bool,
        time: f64,
        alone: Vector3,
        reach: f64,
    ) -> Vector3 {
        TABLE.with_borrow_mut(|t| {
            let m = &t.men[self.row.slot];
            let (Some(me), Some(squad)) = (m.me.as_ref(), m.squad) else {
                return hold_face;
            };
            let here = me.get_position();
            let squad = squad.slot;
            if reach.is_finite() {
                let d = here - t.middle(squad, time, alone);
                if f64::from(d.x * d.x + d.y * d.y + d.z * d.z) > reach * reach {
                    return Vector3::INF;
                }
            }
            // (Soldier._threat_dir)
            let mut d = Vector3::ZERO;
            for threat in threats.iter_shared() {
                d += unit(flat(threat.to::<Vector3>() - here));
            }
            let mut f = if f64::from((d.x * d.x + d.y * d.y + d.z * d.z).sqrt()) < 0.01 {
                hold_face
            } else {
                unit(d)
            };
            if threats.is_empty() {
                let watch = flat(hold_pos + hold_face * 40.0 - here);
                if f64::from(flat_len(watch)) >= 0.01 {
                    f = unit(watch);
                }
            }
            if rear {
                return -f;
            }
            let right = Vector3::new(-f.z, 0.0, f.x);
            let off = here - t.middle(squad, time, alone);
            let along = f64::from(off.x * right.x + off.y * right.y + off.z * right.z);
            let side = (along / 5.0).clamp(-1.0, 1.0);
            unit(f + right * side as f32 * 0.85)
        })
    }

    /// His target (Soldier.target): `man` if it's a man, `thing` if a vehicle
    /// or a structure, neither for anything else (his script looks at it).
    #[func]
    fn set_mark(&self, man: Option<Gd<SoldierBody>>, thing: Option<Gd<Node3D>>) {
        let row = man.map(|m| m.bind().row);
        TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[self.row.slot];
            m.mark = row;
            m.mark_node = thing;
        });
    }

    #[func]
    fn get_path_i(&self) -> i64 {
        TABLE.with_borrow(|t| t.men[self.row.slot].path_i)
    }

    #[func]
    fn set_path_i(&self, v: i64) {
        self.on_his_way(|m| m.path_i = v);
    }

    #[func]
    fn get_pending(&self) -> bool {
        TABLE.with_borrow(|t| t.men[self.row.slot].pending)
    }

    #[func]
    fn set_pending(&self, v: bool) {
        self.on_his_way(|m| m.pending = v);
    }

    /// Changes his route or where he is on it, and with that whether he's
    /// moving (Soldier.is_moving).
    fn on_his_way(&self, change: impl FnOnce(&mut Man)) {
        TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[self.row.slot];
            change(m);
            let n = m.path.as_ref().map_or(0, |p| p.len());
            m.moving = m.pending || m.path_i < n as i64;
        });
    }

    /// Soldier._move_tick_work: one tick of his walk along his route from
    /// `path_i`, as the script step did it, sum for sum (the points in
    /// single precision, as Vector3 is; the rest in double, as GDScript's
    /// floats are). He's moved and turned here. What only the scripts can do
    /// they're asked, with nothing of the table borrowed: whether a low wall
    /// is in his way (_barrier_ahead), a step the native cells can't decide
    /// (_step_ok), the ground's height when his is out of date and it isn't
    /// the open ground's (GroundView.height, else Soldier._ground;
    /// `gy` and `gy_t` are Soldier._gy and _gy_t) and his turn on a gun post
    /// (_face). Where the step needs more than that (a door may be in the
    /// way, trench works or trench ground near him, no ground held) it's
    /// handed back once the route's bookkeeping is done (WALKED_SCRIPTS:
    /// Soldier._walk_rest walks it). `flags` packs WALK_*; the answer is a
    /// WALKED_* with its bits.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn walk(
        &self,
        path_i: i64,
        flags: i32,
        dt: f64,
        speed: f64,
        time: f64,
        base_y: f64,
        gy: f64,
        gy_t: f64,
    ) -> i64 {
        walk(self.row.slot, path_i, flags, dt, speed, time, base_y, gy, gy_t)
    }

    /// The height of the ground his last step (walk) took him to: with
    /// WALKED_FLOOR, what Soldier._ground would have found there.
    #[func]
    fn floor_y(&self) -> f64 {
        let slot = self.row.slot;
        TABLE.with_borrow(|t| t.men[slot].floor_y)
    }

    #[func]
    fn set_squad(&self, squad: Option<Gd<SquadBody>>) {
        let slot = self.row.slot;
        let row = squad.map(|s| s.bind().row);
        TABLE.with_borrow_mut(|t| t.join(slot, row));
    }

    /// How often his fight tick runs: every tick (1), or every ALERT_EVERY
    /// or QUIET_EVERY ticks for a man with nothing to react to.
    #[func]
    fn fight_every(&self, time: f64) -> i32 {
        let slot = self.row.slot;
        with_squads(time, |t| t.every(&t.men[slot], time))
    }

    /// Most men coming out of upkeep are due only their fight tick. Check
    /// again at their turn: an earlier shot may have made one flinch. On
    /// -1 leave both clocks untouched for Soldier._alive's full path.
    #[func]
    fn ready_fight(&self, dt: f64) -> f64 {
        TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[self.row.slot];
            if m.every_now == 0 || m.needs_script(dt) {
                return -1.0;
            }
            m.think_t -= dt;
            m.take_fight_dt(dt, m.every_now)
        })
    }

    /// The time this tick's fight tick should cover: 0 to skip it.
    #[func]
    fn fight_dt(&self, dt: f64, time: f64) -> f64 {
        let slot = self.row.slot;
        with_squads(time, |t| {
            let m = &t.men[slot];
            let every = if m.every_now > 0 {
                m.every_now
            } else {
                t.every(m, time)?
            };
            let m = &mut t.men[slot];
            Ok(m.take_fight_dt(dt, every))
        })
    }

    /// One man's upkeep, as upkeep_all does it (bits: 1 his GDScript tick
    /// runs, 2 his "doing" label is due).
    #[func]
    fn upkeep_one(&self, dt: f64, time: f64) -> i32 {
        let slot = self.row.slot;
        let doing = TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[slot];
            (!m.frozen).then(|| m.upkeep(dt, time))
        });
        match doing {
            None => RUN as i32,
            Some(doing) => {
                let settled = with_squads(time, |t| t.settle(slot, dt, time));
                if settled {
                    return doing as i32;
                }
                TABLE.with_borrow_mut(|t| t.run(slot, dt));
                (doing | RUN) as i32
            }
        }
    }

    #[func]
    fn settled_tick(&self, dt: f64, time: f64) -> bool {
        let slot = self.row.slot;
        with_squads(time, |t| t.settle(slot, dt, time))
    }

    /// What shows of him at the end of his tick (Soldier.flags).
    #[func]
    fn finish_one(&self, time: f64) {
        let slot = self.row.slot;
        TABLE.with_borrow_mut(|t| t.finish(slot, time));
    }

    /// What shows of each man at the end of the tick, after every man's
    /// GDScript tick (slots as for upkeep_all).
    #[func]
    fn finish_all(slots: PackedInt32Array, time: f64) {
        TABLE.with_borrow_mut(|t| {
            for &slot in slots.as_slice() {
                t.finish(slot as usize, time);
            }
        });
    }

    /// The shade on the ground under the men `slots[from..to]`, as
    /// UnitShade._place_capsules worked it out a man at a time: from where
    /// the capsule count `n` stands, each man still there (`ids`: his
    /// instance, as gathered) and shown is a capsule in `at` and `size`,
    /// round on his feet, wider crouched or down, drawn out along him lying
    /// down or downed (by `shape.w`), with the box of cells it reaches in
    /// `bx`, till `shape.z` are placed. One whose shade can't reach the grid
    /// (its corner `origin`, `shape.x` cells of `shape.y` metres a side) is
    /// passed over. The sums are
    /// taken in the precision the script took them, so every capsule and
    /// box is the same to the bit. Answers [at, size, bx, n].
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn shade_capsules(
        slots: PackedInt32Array,
        ids: PackedInt64Array,
        from: i32,
        to: i32,
        origin: Vector2,
        shape: Vector4,
        man: Vector3,
        man_low: Vector3,
        mut at: PackedVector4Array,
        mut size: PackedVector4Array,
        mut bx: PackedInt32Array,
        n: i32,
    ) -> VarArray {
        let (ox, oz) = (origin.x as f64, origin.y as f64);
        let (grid, cell, max, half_prone) = (shape.x as i32, shape.y as f64, shape.z as i32, shape.w);
        let mut n = n;
        let far_x = ox + grid as f64 * cell;
        let far_z = oz + grid as f64 * cell;
        let last = grid - 1;
        let cell_of = |v: f64| ((v / cell).floor() as i64).clamp(0, last as i64) as i32;
        {
            let slots = slots.as_slice();
            let ids = ids.as_slice();
            let at = at.as_mut_slice();
            let size = size.as_mut_slice();
            let bx = bx.as_mut_slice();
            let to = (to.max(0) as usize).min(slots.len()).min(ids.len());
            TABLE.with_borrow(|t| {
                for k in (from.max(0) as usize)..to {
                    if n >= max || n as usize >= at.len() {
                        break;
                    }
                    let m = &t.men[slots[k] as usize];
                    let Some(e) = m.me.as_ref() else {
                        continue;
                    };
                    if !e.is_instance_valid() || e.instance_id().to_i64() != ids[k] || !e.is_visible() {
                        continue;
                    }
                    let p = e.get_position();
                    let mut half = Vector2::ZERO;
                    let mut sz = man;
                    if m.posture_now == POST_PRONE || m.life == LIFE_DOWNED {
                        let yaw = e.get_rotation().y as f64;
                        half = Vector2::new(yaw.sin() as f32, yaw.cos() as f32) * half_prone;
                        sz = man_low;
                    } else if m.posture_now == POST_CROUCH {
                        sz = man_low;
                    }
                    // (Vector2.length in single precision, as the script's)
                    let reach = (half.x * half.x + half.y * half.y).sqrt() as f64 + sz.x as f64 + sz.y as f64 * 1.8;
                    let (px, pz) = (p.x as f64, p.z as f64);
                    if px + reach < ox || pz + reach < oz || px - reach > far_x || pz - reach > far_z {
                        continue;
                    }
                    let i = n as usize;
                    at[i] = Vector4::new(p.x, p.z, half.x, half.y);
                    size[i] = Vector4::new(sz.x, sz.y, sz.z, 0.0);
                    bx[i * 4] = cell_of(px - reach - ox);
                    bx[i * 4 + 1] = cell_of(px + reach - ox);
                    bx[i * 4 + 2] = cell_of(pz - reach - oz);
                    bx[i * 4 + 3] = cell_of(pz + reach - oz);
                    n += 1;
                }
            });
        }
        let mut out = VarArray::new();
        out.push(&at.to_variant());
        out.push(&size.to_variant());
        out.push(&bx.to_variant());
        out.push(&n.to_variant());
        out
    }

    /// How many men of each of the two sides are alive (slots as for
    /// upkeep_all): the observer's balance of forces, counted from the rows
    /// in one call rather than from every man in script ten times a second.
    #[func]
    fn alive_by_side(slots: PackedInt32Array) -> PackedInt32Array {
        TABLE.with_borrow(|t| {
            let mut n = [0i32; 2];
            for &slot in slots.as_slice() {
                let m = &t.men[slot as usize];
                if m.life == LIFE_ALIVE && (m.team == 0 || m.team == 1) {
                    n[m.team as usize] += 1;
                }
            }
            PackedInt32Array::from(&n[..])
        })
    }

    /// The men who could stand in the ground's shade grid (UnitShade._gather),
    /// as their places in `slots` (slots as for upkeep_all): each still there
    /// and standing inside `lo`..`hi` (the grid and a margin, as the script
    /// compares them), not gone, dead or hidden, not riding, and on the ground
    /// (no more than `above` over the terrain's dug and cratered height, `dh`
    /// a grid of `dn` a side, `dres` to the metre, `h` half the map, as
    /// TerrainMap.deform_at reads it; an empty `dh` is flat ground), split
    /// into those within
    /// `near2` (squared) of the camera at `eye` and the rest, each in the
    /// army's order. The sums are taken in the precision the script took them
    /// (the ground in doubles, the distance in singles), so the same men land
    /// on the same side. Most of an army is off the grid, so the script looks
    /// only at these rather than at every man four times a second. Answers
    /// [near, later].
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn shade_split(
        slots: PackedInt32Array,
        lo: Vector2,
        hi: Vector2,
        eye: Vector3,
        near2: f64,
        dh: PackedFloat32Array,
        h: f64,
        dres: f64,
        dn: i64,
        above: f64,
    ) -> VarArray {
        let heights = dh.as_slice();
        let flat = heights.is_empty();
        TABLE.with_borrow(|t| {
            let mut near = PackedInt32Array::new();
            let mut later = PackedInt32Array::new();
            for (k, &slot) in slots.as_slice().iter().enumerate() {
                let m = &t.men[slot as usize];
                if m.gone || m.riding || m.life == LIFE_DEAD || m.life == LIFE_HIDDEN {
                    continue;
                }
                let Some(e) = m.me.as_ref() else {
                    continue;
                };
                if !e.is_instance_valid() {
                    continue;
                }
                let p = e.get_position();
                if p.x < lo.x || p.z < lo.y || p.x > hi.x || p.z > hi.y {
                    continue;
                }
                let ground = if flat {
                    0.0
                } else {
                    let fx = (p.x as f64 + h) * dres - 0.5;
                    let fz = (p.z as f64 + h) * dres - 0.5;
                    let x0 = (fx.floor() as i64).clamp(0, dn - 2);
                    let z0 = (fz.floor() as i64).clamp(0, dn - 2);
                    let tx = (fx - x0 as f64).clamp(0.0, 1.0);
                    let tz = (fz - z0 as f64).clamp(0.0, 1.0);
                    let i = (z0 * dn + x0) as usize;
                    let at = |j: usize| heights[j] as f64;
                    let lerp = |a: f64, b: f64, w: f64| a + (b - a) * w;
                    let a = lerp(at(i), at(i + 1), tx);
                    let b = lerp(at(i + dn as usize), at(i + dn as usize + 1), tx);
                    lerp(a, b, tz)
                };
                if p.y as f64 - ground > above {
                    continue;
                }
                let (dx, dy, dz) = (p.x - eye.x, p.y - eye.y, p.z - eye.z);
                let d2: f32 = dx * dx + dy * dy + dz * dz;
                if (d2 as f64) < near2 {
                    near.push(k as i32);
                } else {
                    later.push(k as i32);
                }
            }
            let mut out = VarArray::new();
            out.push(&near.to_variant());
            out.push(&later.to_variant());
            out
        })
    }

    /// The men alive and firing (F_SHOOTING in what shows of each), as their
    /// places in `slots` (slots as for upkeep_all), in order: what the
    /// minimap rings as the fighting, read from the rows in one call rather
    /// than from every man in script.
    #[func]
    fn firing(slots: PackedInt32Array) -> PackedInt32Array {
        TABLE.with_borrow(|t| {
            let mut out = PackedInt32Array::new();
            for (k, &slot) in slots.as_slice().iter().enumerate() {
                let m = &t.men[slot as usize];
                if m.life == LIFE_ALIVE && m.flags & F_SHOOTING != 0 {
                    out.push(k as i32);
                }
            }
            out
        })
    }

    /// The minimap's men, laid out as HudMinimap._draw_units laid them out a
    /// man at a time: for each man shown (his node visible, neither hidden
    /// nor dead), in the army's order, a dark square and his own over it,
    /// four corners each, with his colour (`team_c` by side, `white` picked
    /// out and a third larger, `neutral` with no side, faded when he's down).
    /// `xf` places the map, `kx` and `ky` its size, `half` and `metres` the
    /// battlefield's; `r` is a man's half width. The sums are taken in the
    /// precision the script took them, so every corner is the same to the
    /// bit. Answers [corners, colours, then for each man coming down by
    /// parachute: how many squares come before his canopy, where it is, its
    /// radius and his colour].
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn minimap_dots(
        slots: PackedInt32Array,
        xf: Transform2D,
        kx: f64,
        ky: f64,
        half: f64,
        metres: f64,
        r: f64,
        team_c: PackedColorArray,
        white: Color,
        neutral: Color,
        edge: Color,
    ) -> VarArray {
        let team_c = team_c.as_slice();
        let slots = slots.as_slice();
        let mut pts: Vec<Vector2> = Vec::with_capacity(slots.len() * 8);
        let mut cols: Vec<Color> = Vec::with_capacity(slots.len() * 8);
        let mut cuts: Vec<i32> = Vec::new();
        let mut canopy_at: Vec<Vector2> = Vec::new();
        let mut canopy_r: Vec<f64> = Vec::new();
        let mut canopy_c: Vec<Color> = Vec::new();
        // (Godot's Transform2D * Vector2, in single precision, in its order)
        let (a, b, o) = (xf.a, xf.b, xf.origin);
        fn square(pts: &mut Vec<Vector2>, cols: &mut Vec<Color>, at: Vector2, w: f64, c: Color) {
            let far = at + Vector2::new(w as f32, w as f32);
            pts.extend_from_slice(&[at, Vector2::new(far.x, at.y), far, Vector2::new(at.x, far.y)]);
            cols.extend_from_slice(&[c, c, c, c]);
        }
        TABLE.with_borrow(|t| {
            for &slot in slots {
                let m = &t.men[slot as usize];
                if m.life == LIFE_HIDDEN || m.life == LIFE_DEAD {
                    continue;
                }
                let Some(me) = m.me.as_ref() else {
                    continue;
                };
                if !me.is_visible() {
                    continue;
                }
                let mut rr = r;
                let mut c = if m.selected {
                    rr = r * 1.3;
                    white
                } else if m.team < 0 {
                    neutral
                } else {
                    team_c.get(m.team as usize).copied().unwrap_or(neutral)
                };
                if m.life == LIFE_DOWNED {
                    c.a = 0.55;
                }
                let sp = me.get_position();
                let v = Vector2::new(
                    ((sp.x as f64 + half) / metres * kx) as f32,
                    ((sp.z as f64 + half) / metres * ky) as f32,
                );
                let p = Vector2::new(a.x * v.x + b.x * v.y, a.y * v.x + b.y * v.y) + o;
                let e = rr + 0.9;
                square(&mut pts, &mut cols, p - Vector2::new(e as f32, e as f32), rr * 2.0 + 1.8, edge);
                square(&mut pts, &mut cols, p - Vector2::new(rr as f32, rr as f32), rr * 2.0, c);
                if m.act_now == ACT_CHUTE && m.life == LIFE_ALIVE {
                    cuts.push((pts.len() / 4) as i32);
                    canopy_at.push(p + Vector2::new(0.0, (-rr * 0.6) as f32));
                    canopy_r.push(rr * 2.6);
                    canopy_c.push(c);
                }
            }
        });
        let mut out = VarArray::new();
        out.push(&PackedVector2Array::from(pts.as_slice()).to_variant());
        out.push(&PackedColorArray::from(cols.as_slice()).to_variant());
        out.push(&PackedInt32Array::from(cuts.as_slice()).to_variant());
        out.push(&PackedVector2Array::from(canopy_at.as_slice()).to_variant());
        out.push(&PackedFloat64Array::from(canopy_r.as_slice()).to_variant());
        out.push(&PackedColorArray::from(canopy_c.as_slice()).to_variant());
        out
    }

    /// The men's part of the spatial hash and the sight search, built as
    /// World._rebuild_grid built it in script, in the same order (slots as
    /// for upkeep_all, `men` the Soldiers they belong to, in the same order).
    /// Where each man stands is read from him afresh; the rest is his row as
    /// his setters keep it. A man out of sight of everyone (hidden) is left
    /// out. Answers [men, x and z in pairs, sides, 1 for each (a soldier),
    /// then for each who can be seen: eid, side and 0, then x, z and how
    /// easily he is seen (0.7 lying still in cover with no shot fired for 8
    /// seconds, else 1), before the ground's concealment].
    #[func]
    fn grid_rows(slots: PackedInt32Array, men: VarArray, time: f64) -> VarArray {
        let slots = slots.as_slice();
        let n = slots.len().min(men.len());
        // (the men come across in runs, between one left out and the next:
        // taking each from one list, checking he is a Node3D and adding him
        // to the other cost more than reading where they all stand)
        let mut all = VarArray::new();
        all.extend_array(&men);
        let mut ents = VarArray::new();
        let mut run = 0;
        let mut keep = |from: usize, to: usize| {
            if from == 0 && to == all.len() {
                ents = all.clone();
            } else if from < to {
                ents.extend_array(&all.subarray_shallow(from..to, None));
            }
        };
        let mut xz: Vec<f64> = Vec::with_capacity(n * 2);
        let mut team: Vec<i32> = Vec::with_capacity(n);
        let mut meta: Vec<i32> = Vec::with_capacity(n * 3);
        let mut values: Vec<f64> = Vec::with_capacity(n * 3);
        TABLE.with_borrow(|t| {
            for (k, &slot) in slots.iter().enumerate().take(n) {
                let m = &t.men[slot as usize];
                // (his row holds the Soldier himself: no need to look at
                // what the list has for him)
                let me = (m.me.as_ref()).filter(|e| m.life != LIFE_HIDDEN && e.is_instance_valid());
                let Some(e) = me else {
                    keep(run, k);
                    run = k + 1;
                    continue;
                };
                let pos = e.get_position();
                xz.push(pos.x as f64);
                xz.push(pos.z as f64);
                team.push(m.team);
                if m.team >= 0
                    && (m.life == LIFE_ALIVE
                        || (m.life == LIFE_DOWNED && time - m.last_shot_now <= 2.0))
                {
                    let factor = if time - m.last_shot_now > 8.0
                        && !m.moving
                        && (m.at_cover_now || m.posture_now == POST_PRONE)
                    {
                        0.7
                    } else {
                        1.0
                    };
                    meta.extend_from_slice(&[m.eid, m.team, 0]);
                    values.extend_from_slice(&[pos.x as f64, pos.z as f64, factor]);
                }
            }
        });
        keep(run, n);
        let count = team.len();
        let mut out = VarArray::new();
        out.push(&ents.to_variant());
        out.push(&PackedFloat64Array::from(xz.as_slice()).to_variant());
        out.push(&PackedInt32Array::from(team.as_slice()).to_variant());
        out.push(&PackedByteArray::from(vec![1u8; count].as_slice()).to_variant());
        out.push(&PackedInt32Array::from(meta.as_slice()).to_variant());
        out.push(&PackedFloat64Array::from(values.as_slice()).to_variant());
        out
    }

    /// Every man's upkeep for this tick, in order, before any man's
    /// GDScript tick (slots: the men's rows, from slot()). What each has due
    /// is kept in his row for run_men.
    #[func]
    fn upkeep_all(slots: PackedInt32Array, dt: f64, time: f64) {
        let slots: Vec<usize> = slots.as_slice().iter().map(|&s| s as usize).collect();
        let mut k = 0;
        let mut kept = false; // man k's upkeep is done, his settling is not
        while k < slots.len() {
            // the men in turn, till one needs his squad to ask itself
            let ask = TABLE.with_borrow_mut(|t| {
                while k < slots.len() {
                    let slot = slots[k];
                    if !kept {
                        let m = &mut t.men[slot];
                        if m.frozen {
                            m.due = RUN;
                            k += 1;
                            continue;
                        }
                        m.due = m.upkeep(dt, time);
                        kept = true;
                    }
                    match t.settle(slot, dt, time) {
                        Err(sq) => return Some(sq),
                        Ok(settled) => {
                            if !settled {
                                t.men[slot].due |= RUN;
                                t.run(slot, dt);
                            }
                            kept = false;
                            k += 1;
                        }
                    }
                }
                None
            });
            match ask {
                Some(sq) => ask_squad(sq, time),
                None => break,
            }
        }
        PASS.set(slots);
    }

    /// Runs the ticks of the men upkeep_all was given, in their order from
    /// the one at `from`, as far as they can run here (stand), to the first
    /// who needs his script: the answer is his place in the list and what's
    /// to be done for him (MEN_*), or MEN_DONE past the last. The caller does
    /// it and asks again from the man after him (after MEN_DOING, from the
    /// same man). `ground_rev` is TerrainMap.heights_rev, `hilly` whether it
    /// has any hills, `water` Water.version (-1: none), `doors`
    /// World.door_cells, `space` the world's
    /// PhysicsDirectSpaceState3D.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn run_men(
        from: i64,
        dt: f64,
        time: f64,
        ground_rev: i64,
        hilly: bool,
        water: i64,
        doors: VarDictionary,
        space: Gd<Object>,
    ) -> i64 {
        let now = Now {
            dt,
            time,
            ground_rev,
            hilly,
            water,
            doors: &doors,
            space: &space,
        };
        let mut k = from as usize;
        loop {
            let Some(slot) = PASS.with_borrow(|p| p.get(k).copied()) else {
                return MEN_DONE << MEN_WHAT;
            };
            let (what, stands, marches) = TABLE.with_borrow_mut(|t| {
                let m = &mut t.men[slot];
                let what = if m.gone {
                    MEN_DONE
                } else if m.due & DOING_DUE != 0 {
                    m.due &= !DOING_DUE;
                    if m.label < 0 || m.plain_label() != Some(m.label) {
                        return (MEN_DOING, false, false);
                    }
                    MEN_DONE
                } else {
                    MEN_DONE
                };
                let what = if what != MEN_DONE || m.gone {
                    what
                } else if m.due & RUN != 0 {
                    MEN_TICK
                } else {
                    m.motion = Vector3::ZERO; // (settled: he stands where he stood)
                    MEN_DONE
                };
                let what = if what == MEN_TICK && m.standing && m.lies(&now) {
                    m.motion = Vector3::ZERO;
                    return (MEN_DONE, false, false);
                } else {
                    what
                };
                (what, m.standing, m.standing && m.stand.marches)
            });
            let what = match what {
                MEN_TICK if marches => march(slot, &now),
                MEN_TICK if stands => stand(slot, &now, None),
                _ => what,
            };
            if what != MEN_DONE {
                return k as i64 | what << MEN_WHAT;
            }
            k += 1;
        }
    }

    /// He's on the move, on no way to cover: from the end of this tick his
    /// ticks can run here (march).
    #[func]
    fn may_march(&self, caution: f64, base_y: f64) {
        TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[self.row.slot];
            m.may_stand = true;
            m.stand = Stand {
                caution,
                marches: true,
                base_y,
                ..Stand::default()
            };
        });
    }

    /// The rest of the tick his script has begun, from his fight tick (of
    /// `fight_dt`) on, he having `stood` there and `stepped` aside for others
    /// since or not, on the card it has just written him (may_stand): stand's
    /// answer, as run_men gives it but for his place. MEN_TICK: nothing done.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn fight_here(
        &self,
        fight_dt: f64,
        stood: Vector3,
        stepped: bool,
        dt: f64,
        time: f64,
        ground_rev: i64,
        hilly: bool,
        water: i64,
        doors: VarDictionary,
        space: Gd<Object>,
    ) -> i64 {
        let slot = self.row.slot;
        let now = Now {
            dt,
            time,
            ground_rev,
            hilly,
            water,
            doors: &doors,
            space: &space,
        };
        if stepped {
            TABLE.with_borrow_mut(|t| t.men[slot].stand.bits |= STAND_STEPPED);
        }
        let what = stand(slot, &now, Some((fight_dt, stood)));
        TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[slot];
            m.may_stand = false;
            m.standing = !stepped && what != MEN_TICK && what != MEN_WEAPON;
        });
        what
    }

    /// What players are shown he's doing (Man::label).
    #[func]
    fn set_label(&self, label: i32) {
        TABLE.with_borrow_mut(|t| t.men[self.row.slot].label = label);
    }

    /// He's dead and has settled where `at` says: his ticks need no script till
    /// `until` (his body's taken away) or something touches him (Man::lies).
    #[func]
    fn may_lie(&self, at: Vector3, ground_rev: i64, ground_t: f64, until: f64) {
        TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[self.row.slot];
            m.may_stand = true;
            m.stand = Stand {
                at,
                ground_rev,
                ground_t,
                lies_till: until,
                ..Stand::default()
            };
        });
    }

    /// He's at a halt on a war footing, standing where `at` says on dry
    /// ground: from the end of this tick his ticks can run here, till
    /// something changes (see Stand, whose fields these are, and stand).
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn may_stand(
        &self,
        at: Vector3,
        floor: f64,
        sector: Vector3,
        caution: f64,
        ground_rev: i64,
        ground_t: f64,
        water: i64,
        bits: i32,
        up_from: f64,
        up_supp: f64,
    ) {
        TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[self.row.slot];
            m.may_stand = true;
            m.stand = Stand {
                at,
                floor,
                sector,
                caution,
                ground_rev,
                ground_t,
                water,
                bits,
                up_from,
                up_supp,
                ..Stand::default()
            };
        });
    }
);

/// The box a man needs to lie down (Soldier._room_for_prone's query, its
/// shape and mask set by his script), the result it fills, and the engine's
/// methods for them, looked up once.
struct ProneQuery {
    query: Gd<Object>,
    overlap: Gd<Object>,
    set_transform: Bind,
    set_max: Bind,
    shape_into: Bind,
}

/// Godot's Math::is_equal_approx in single precision, `a` the one the
/// tolerance is taken from.
fn near_f(a: f32, b: f32) -> bool {
    if a == b {
        return true;
    }
    let mut tol = 0.00001_f32 * a.abs();
    if tol < 0.00001 {
        tol = 0.00001;
    }
    (a - b).abs() < tol
}

fn near_v(a: Vector3, b: Vector3) -> bool {
    near_f(a.x, b.x) && near_f(a.y, b.y) && near_f(a.z, b.z)
}

/// Transform3D.is_equal_approx, as GDScript asks it (`a` the receiver).
fn near_pose(a: &Transform3D, b: &Transform3D) -> bool {
    near_v(a.basis.rows[0], b.basis.rows[0])
        && near_v(a.basis.rows[1], b.basis.rows[1])
        && near_v(a.basis.rows[2], b.basis.rows[2])
        && near_v(a.origin, b.origin)
}

/// `pose * Transform3D(Basis.IDENTITY, at)`, sum for sum as the engine does
/// it: the basis is his own, the origin his basis applied to `at` (each row
/// dotted with it, x + y + z) plus his origin.
fn pose_at(pose: &Transform3D, at: Vector3) -> Transform3D {
    let r = &pose.basis.rows;
    let d = |v: Vector3| v.x * at.x + v.y * at.y + v.z * at.z;
    Transform3D {
        basis: pose.basis,
        origin: Vector3::new(d(r[0]), d(r[1]), d(r[2])) + pose.origin,
    }
}
