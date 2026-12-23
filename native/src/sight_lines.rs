use godot::classes::ClassDb;
use godot::prelude::*;
use godot::sys;

use crate::smoke_set::SmokeSet;
use crate::soldier_body::{shown_points, SoldierBody};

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
    // the rays and the smoke tests asked so far (for the tests' counts)
    rays: i64,
    smoke_tests: i64,
}

/// A method of an engine class, looked up once by its name and its hash (the
/// engine's API for 4.8, where intersect_ray_into is new).
struct Bind(sys::GDExtensionMethodBindPtr);

impl Bind {
    fn of(class: &str, method: &str, hash: i64) -> Option<Bind> {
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
    unsafe fn call(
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

impl SightLines {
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
