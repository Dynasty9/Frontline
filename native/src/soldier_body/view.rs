//! How each man is seen, a frame at a time: a client eases him towards where
//! the host last said he was, shows or hides him, and chooses between his own
//! model and the distant figure he shares with others. Most men are far off or
//! out of the picture and need nothing else, so their frame never reaches the
//! script (as Soldier._view_process, which still does the men close up). In a
//! battle this computer runs itself the same is done for the host, whose men
//! are drawn between their last two ticks rather than eased after snapshots.

use std::f64::consts::{PI, TAU};

use godot::builtin::math::ApproxEq;
use godot::classes::{Engine, Node3D};
use godot::prelude::*;

use super::{flat_len, lerp_angle, SoldierBody, LIFE_ALIVE, LIFE_DEAD, LIFE_HIDDEN, TABLE};

const ACT_DRAGGED: i32 = 12;
const ACT_CARRIED: i32 = 13;
const ACT_CHUTE: i32 = 37;
/// as Soldier._ACTS_NO_GROUND_SETTLE: DIVE, FLUNG, VAULT, CLIMB, ROPE
const ACTS_NO_GROUND_SETTLE: [i32; 5] = [15, 17, 14, 25, 38];
/// as Soldier.BODY_TURN_RATE
const BODY_TURN_RATE: f64 = TAU;
/// as Soldier._choose_view_lod: his own model this near, the shared figure
/// past the other (between them he keeps the one he has)
const LOD_NEAR: f64 = 80.0;
const LOD_FAR: f64 = 90.0;
/// As Soldier.VIEW_REACH.
const VIEW_REACH: f32 = 2.0;
/// as Soldier._corpse_resting
const CORPSE_LOOK: f64 = 0.4;

/// view_men()'s answer: a man's place in the list in the low bits, and from
/// VIEW_WHAT up what his script must do for him: his whole frame, nothing of
/// it done here; or the rest of it, from what he's drawn as on.
const VIEW_WHAT: i32 = 24;
const VIEW_WHOLE: i32 = 1;
const VIEW_DRAWN: i32 = 2;

/// What a man's frame keeps from one to the next (the Soldier's own fields of
/// these names read and write them here).
#[derive(Clone)]
pub(super) struct View {
    /// drawn as the shared distant figure, how much larger than life, and
    /// where the figure stands from his node
    pub(super) lod: bool,
    pub(super) scale: f64,
    pub(super) offset: Transform3D,
    /// how fast he's seen to go, and where he last was
    pub(super) speed: f64,
    pub(super) last: Vector3,
    /// in this side's sight
    shown: bool,
    /// where his body is drawn and the way it faces (not finite: nowhere yet)
    body: Vector3,
    body_yaw: f64,
    /// where the host last said he was, and his bearing (Entity.net_pos,
    /// net_yaw), and whether it has said (net_init)
    net: Vector3,
    net_yaw: f64,
    net_known: bool,
    /// the player looks out through his eyes (Soldier.hide_model)
    pub(super) inside: bool,
    /// his own model, once it's made; whether it's a body that has come to
    /// rest (SoldierModel._baked); and how long until such a one's next look
    model: Option<Gd<Node3D>>,
    model_rests: bool,
    corpse_t: f64,
    /// the first of his kind's distant poses, and the side it is for
    /// (SoldierDraw; -1: not known)
    pub(super) pose: i32,
    pub(super) pose_team: i32,
    /// until when his last look for something hiding him holds (under 0:
    /// nothing does), and whether another man stands in front of him
    pub(super) hide_look: f64,
    pub(super) crowded: bool,
    /// (host) where his node stood at his last two ticks, and whether those
    /// differ: he's drawn between them (Entity.ip_capture, ip_offset)
    ip_a: Transform3D,
    ip_b: Transform3D,
    ip_moving: bool,
    /// (drawn as the distant figure) his node's transform as view_men left
    /// it, and which view_men that was (0: none), so SoldierDraw.place
    /// needn't ask the node again after this frame's
    pub(super) node_xf: Transform3D,
    pub(super) node_pass: u64,
}

