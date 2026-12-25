use godot::classes::ClassDb;
use godot::prelude::*;
use godot::sys;

use crate::smoke_set::SmokeSet;
use crate::soldier_body::{man_by_eid, shown_points, SoldierBody};
use crate::PerceptionSearch;

/// Combat.can_see_from's look at one thing, done in one call: the points of
/// it that show, the smoke between, the ray into the physics world and the
/// ground, in that order, as the script asks them. The physics is asked
/// through the engine's own query objects (this library's bindings carry no
/// physics classes), one query held here and set only where it changed: its
/// mask once, its exclude only when the thing looked at is another vehicle.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct SightLines {
    base: Base<RefCounted>,
    // Combat.ground_blocks (a Callable: it holds no reference to the combat,
    // which holds this)
    ground: Option<Callable>,
    space: Option<Gd<Object>>,
    smoke: Option<Gd<SmokeSet>>,
    q: Option<Gd<Object>>,
    hit: Option<Gd<Object>>,
    // the engine's own methods, called straight (the bindings here carry no
    // physics classes, and asking by name costs more than the ray)
    calls: Option<Calls>,
    // the vehicle body the query's exclude holds now (Rid::Invalid: none)
    ex: Option<Rid>,
    // what a search reads of the world (World.perception, World.entities,
    // Rules.seen_in_dark), handed over once (set_world)
    perception: Option<Gd<PerceptionSearch>>,
    entities: Option<VarDictionary>,
    dark: Option<Callable>,
    // each vehicle's armour by its id, read from its vdef the first time
    armour: std::collections::HashMap<i32, i64>,
    // Combat._look_ready: answers the physics world and whether there is
    // smoke; asked by a search before its first look, once a tick
    ready: Option<Callable>,
    // the world time its last answer was for (NaN: ask again) and that
    // answer's smoke
    #[init(val = f64::NAN)]
    ready_at: f64,
    ready_smoky: bool,
    // the rays and the smoke tests asked so far (for the tests' counts)
    rays: i64,
    smoke_tests: i64,
}

/// A method of an engine class, looked up once by its name and its hash (the
/// engine's API for 4.8, where intersect_ray_into is new).
pub(crate) struct Bind(sys::GDExtensionMethodBindPtr);

impl Bind {
    pub(crate) fn of(class: &str, method: &str, hash: i64) -> Option<Bind> {
        let c = StringName::from(class);
        let m = StringName::from(method);
        // SAFETY: the engine is up (a func of a registered class is running),
        // and both names are live StringNames.
        let p = unsafe {
            sys::interface_fn!(classdb_get_method_bind)(c.string_sys(), m.string_sys(), hash)
        };
        (!p.is_null()).then_some(Bind(p))
    }

    /// Call it on `on` with `args` (each a pointer to the argument as the
    /// engine lays it out), the answer written to `ret`.
    ///
    /// # Safety
    /// `on` must be a live object of the method's class, and `args` and `ret`
    /// must match the method's arguments and return in number and layout.
    pub(crate) unsafe fn call(
        &self,
        on: sys::GDExtensionObjectPtr,
        args: &[sys::GDExtensionConstTypePtr],
        ret: sys::GDExtensionTypePtr,
    ) {
        unsafe { sys::interface_fn!(object_method_bind_ptrcall)(self.0, on, args.as_ptr(), ret) };
    }
}

struct Calls {
    set_from: Bind,
    set_to: Bind,
    ray_into: Bind,
}

impl Calls {
    fn find() -> Option<Calls> {
        Some(Calls {
            set_from: Bind::of("PhysicsRayQueryParameters3D", "set_from", 3460891852)?,
            set_to: Bind::of("PhysicsRayQueryParameters3D", "set_to", 3460891852)?,
            ray_into: Bind::of(
                "PhysicsDirectSpaceState3D",
                "intersect_ray_into",
                1101524092,
            )?,
        })
    }
}

/// A Vector3 argument, as a pointer to it.
fn arg(v: &Vector3) -> sys::GDExtensionConstTypePtr {
    v as *const Vector3 as sys::GDExtensionConstTypePtr
}

const LOOKS: usize = 7; // Combat.LOOKS
const LIFE_ALIVE: i32 = 0;
const LIFE_DOWNED: i32 = 1;

