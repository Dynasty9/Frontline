use godot::classes::Node3D;
use godot::prelude::*;

use crate::nav_cells::{NavCells, BLOCKED, CLEAR};
use crate::structure_grid::StructureGrid;

const PI: f64 = std::f64::consts::PI;

/// How much further than a spot's reach the vehicles' places, as they were
/// noted, are looked at: one moves a little within the tick after it's noted
/// (World.VGRID_PAD).
const MOVED: f64 = 6.0;
/// How near the edge of what matters another vehicle must be for the scripts'
/// own sums, which keep fewer figures, to have the last word (m).
const HAIR: f64 = 0.01;

struct Placed {
    node: Gd<Node3D>,
    x: f64,
    z: f64,
    half_width: f64,
}

/// Where every vehicle of the battle is, for a driver looking for one to
/// follow or steer round. Noted once a tick (`note`), and read afresh of the
/// few that were near.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct VehicleTraffic {
    base: Base<RefCounted>,
    placed: Vec<Placed>,
}

/// Who a driver has to mind: his place, the way he faces, how far ahead he
/// looks and half his own width.
struct Lookout {
    at: Vector3,
    fwd: Vector3,
    reach: f64,
    half_width: f64,
}

impl VehicleTraffic {
    /// Those a driver may have to follow or steer round, in the vehicles' own
    /// order: ahead of him within his reach, and not clear of his side. (What
    /// VehicleDriver.avoid and traffic_limit both pass over is left out, a hair
    /// generously: they still ask everything of the rest.)
    fn minded<'a>(&'a self, who: &'a Lookout) -> impl Iterator<Item = &'a Gd<Node3D>> + 'a {
        let (px, pz) = (f64::from(who.at.x), f64::from(who.at.z));
        let (fx, fz) = (f64::from(who.fwd.x), f64::from(who.fwd.z));
        let far = who.reach + MOVED;
        self.placed.iter().filter_map(move |v| {
            let (dx, dz) = (v.x - px, v.z - pz);
            if dx * dx + dz * dz > far * far || !v.node.is_instance_valid() {
                return None;
            }
            let at = v.node.get_position();
            let (dx, dz) = (f64::from(at.x) - px, f64::from(at.z) - pz);
            let ahead = dx * fx + dz * fz;
            let aside = (dx * fz - dz * fx).abs();
            (ahead > -HAIR
                && ahead < who.reach + HAIR
                && aside < who.half_width + v.half_width + 1.0 + HAIR
                && ahead.abs() + aside > 0.0)
                .then_some(&v.node)
        })
    }
}

#[godot_api]
impl VehicleTraffic {
    /// Notes where the vehicles are, and how wide (`widths`, one each).
    #[func]
    fn note(&mut self, vehicles: VarArray, widths: PackedFloat64Array) {
        self.placed.clear();
        for (v, width) in vehicles.iter_shared().zip(widths.as_slice()) {
            if let Ok(node) = v.try_to::<Gd<Node3D>>() {
                let at = node.get_position();
                self.placed.push(Placed {
                    x: f64::from(at.x),
                    z: f64::from(at.z),
                    half_width: width * 0.5,
                    node,
                });
            }
        }
    }

    /// See `minded`.
    #[func]
    fn ahead(&self, at: Vector3, fwd: Vector3, reach: f64, width: f64) -> VarArray {
        let who = Lookout {
            at,
            fwd,
            reach,
            half_width: width * 0.5,
        };
        self.minded(&who).map(|v| v.to_variant()).collect()
    }
}

/// Godot's is_equal_approx, of doubles.
fn near(a: f64, b: f64) -> bool {
    a == b || (a - b).abs() < (0.00001 * a.abs()).max(0.00001)
}

/// wrapf(v, -PI, PI)
fn wrap_pi(v: f64) -> f64 {
    let range = PI - -PI;
    let out = v - range * ((v - -PI) / range).floor();
    if near(out, PI) {
        -PI
    } else {
        out
    }
}

fn sign(v: f64) -> f64 {
    if v > 0.0 {
        1.0
    } else if v < 0.0 {
        -1.0
    } else {
        0.0
    }
}

fn move_toward(from: f64, to: f64, delta: f64) -> f64 {
    if (to - from).abs() <= delta {
        to
    } else {
        from + sign(to - from) * delta
    }
}

/// Defs.yaw_of
fn yaw_of(d: Vector3) -> f64 {
    f64::atan2(-f64::from(d.x), -f64::from(d.z))
}

fn flat(v: Vector3) -> Vector3 {
    Vector3::new(v.x, 0.0, v.z)
}

/// The length of a level vector, in a Vector3's precision.
fn len(v: Vector3) -> f64 {
    f64::from((v.x * v.x + v.z * v.z).sqrt())
}