impl Default for View {
    fn default() -> Self {
        Self {
            lod: false,
            scale: 1.0,
            offset: Transform3D::IDENTITY,
            speed: 0.0,
            last: Vector3::ZERO,
            shown: true,
            body: Vector3::INF,
            body_yaw: 0.0,
            net: Vector3::ZERO,
            net_yaw: 0.0,
            net_known: false,
            inside: false,
            model: None,
            model_rests: false,
            corpse_t: 0.0,
            pose: -1,
            pose_team: -1,
            hide_look: 0.0,
            crowded: false,
            ip_a: Transform3D::IDENTITY,
            ip_b: Transform3D::IDENTITY,
            ip_moving: false,
            node_xf: Transform3D::IDENTITY,
            node_pass: 0,
        }
    }
}

impl View {
    pub(super) fn let_go(&mut self) {
        self.model = None;
    }

    /// The tick just ended: his node's place now, after the one before
    /// (as Entity.ip_capture).
    fn capture(&mut self, now: Transform3D) {
        self.ip_a = self.ip_b;
        self.ip_b = now;
        if self.ip_a.origin.distance_squared_to(self.ip_b.origin) > 16.0 {
            self.ip_a = self.ip_b; // a jump (spawn, teleport): no blur across it
        }
        self.ip_moving = !self.ip_a.approx_eq(&self.ip_b);
    }

    /// (host) What puts his model where he is this far (`fraction`) between
    /// his last two ticks, from his node at `now` (as Entity.ip_offset).
    fn between(&self, now: Transform3D, fraction: f64) -> Transform3D {
        if !self.ip_moving {
            return Transform3D::IDENTITY;
        }
        now.affine_inverse() * self.ip_a.interpolate_with(&self.ip_b, fraction as f32)
    }

    /// As Soldier._update_body: his drawn body turns no faster than a man
    /// can. `start` is where his model is put from his node before that (the
    /// host's place between ticks, a client's none), `node` his node; on the
    /// host the boots also trail a little across the ground (`lag`).
    fn settle_body(
        &mut self,
        dt: f64,
        alive: bool,
        act: i32,
        node: Transform3D,
        start: Transform3D,
        lag: bool,
    ) {
        self.offset = start;
        if !alive || ACTS_NO_GROUND_SETTLE.contains(&act) {
            self.body = Vector3::INF;
            return;
        }
        let sample = node * start;
        let here = sample.origin;
        let yaw = sample.basis.get_euler().y as f64;
        if here == self.body && near(self.body_yaw, yaw) {
            return;
        }
        if !self.body.is_finite() || self.body.distance_squared_to(here) > 2.25 {
            self.body = here;
            self.body_yaw = yaw;
            return;
        }
        let mut trail = Vector3::ZERO;
        if lag {
            let mut apart = self.body - here;
            apart.y = 0.0;
            trail = (apart * (-dt * 13.0).exp() as f32).limit_length(Some(0.32));
            if trail.length_squared() < 0.000001 {
                trail = Vector3::ZERO;
            }
        }
        self.body = here + trail;
        self.body_yaw = rotate_toward(self.body_yaw, yaw, BODY_TURN_RATE * dt);
        let turn = angle_difference(yaw, self.body_yaw) as f32;
        self.offset.origin += node.basis.inverse() * trail;
        self.offset.basis = self.offset.basis.rotated(Vector3::UP, turn);
    }

    /// As Soldier._stride_distant.
    fn stride(&mut self, dt: f64, position: Vector3) {
        let at = if self.body.is_finite() {
            self.body
        } else {
            position
        };
        if dt > 0.0 {
            let pace = flat_len(at - self.last) as f64 / dt;
            self.speed += (pace - self.speed) * (1.0 - (-dt * 8.0).exp());
        }
        self.last = at;
    }
}

/// Godot's angle_difference, rotate_toward and is_equal_approx.
fn angle_difference(from: f64, to: f64) -> f64 {
    let difference = (to - from) % TAU;
    (2.0 * difference) % TAU - difference
}