/// One of the contacts a man picks out (Soldier.scan_candidates): a man by
/// his row, or a vehicle by its node.
enum Found {
    Man(crate::soldier_body::Contact),
    Vehicle(Gd<Node3D>),
}

impl SightLines {
    /// A vehicle's own body, which a look at it passes through.
    fn body_of(v: &Gd<Node3D>) -> Rid {
        match v.get("body").try_to::<Gd<Object>>() {
            Ok(mut b) => b
                .call("get_rid", &[])
                .try_to::<Rid>()
                .unwrap_or(Rid::Invalid),
            Err(_) => Rid::Invalid,
        }
    }

    /// How heavy a vehicle's armour is (its vdef's armor, 1 if it says
    /// none), read once a vehicle; -1 if it has no vdef (no vehicle).
    fn armour_of(&mut self, id: i32, v: &Gd<Node3D>) -> i64 {
        if let Some(&a) = self.armour.get(&id) {
            return a;
        }
        let a = match v.get("vdef").try_to::<VarDictionary>() {
            Ok(d) => d.get("armor").map_or(1, |a| {
                a.try_to::<i64>()
                    .or_else(|_| a.try_to::<f64>().map(|f| f as i64))
                    .unwrap_or(1)
            }),
            Err(_) => -1,
        };
        self.armour.insert(id, a);
        a
    }

    fn exclude(&mut self, rid: Rid) {
        if self.ex == Some(rid) {
            return;
        }
        let mut a: Array<Rid> = Array::new();
        if rid.is_valid() {
            a.push(rid);
        }
        if let Some(q) = self.q.as_mut() {
            q.set("exclude", &a.to_variant());
        }
        self.ex = Some(rid);
    }

    /// Whether any of `pts` shows from `eye` (Combat.can_see_from's loop).
    fn sees(&mut self, eye: Vector3, pts: impl IntoIterator<Item = Vector3>, smoky: bool) -> bool {
        let (Some(space), Some(q), Some(hit), Some(ground), Some(calls)) = (
            self.space.as_ref(),
            self.q.as_ref(),
            self.hit.as_ref(),
            self.ground.as_ref(),
            self.calls.as_ref(),
        ) else {
            return false;
        };
        let (space_p, q_p, hit_p) = (space.obj_sys(), q.obj_sys(), hit.obj_sys());
        // SAFETY: q is a PhysicsRayQueryParameters3D (made in hold), space a
        // PhysicsDirectSpaceState3D (Combat.space), hit a
        // PhysicsIntersectRayResult3D, all held live here; each call is
        // given its own arguments in the engine's layout.
        unsafe { calls.set_from.call(q_p, &[arg(&eye)], std::ptr::null_mut()) };
        let objs = [q_p, hit_p];
        let ray_args = [
            &objs[0] as *const sys::GDExtensionObjectPtr as sys::GDExtensionConstTypePtr,
            &objs[1] as *const sys::GDExtensionObjectPtr as sys::GDExtensionConstTypePtr,
        ];
        for pt in pts {
            if smoky {
                if let Some(s) = self.smoke.as_mut() {
                    self.smoke_tests += 1;
                    if s.bind_mut().closes_line(eye, pt) {
                        continue;
                    }
                }
            }
            self.rays += 1;
            let mut struck: sys::GDExtensionBool = 0;
            // SAFETY: as above
            unsafe {
                calls.set_to.call(q_p, &[arg(&pt)], std::ptr::null_mut());
                calls.ray_into.call(
                    space_p,
                    &ray_args,
                    &mut struck as *mut sys::GDExtensionBool as sys::GDExtensionTypePtr,
                );
            }
            if struck == 0
                && !ground
                    .call(&[eye.to_variant(), pt.to_variant()])
                    .to::<bool>()
            {
                return true;
            }
        }
        false
    }
}

#[godot_api]
impl SightLines {
    /// What asks about the ground (Combat.ground_blocks), the smoke clouds
    /// and the physics mask; the query is made here.
    #[func]
    fn hold(&mut self, ground: Callable, smoke: Option<Gd<SmokeSet>>, mask: i64) -> bool {
        let made = ClassDb::singleton().instantiate("PhysicsRayQueryParameters3D");
        let hit = ClassDb::singleton().instantiate("PhysicsIntersectRayResult3D");
        let (Ok(mut q), Ok(hit), Some(calls)) = (
            made.try_to::<Gd<Object>>(),
            hit.try_to::<Gd<Object>>(),
            Calls::find(),
        ) else {
            return false;
        };
        q.set("collision_mask", &mask.to_variant());
        self.q = Some(q);
        self.hit = Some(hit);
        self.calls = Some(calls);
        self.ex = None;
        self.exclude(Rid::Invalid);
        self.ground = Some(ground);
        self.smoke = smoke;
        true
    }