/// VehicleDriver.lookahead: the point `ld` metres from `me` along `pts` from
/// `i` on, or the last.
fn lookahead(me: Vector3, pts: &[Vector3], i: usize, ld: f64) -> Vector3 {
    let mut prev = me;
    for &q in &pts[i..] {
        let q = flat(q);
        let dq = len(me - q);
        if dq >= ld {
            let dp = len(me - prev);
            let k = ((ld - dp) / (dq - dp).max(0.001)).clamp(0.0, 1.0) as f32;
            return Vector3::new(
                prev.x + (q.x - prev.x) * k,
                0.0,
                prev.z + (q.z - prev.z) * k,
            );
        }
        prev = q;
    }
    flat(pts[pts.len() - 1])
}

/// How a vehicle handles (VehicleMotion.profile, and its hull).
#[derive(Default)]
struct Handling {
    accel: f64,
    brakes: f64,
    grip: f64,
    turn: f64,
    turn_accel: f64,
    wheelbase: f64,
    /// (on wheels) the tightest arc, a metre along it
    tightest: f64,
    tracked: bool,
    half: Vector2,
}

/// A tick of a ground vehicle driving down its road with nothing in the way,
/// which is most ticks of most drives: VehicleDriver.follow, HullContact's
/// move and its sweep past what stands near, in one call instead of thirty,
/// with the same sums in the same precision. Anything else (someone ahead, a
/// corner it can't see round, a turn to back out of, water, the end of the
/// road) it leaves to the scripts, having changed nothing.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct HullStep {
    base: Base<RefCounted>,
    how: Handling,
    cells: Option<Gd<NavCells>>,
    traffic: Option<Gd<VehicleTraffic>>,
    standing: Option<Gd<StructureGrid>>,
}

/// (World.SCELL)
const SQUARE: f64 = 16.0;

#[godot_api]
impl HullStep {
    /// What it handles like, and the ground it drives on: Nav's cells, the
    /// other vehicles, and what stands about (none: every sweep is the
    /// scripts').
    #[func]
    #[allow(clippy::too_many_arguments)] // (the scripts' call)
    fn fit(
        &mut self,
        handling: PackedFloat64Array,
        turn: f64,
        turn_accel: f64,
        wheelbase: f64,
        lock: f64,
        tracked: bool,
        size: Vector3,
        cells: Gd<NavCells>,
        traffic: Gd<VehicleTraffic>,
        standing: Option<Gd<StructureGrid>>,
    ) {
        let h = handling.as_slice();
        if h.len() < 3 {
            return;
        }
        self.how = Handling {
            accel: h[0],
            brakes: h[1],
            grip: h[2],
            turn,
            turn_accel,
            wheelbase,
            tightest: lock.tan() / wheelbase,
            tracked,
            half: Vector2::new(size.x, size.z) * 0.5,
        };
        self.cells = Some(cells);
        self.traffic = Some(traffic);
        self.standing = standing;
    }

    /// The tick's drive down `pts` from point `i`, no faster than `most`
    /// (`cap`: its place in a column), for a vehicle at `pos` heading `yaw`;
    /// `plan` is the road its turn was planned for (VehicleDriver._plan_sig).
    /// [the point it has got to, its speed, its turning, its new heading, its
    /// velocity (x, z), its new place (x, z), whether it could go there,
    /// whether its hull surely touches nothing on the way], or nothing at all
    /// for the scripts to drive. `aim`: where it steers for to pass someone
    /// ahead (endless: straight down the road). With `alone`, it answers just
    /// [-1] where there's someone ahead to mind.
    #[func]
    #[allow(clippy::too_many_arguments)] // (the scripts' call)
    fn down_the_road(
        &self,
        pts: PackedVector3Array,
        i: i64,
        pos: Vector3,
        yaw: f64,
        speed: f64,
        yaw_rate: f64,
        most: f64,
        cap: f64,
        plan: Vector4,
        dt: f64,
        aim: Vector3,
        alone: bool,
    ) -> PackedFloat64Array {
        if alone && i < pts.len() as i64 && self.minds(pos, yaw, speed) {
            return PackedFloat64Array::from([-1.0]);
        }
        self.drive(
            pts.as_slice(),
            i,
            pos,
            yaw,
            speed,
            yaw_rate,
            most,
            cap,
            plan,
            dt,
            aim,
        )
        .map_or_else(PackedFloat64Array::new, PackedFloat64Array::from)
    }
}

impl HullStep {
    /// Is there anyone to follow or steer round (VehicleDriver.others_ahead)?
    fn minds(&self, pos: Vector3, yaw: f64, speed: f64) -> bool {
        let who = Lookout {
            at: pos,
            fwd: Vector3::new(-yaw.sin() as f32, 0.0, -yaw.cos() as f32),
            // (as VehicleDriver._minding)
            reach: 9.0 + speed.abs() * 2.7,
            half_width: f64::from(self.how.half.x),
        };
        (self.traffic.as_ref()).is_some_and(|t| t.bind().minded(&who).next().is_some())
    }