fn rotate_toward(from: f64, to: f64, delta: f64) -> f64 {
    let difference = angle_difference(from, to);
    let left = difference.abs();
    let step = delta.max(left - PI).min(left);
    from + if difference >= 0.0 { step } else { -step }
}

fn near(a: f64, b: f64) -> bool {
    a == b || (a - b).abs() < (a.abs() * 0.00001).max(0.00001)
}

/// The view camera's picture: whether a point is in it (as
/// Camera3D.is_position_in_frustum).
pub(super) struct Picture(Vec<Plane>);

impl Picture {
    pub(super) fn of(planes: &Array<Plane>) -> Self {
        Self(planes.iter_shared().collect())
    }

    /// Or no further than `reach` out of it (as SoldierViewBatch.within).
    fn holds(&self, p: Vector3, reach: f32) -> bool {
        !self.0.iter().any(|plane| plane.distance_to(p) > reach)
    }

    /// Whether a flat square of the map, with room round it, may be in it (as
    /// SoldierViewBatch._cell_visible).
    pub(super) fn may_hold(&self, center: Vector3, extent: Vector3) -> bool {
        (self.0.iter()).all(|p| p.distance_to(center) <= p.normal.abs().dot(extent))
    }
}

thread_local! {
    /// The last view_men: its number, counted up each time, and the frame
    /// (Engine's process frames) it ran in.
    static LAST_PASS: std::cell::Cell<(u64, u64)> = const { std::cell::Cell::new((0, u64::MAX)) };
}

/// The number of this frame's last view_men, if it has run this frame: a man
/// whose row has it (View.node_pass) was looked at then.
pub(super) fn this_frames_pass() -> Option<u64> {
    let (pass, frame) = LAST_PASS.get();
    (frame == Engine::singleton().get_process_frames()).then_some(pass)
}

/// What a frame is the same for every man in.
struct Frame {
    dt: f64,
    blend: f64,
    view_team: i32,
    eye: Vector3,
    picture: Picture,
    plain: bool,
    /// (grow, near, far) as Soldier.VIEW_GROW, VIEW_GROW_NEAR, VIEW_GROW_FAR
    grow: Vector3,
    /// this computer runs the battle: men are drawn `fraction` of the way
    /// between their last two ticks, not eased after snapshots
    host: bool,
    fraction: f64,
    /// this view_men's number (LAST_PASS)
    pass: u64,
}

impl Frame {
    /// As Soldier.view_grow.
    fn grown(&self, distance: f64) -> f64 {
        if self.plain {
            return 1.0;
        }
        let (most, near, far) = (self.grow.x as f64, self.grow.y as f64, self.grow.z as f64);
        let s = ((distance - near) / (far - near)).clamp(0.0, 1.0);
        1.0 + (most - 1.0) * s * s * (3.0 - 2.0 * s)
    }

    /// Eases a man's node towards the host's word of him (as
    /// Soldier._follow_snapshots and Entity.net_smooth). Returns where he
    /// then is.
    fn follow(&self, me: &mut Gd<Node3D>, v: &View) -> Vector3 {
        let mut at = me.get_position();
        let apart = at.distance_to(v.net);
        let far = (v.net.y as f64 - at.y as f64).abs() > 0.01 || apart as f64 > 0.01;
        if far && !v.net_known {
            return at;
        }
        let mut turned = me.get_rotation();
        let was = turned.y;
        turned.y = lerp_angle(was as f64, v.net_yaw, self.blend) as f32;
        if far {
            let next = if apart > 8.0 {
                v.net
            } else {
                let w = self.blend as f32;
                at + (v.net - at) * w
            };
            // (unchanged transforms still dirty every child in the scene tree)
            if next != at {
                me.set_position(next);
                at = next;
            }
        }
        if turned.y != was {
            me.set_rotation(turned);
        }
        at
    }