    /// What a search asks before its first look (Combat._look_ready).
    #[func]
    fn set_ready(&mut self, ready: Callable) {
        self.ready = Some(ready);
    }

    /// The smoke has changed (Combat.smoke_changed): the next search asks
    /// its `ready` again.
    #[func]
    fn stale(&mut self) {
        self.ready_at = f64::NAN;
    }

    /// The physics world the rays are asked of, for this physics frame.
    #[func]
    fn set_space(&mut self, space: Option<Gd<Object>>) {
        self.space = space;
    }

    /// A vehicle at `pos` facing `yaw` (Vehicle.exposed_points), its own
    /// body `rid` passed through.
    #[func]
    fn sees_vehicle(
        &mut self,
        eye: Vector3,
        pos: Vector3,
        yaw: f64,
        rid: Rid,
        smoky: bool,
    ) -> bool {
        // Defs.dir_of(yaw) * 2.0, in a Vector3's floats
        let ahead = Vector3::new(-(yaw.sin() as f32), 0.0, -(yaw.cos() as f32)) * 2.0;
        let pts = [
            pos + Vector3::new(0.0, 1.2, 0.0),
            pos + Vector3::new(0.0, 1.8, 0.0),
            pos + ahead + Vector3::new(0.0, 1.0, 0.0),
        ];
        self.exclude(rid);
        self.sees(eye, pts, smoky)
    }

    /// A soldier, by what shows of him as his body's row has it
    /// (Soldier.exposed_points), nothing passed through.
    #[func]
    fn sees_man(&mut self, eye: Vector3, body: Gd<SoldierBody>, smoky: bool) -> bool {
        let row = body.bind().row;
        let Some((pts, n)) = shown_points(row) else {
            return false;
        };
        self.exclude(Rid::Invalid);
        self.sees(eye, pts[..n].iter().copied(), smoky)
    }