    #[allow(clippy::too_many_arguments)]
    fn drive(
        &self,
        pts: &[Vector3],
        i: i64,
        pos: Vector3,
        yaw: f64,
        speed: f64,
        yaw_rate: f64,
        most: f64,
        cap: f64,
        plan: Vector4,
        dt: f64,
        steer_for: Vector3,
    ) -> Option<[f64; 10]> {
        let how = &self.how;
        let cells = self.cells.as_ref()?.bind();
        let n = pts.len();
        let mut i = usize::try_from(i).ok()?;
        if i >= n {
            return None;
        }
        let (first, second) = (pts[0], pts[1.min(n - 1)]);
        if plan != Vector4::new(first.x, first.z, second.x, second.z) {
            return None; // a new road: the turn onto it isn't planned yet
        }
        let here = flat(pos);
        // the points reached or driven by (VehicleDriver._passed)
        while i < n - 1 {
            let p = flat(pts[i]);
            let seg = flat(pts[i + 1] - p);
            if len(p - here) < 2.5 {
                i += 1;
                continue;
            }
            let on = here - p;
            if len(seg) > 0.01 && on.x * seg.x + on.z * seg.z > 0.0 {
                match cells.step(pos, pts[i + 1], true, how.tracked) {
                    CLEAR => i += 1,
                    BLOCKED => break,
                    _ => return None,
                }
            } else {
                break;
            }
        }
        let to_end = len(flat(pts[n - 1] - pos));
        if i >= n - 1 && (to_end < 1.8 || !how.tracked && to_end < 1.0 / how.tightest + HAIR) {
            return None; // there, or as near as makes no odds
        }
        let nearest = (how.wheelbase * 1.4).max(4.0);
        let ld = (nearest + speed.abs() * 0.9).clamp(nearest, 16.0);
        let mut aim = lookahead(here, pts, i, ld);
        if cells.step(pos, aim, true, how.tracked) != CLEAR {
            return None;
        }
        if steer_for.is_finite() {
            aim = steer_for;
        }
        let to = aim - here;
        let err = wrap_pi(yaw_of(to) - yaw);
        let bearing = if err.abs() < PI * 0.5 {
            err.sin()
        } else {
            sign(err)
        };
        let kappa = 2.0 * bearing / len(to).max(1.0);
        // slowing for the bend ahead, and to stop where it's going
        let far = lookahead(here, pts, i, 18.0) - here;
        let bend = wrap_pi(yaw_of(far) - yaw).abs();
        let k_ahead = kappa.abs().max(2.0 * bend.min(PI * 0.5).sin() / 18.0);
        let mut want = most;
        want = want.min((how.grip / k_ahead.max(0.0005)).sqrt());
        want = want.min((2.0 * how.brakes * (to_end - 1.5).max(0.0)).sqrt() + 0.3);
        // the turn (VehicleDriver._steer)
        let going = speed.abs();
        let swing = how.turn_accel * dt;
        let yaw_rate = if how.tracked {
            let sharpest = how.turn * (1.0 - 0.45 * (going / most.max(0.1)).clamp(0.0, 1.0));
            let mut turn = kappa * going;
            if err.abs() > 0.9 {
                turn = sign(err) * how.turn * 0.75;
                want = want.min(0.8);
            }
            move_toward(yaw_rate, turn.clamp(-sharpest, sharpest), swing)
        } else {
            let k = how.tightest;
            if err.abs() > 1.0 {
                want = want.min((how.grip / k).sqrt());
            }
            let turn = kappa.clamp(-k, k) * going;
            move_toward(yaw_rate, turn, swing).clamp(-k * going, k * going)
        };
        want = want.min(cap);
        let rate = if want.abs() > speed.abs() && sign(want) == sign(speed + want * 0.001) {
            how.accel
        } else {
            how.brakes
        };
        let speed = move_toward(speed, want, rate * dt);
        // (a node keeps its heading in single precision)
        let heading = f64::from((yaw + yaw_rate * dt) as f32);
        let (v, t) = (speed as f32, dt as f32);
        let going = Vector3::new(-heading.sin() as f32 * v, 0.0, -heading.cos() as f32 * v);
        let next = Vector3::new(pos.x + going.x * t, pos.y, pos.z + going.z * t);
        let open = cells.step(pos, next, true, how.tracked) == CLEAR;
        let clear = open
            && self.standing.as_ref().is_some_and(|s| {
                let travel = len(next - pos);
                let reach = len(Vector3::new(how.half.x, 0.0, how.half.y));
                // (the furthest any of the hull goes in the tick)
                let swept = travel + reach * wrap_pi(heading - yaw).abs();
                s.bind().clear_of(pos, yaw, how.half, swept, SQUARE)
            });
        let yes = |b: bool| f64::from(u8::from(b));
        Some([
            i as f64,
            speed,
            yaw_rate,
            heading,
            f64::from(going.x),
            f64::from(going.z),
            f64::from(next.x),
            f64::from(next.z),
            yes(open),
            yes(clear),
        ])
    }
}