    /// One man's frame (as Soldier._view_process). Returns what is left for
    /// his script (VIEW_*, 0 nothing).
    fn man(&self, slot: usize) -> i32 {
        // His row is copied out and written back: a node's own calls may
        // reach scripts that write to the table.
        let got = TABLE.with_borrow_mut(|t| {
            let m = &mut t.men[slot];
            if m.gone {
                return Err(0);
            }
            let Some(me) = m.me.clone() else {
                return Err(VIEW_WHOLE);
            };
            if m.frozen || m.act_now == ACT_CHUTE {
                return Err(VIEW_WHOLE);
            }
            let v = &mut m.view;
            if m.life == LIFE_DEAD
                && v.model_rests
                && !m.special
                && !matches!(m.act_now, ACT_CARRIED | ACT_DRAGGED)
            {
                // a body that has come to rest only needs a look now and then
                v.corpse_t -= self.dt;
                if v.corpse_t > 0.0 {
                    return Err(0);
                }
                v.corpse_t = CORPSE_LOOK;
            }
            let lt = self.view_team;
            let seen = lt < 0 || m.team < 0 || m.team == lt || (m.vis_mask >> lt) & 1 == 1;
            let shown = m.life != LIFE_HIDDEN && seen;
            Ok((me, v.clone(), m.life, m.act_now, shown))
        });
        let (mut me, mut v, life, act, shown) = match got {
            Ok(got) => got,
            Err(what) => return what,
        };
        if !me.is_instance_valid() {
            return 0;
        }
        let at = if self.host {
            me.get_position()
        } else {
            self.follow(&mut me, &v)
        };
        if shown != v.shown {
            me.set_visible(shown);
            v.shown = shown;
        }
        let mut left = 0;
        let mut drawn_from = None;
        if !shown {
            v.body = Vector3::INF;
            v.lod = false;
            v.last = at;
        } else {
            let node = me.get_transform();
            let start = if self.host {
                v.between(node, self.fraction)
            } else {
                Transform3D::IDENTITY
            };
            v.settle_body(self.dt, life == LIFE_ALIVE, act, node, start, self.host);
            let distance = self.eye.distance_to(at) as f64;
            v.scale = self.grown(distance);
            v.lod = distance > if v.lod { LOD_NEAR } else { LOD_FAR }
                || !self.picture.holds(at + Vector3::UP, VIEW_REACH);
            if v.scale != 1.0 {
                v.offset.basis = v.offset.basis.scaled(Vector3::splat(v.scale as f32));
            }
            if v.lod {
                if let Some(model) = v.model.as_mut().filter(|m| m.is_instance_valid()) {
                    model.set_visible(false);
                }
                v.stride(self.dt, at);
                drawn_from = Some(node);
            } else {
                left = VIEW_DRAWN;
            }
        }
        TABLE.with_borrow_mut(|t| {
            // (his model, the host's word of him and what SoldierDraw keeps
            // are never changed above)
            let to = &mut t.men[slot].view;
            to.lod = v.lod;
            to.scale = v.scale;
            to.offset = v.offset;
            to.speed = v.speed;
            to.last = v.last;
            to.shown = v.shown;
            to.body = v.body;
            to.body_yaw = v.body_yaw;
            (to.node_xf, to.node_pass) = match drawn_from {
                Some(node) => (node, self.pass),
                None => (Transform3D::IDENTITY, 0),
            };
        });
        left
    }
}

/// Getters and setters onto his row's view, for the Soldier's own fields.
macro_rules! view_api {
    ([$( $field:ident, $get:ident, $set:ident: $ty:ty; )*] $($rest:tt)*) => {
        #[godot_api(secondary)]
        impl SoldierBody {
            $(
                #[func]
                fn $get(&self) -> $ty {
                    let slot = self.row.slot;
                    TABLE.with_borrow(|t| t.men[slot].view.$field)
                }
                #[func]
                fn $set(&self, v: $ty) {
                    let slot = self.row.slot;
                    TABLE.with_borrow_mut(|t| t.men[slot].view.$field = v);
                }
            )*
            $($rest)*
        }
    };
}