    /// Soldier._scan_work for a man on foot who is neither a marksman nor on
    /// a machine-gun nest, from picking his contacts to choosing his target,
    /// in one call: the contacts the perception index finds near `at` for his
    /// `team` within `sight` (Soldier.scan_candidates, the dark asked only at
    /// night), the looks at the first seven (Combat.look_round), and the
    /// score of each one seen. `target`: the one he has now (an entity id, -1
    /// none); `rockets`, `ap`: whether he has rockets and whether his weapon
    /// pierces armour. Answers the nearest contact's distance squared, the id
    /// of the one he'd take (-1 none) and the ids of those he sees, in order;
    /// or nothing at all if a contact is neither a man with a row nor a node
    /// (the script looks).
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn search(
        &mut self,
        eye: Vector3,
        at: Vector3,
        team: i32,
        sight: f64,
        night: f64,
        time: f64,
        target: i32,
        rockets: bool,
        ap: bool,
    ) -> PackedFloat64Array {
        let (Some(perception), Some(entities)) = (self.perception.clone(), self.entities.clone())
        else {
            return PackedFloat64Array::new();
        };
        let ids = perception
            .bind()
            .nearest(f64::from(at.x), f64::from(at.z), team, sight);
        let mut found: Vec<(f64, i32, Found)> = Vec::with_capacity(ids.len());
        for &id in ids.as_slice() {
            let what = match man_by_eid(id) {
                Some(m) => {
                    if m.gone
                        || (m.life != LIFE_ALIVE
                            && (m.life != LIFE_DOWNED || time - m.last_shot > 2.0))
                    {
                        continue;
                    }
                    Found::Man(m)
                }
                None => match entities.get(id).map(|e| e.try_to::<Gd<Node3D>>()) {
                    Some(Ok(v)) => {
                        if self.armour_of(id, &v) < 0 {
                            return PackedFloat64Array::new(); // (not a vehicle: the script looks)
                        }
                        Found::Vehicle(v)
                    }
                    Some(Err(_)) => return PackedFloat64Array::new(),
                    None => continue,
                },
            };
            let pos = match &what {
                Found::Man(m) => m.pos,
                Found::Vehicle(v) => v.get_position(),
            };
            let diff = pos - at;
            let dd = f64::from(diff.x) * f64::from(diff.x) + f64::from(diff.z) * f64::from(diff.z);
            if let Found::Man(m) = &what {
                if night < 1.0 && dd > sight * sight * night * night {
                    let lit = self.dark.as_ref().is_some_and(|d| {
                        d.call(&[m.me.to_variant()])
                            .try_to::<bool>()
                            .unwrap_or(false)
                    });
                    if !lit {
                        continue; // (out in the dark, and not giving himself away)
                    }
                }
            }
            found.push((dd, id, what));
        }
        let mut near = f64::INFINITY;
        for f in &found {
            near = near.min(f.0);
        }
        let mut out = vec![near, -1.0];
        if found.is_empty() {
            return PackedFloat64Array::from(out.as_slice());
        }
        // (the script's answer: the physics world, and whether there is
        // smoke; once a tick, or again when the smoke changed (stale). It
        // must not call back into this object, which is bound.)
        if self.ready_at.to_bits() != time.to_bits() {
            let Some(r) = &self.ready else {
                return PackedFloat64Array::new();
            };
            let Ok(a) = r.call(&[]).try_to::<VarArray>() else {
                return PackedFloat64Array::new();
            };
            if a.len() != 2 {
                return PackedFloat64Array::new();
            }
            if let Ok(sp) = a.at(0).try_to::<Gd<Object>>() {
                self.space = Some(sp);
            }
            self.ready_smoky = a.at(1).try_to::<bool>().unwrap_or(false);
            self.ready_at = time;
        }
        let smoky = self.ready_smoky;
        let mut best_s = -1e9;
        for (i, (dd, id, what)) in found.iter().enumerate() {
            if i >= LOOKS {
                break;
            }
            let sees = match what {
                Found::Man(m) => {
                    let Some((pts, n)) = shown_points(m.row) else {
                        continue;
                    };
                    self.exclude(Rid::Invalid);
                    self.sees(eye, pts[..n].iter().copied(), smoky)
                }
                Found::Vehicle(v) => {
                    let yaw = f64::from(v.get_rotation().y);
                    let rid = Self::body_of(v);
                    self.sees_vehicle(eye, v.get_position(), yaw, rid, smoky)
                }
            };
            if !sees {
                continue;
            }
            out.push(f64::from(*id));
            let mut s = -dd.sqrt();
            match what {
                Found::Man(m) => {
                    if m.life == LIFE_DOWNED {
                        s -= 35.0;
                    }
                    if m.is_mg {
                        s += 5.0;
                    }
                }
                Found::Vehicle(v) => {
                    if rockets {
                        s += 30.0;
                    } else {
                        let armor = self.armour_of(*id, v);
                        if armor >= 2 && !ap {
                            continue; // rifle fire off a tank's armour only draws its machine gun
                        } else if armor >= 1 && !ap {
                            s -= 40.0;
                        } else {
                            s -= 12.0;
                        }
                    }
                }
            }
            if *id == target {
                s += 6.0;
            }
            if s > best_s {
                best_s = s;
                out[1] = f64::from(*id);
            }
        }
        PackedFloat64Array::from(out.as_slice())
    }

    /// What a search reads of the world: its perception index, its entities
    /// by id and how a man in the dark is seen (an empty Callable: never).
    #[func]
    fn set_world(
        &mut self,
        perception: Option<Gd<PerceptionSearch>>,
        entities: VarDictionary,
        dark: Callable,
    ) {
        self.perception = perception;
        self.entities = Some(entities);
        self.dark = dark.is_valid().then_some(dark);
        self.armour.clear();
        self.ready_at = f64::NAN;
    }

    /// The rays asked of the physics so far.
    #[func]
    fn rays(&self) -> i64 {
        self.rays
    }

    /// The lines put to the smoke so far.
    #[func]
    fn smoke_tests(&self) -> i64 {
        self.smoke_tests
    }

    /// Anything else, by the points it shows (its exposed_points), nothing
    /// passed through.
    #[func]
    fn sees_points(&mut self, eye: Vector3, pts: VarArray, smoky: bool) -> bool {
        // A clear first point settles it. Read the rest only if needed.
        self.exclude(Rid::Invalid);
        self.sees(
            eye,
            pts.iter_shared().filter_map(|p| p.try_to::<Vector3>().ok()),
            smoky,
        )
    }
}