view_api!([
    lod, get_view_lod, set_view_lod: bool;
    scale, get_view_scale, set_view_scale: f64;
    offset, get_body_offset, set_body_offset: Transform3D;
    speed, get_view_speed, set_view_speed: f64;
    last, get_last_view, set_last_view: Vector3;
    shown, get_view_shown, set_view_shown: bool;
    body, get_body_pos, set_body_pos: Vector3;
    body_yaw, get_body_yaw, set_body_yaw: f64;
    net, get_net_pos, set_net_pos: Vector3;
    net_yaw, get_net_yaw, set_net_yaw: f64;
    net_known, get_net_known, set_net_known: bool;
    inside, get_view_inside, set_view_inside: bool;
    model_rests, get_model_rests, set_model_rests: bool;
    corpse_t, get_corpse_t, set_corpse_t: f64;
]
    /// His own model, once it's made (Soldier.model).
    #[func]
    fn set_view_model(&self, model: Option<Gd<Node3D>>) {
        let slot = self.row.slot;
        TABLE.with_borrow_mut(|t| t.men[slot].view.model = model);
    }

    /// The first of the distant poses of his kind on this side
    /// (SoldierViewBatch.prepare; -1: to be asked for again).
    #[func]
    fn set_view_pose(&self, pose: i32, team: i32) {
        let slot = self.row.slot;
        TABLE.with_borrow_mut(|t| {
            let v = &mut t.men[slot].view;
            v.pose = pose;
            v.pose_team = team;
        });
    }

    /// (host) Where each man's node stands at the end of the tick, after where
    /// it stood at the one before (slots as for upkeep_all; Entity.ip_capture).
    #[func]
    fn ip_capture_all(slots: PackedInt32Array) {
        for &slot in slots.as_slice() {
            let slot = slot as usize;
            let Some(me) = TABLE.with_borrow(|t| (!t.men[slot].gone).then(|| t.men[slot].me.clone()).flatten()) else {
                continue;
            };
            if !me.is_instance_valid() {
                continue;
            }
            let now = me.get_transform();
            TABLE.with_borrow_mut(|t| t.men[slot].view.capture(now));
        }
    }

    /// (host) Whether his node moved between his last two ticks: he's drawn
    /// between them only then.
    #[func]
    fn ip_moving(&self) -> bool {
        let slot = self.row.slot;
        TABLE.with_borrow(|t| t.men[slot].view.ip_moving)
    }

    /// (host) What puts his model where he is `fraction` of the way between
    /// his last two ticks, from his node at `now` (Entity.ip_offset).
    #[func]
    fn ip_offset(&self, now: Transform3D, fraction: f64) -> Transform3D {
        let slot = self.row.slot;
        TABLE.with_borrow(|t| t.men[slot].view.between(now, fraction))
    }

    /// The frame of every man in these rows: `from` on, then
    /// round to the ones before (SoldierViewBatch gives those left waiting for
    /// a pose the first turn). `eye` is where the view's camera is and
    /// `planes` its frustum; `plain` leaves men their own size and `grow` is
    /// how much larger they're drawn far off, from how near to how far.
    /// `host` when this computer runs the battle, his men drawn `fraction` of
    /// the way between their last two ticks.
    /// Returns the men whose scripts have something left to do (VIEW_*), in
    /// that order.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn view_men(
        slots: PackedInt32Array,
        from: i32,
        dt: f64,
        blend: f64,
        view_team: i32,
        eye: Vector3,
        planes: Array<Plane>,
        plain: bool,
        grow: Vector3,
        host: bool,
        fraction: f64,
    ) -> PackedInt32Array {
        let frame = Frame {
            dt,
            blend,
            view_team,
            eye,
            picture: Picture::of(&planes),
            plain,
            grow,
            host,
            fraction,
            pass: LAST_PASS.with(|last| {
                let pass = last.get().0 + 1;
                last.set((pass, Engine::singleton().get_process_frames()));
                pass
            }),
        };
        let men = slots.as_slice();
        let from = (from.max(0) as usize).min(men.len());
        let mut left = PackedInt32Array::new();
        for i in (from..men.len()).chain(0..from) {
            let what = frame.man(men[i] as usize);
            if what != 0 {
                left.push(i as i32 | what << VIEW_WHAT);
            }
        }
        left
    }
);
