use super::*;
use std::f64::consts::PI;

/// How his boots meet the ground: which are planted and where, and how far
/// each is being moved from where the clips put it.
pub(super) struct Contacts {
    sampled: bool,
    down: [f64; 2], // how surely each foot is down, for the slope's tilt
    normals: [Vector3; 2],
    offsets: [Vector3; 2],
    supports: [Vector3; 2],
    corrections: [Vector3; 2],
    yaw: [f64; 2],
    ready: [bool; 2],
    planted: [f64; 2],
    pivot: i32,
    pivot_time: f64,
    pivot_from: Vector3,
    pelvis: f64,
    most_change: f64,
}

impl Default for Contacts {
    fn default() -> Self {
        Contacts {
            sampled: false,
            down: [0.0; 2],
            normals: [Vector3::UP; 2],
            offsets: [Vector3::ZERO; 2],
            supports: [Vector3::ZERO; 2],
            corrections: [Vector3::ZERO; 2],
            yaw: [0.0; 2],
            ready: [true; 2],
            planted: [0.0; 2],
            pivot: -1,
            pivot_time: 0.0,
            pivot_from: Vector3::ZERO,
            pelvis: 0.0,
            most_change: 0.0,
        }
    }
}

fn mix(from: f64, to: f64, weight: f64) -> f64 {
    from + (to - from) * weight
}

fn level(v: Vector3) -> Vector2 {
    Vector2::new(v.x, v.z)
}

/// The turn from one heading to another, the short way.
fn turn_between(from: f64, to: f64) -> f64 {
    let turn = (to - from).rem_euclid(2.0 * PI);
    (2.0 * turn).rem_euclid(2.0 * PI) - turn
}

/// The ground as the script knows it: its height and normal at a point, or
/// the level he stands on where it isn't given.
struct Ground {
    height: Callable,
    normal: Callable,
    level: f64,
}

impl Ground {
    fn height(&self, at: Vector3) -> f64 {
        if self.height.is_valid() {
            self.height.call(&[at.to_variant()]).to::<f64>()
        } else {
            self.level
        }
    }

    fn normal(&self, at: Vector3) -> Vector3 {
        if self.normal.is_valid() {
            self.normal.call(&[at.to_variant()]).to::<Vector3>()
        } else {
            Vector3::UP
        }
    }
}

#[godot_api(secondary)]
impl ManPose {
    /// Forgets how his boots stood: he left the ground, or was posed another way.
    /// What the slope and the pelvis settled to stays unless `all`.
    #[func]
    fn lift_feet(&mut self, all: bool) {
        let old = &self.contacts;
        self.contacts = Contacts {
            normals: if all { [Vector3::UP; 2] } else { old.normals },
            supports: old.supports,
            corrections: old.corrections,
            yaw: old.yaw,
            pivot_time: old.pivot_time,
            pivot_from: old.pivot_from,
            most_change: old.most_change,
            ..Contacts::default()
        };
    }

    /// How firmly each boot is held where it's planted.
    #[func]
    fn planted(&self) -> PackedFloat64Array {
        PackedFloat64Array::from(self.contacts.planted)
    }

    #[func]
    fn set_planted(&mut self, planted: PackedFloat64Array) {
        self.contacts.planted = [planted[0], planted[1]];
    }

    /// Whether each boot may be planted when it next comes down.
    #[func]
    fn ready(&self) -> Array<bool> {
        Array::from(&self.contacts.ready)
    }

    /// The boot he is moving round under him as he turns on the spot, or -1.
    #[func]
    fn pivot(&self) -> i32 {
        self.contacts.pivot
    }

    /// The most a foot's correction has changed between two poses.
    #[func]
    fn most_change(&self) -> f64 {
        self.contacts.most_change
    }

    #[func]
    fn set_most_change(&mut self, to: f64) {
        self.contacts.most_change = to;
    }

    /// Sets his boots on the ground: planted ones stay where they came down,
    /// swinging ones keep clear of it, his pelvis comes down when a leg can't
    /// reach, and his soles take the slope. `feet` are the rifleman's own
    /// records of each boot ("locked", "point"); `changing`: he is still being
    /// blended from another kind of pose.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn plant(
        &mut self,
        speed: f64,
        dt: f64,
        crouch: f64,
        diagonal: f64,
        changing: bool,
        feet: VarArray,
        height: Callable,
        normal: Callable,
        ground_level: f64,
    ) {
        let ground = Ground {
            height,
            normal,
            level: ground_level,
        };
        let follow = 1.0 - (-16.0 * dt).exp();
        let forward = self.man.basis.orthonormalized().col_c();
        let yaw = (forward.x as f64).atan2(forward.z as f64);
        if speed > 0.25 || changing {
            self.contacts.pivot = -1;
        }
        // Running rolls over the forefoot instead of pinning the ankle in space.
        let forefoot = ((speed - 1.4) / 2.0).clamp(0.0, 1.0);
        let idle = 1.0 - smoothstep(0.05, 0.35, speed);
        let mut goals = [Vector3::ZERO; 2];
        let mut poles = [Vector3::ZERO; 2];
        let mut lower = 0.0f64;
        for side in 0..2 {
            let mut foot = feet.at(side).to::<VarDictionary>();
            let was_locked = foot.at("locked").to::<bool>();
            let old_point = foot.at("point").to::<Vector3>();
            let (mut locked, mut point) = (was_locked, old_point);
            let [thigh, shin, ankle, toe] = LEG[side].map(|j| self.world(self.named[j]).at);
            let [sole, toe_sole] = self.soles[side];
            let c = &mut self.contacts;
            // Preserve diagonal toe contact while the ankle rolls over it.
            let onto_toe = mix(forefoot, 1.0, diagonal * (1.0 - crouch));
            let support = ankle.lerp(toe, onto_toe as f32);
            let support_speed = if c.sampled {
                level(support - c.supports[side]).length() as f64 / dt.max(0.001)
            } else {
                0.0
            };
            c.supports[side] = support;
            let lift = (ankle.y - self.man.origin.y) as f64 - sole;
            let toe_lift = (toe.y - self.man.origin.y) as f64 - toe_sole;
            let support_lift = mix(lift, toe_lift, forefoot);
            let stance = 1.0 - smoothstep(0.015, 0.12, lift);
            c.down[side] = mix(c.down[side], stance.max(idle * crouch), follow);
            // Plant the corrected foot where it is, not the raw clip underneath its release offset.
            let landing = support + Vector3::new(c.offsets[side].x, 0.0, c.offsets[side].z);
            if changing {
                locked = false;
                c.ready[side] = true;
            } else if idle > 0.0 {
                if !locked {
                    c.yaw[side] = yaw;
                    point = landing;
                }
                locked = true;
            } else if support_lift > 0.065 {
                locked = false;
                c.ready[side] = true;
            } else if c.ready[side]
                // A low swing foot is not planted until its world motion slows near landing.
                && ((support_lift < 0.025 && support_speed < (speed * 0.75).max(0.8))
                    || (diagonal > 0.99 && toe_lift < 0.005))
            {
                c.yaw[side] = yaw;
                point = landing;
                locked = true;
                c.ready[side] = false;
                // The retained correction already reaches this anchor.
                c.planted[side] = 1.0;
            }
            // Earlier diagonal toe contact needs more travel before stretch release.
            let separation = level(support - point).length() as f64;
            // On a standing turn, replant one boot before the hips pull the other
            // across it. Keep the supporting boot on its world-space contact.
            let mut pivot_lift = 0.0;
            if c.pivot == -1
                && speed <= 0.25
                && locked
                && separation > 0.14
                && turn_between(c.yaw[side], yaw).abs() > PI / 12.0
            {
                c.pivot = side as i32;
                c.pivot_time = 0.0;
                c.pivot_from = point;
            }
            if c.pivot == side as i32 {
                c.pivot_time = (c.pivot_time + dt / 0.17).min(1.0);
                let part = smoothstep(0.0, 1.0, c.pivot_time);
                point = c.pivot_from.lerp(support, part as f32);
                pivot_lift = 0.055 * (PI * c.pivot_time).sin();
                if c.pivot_time >= 1.0 {
                    c.yaw[side] = yaw;
                    c.pivot = -1;
                }
            }
            if idle == 0.0 && separation > mix(0.28, 0.40, diagonal) {
                locked = false;
            }
            let leg = (thigh.distance_to(shin) + shin.distance_to(ankle)) as f64;
            if crouch > 0.5 && idle == 0.0 && locked {
                // Lift off before the planted leg reaches full extension during a reversal.
                let anchor = Vector3::new(point.x, ankle.y, point.z);
                if thigh.distance_to(anchor) as f64 > leg * 0.94 {
                    locked = false;
                }
            }
            if locked != was_locked {
                foot.set("locked", locked);
            }
            if point != old_point {
                foot.set("point", point);
            }
            c.planted[side] = toward(c.planted[side], f64::from(u8::from(locked)), dt * 12.0);
            // Keep planted support fixed until release rather than sliding toward the next pose.
            let held = c.planted[side] as f32;
            let mut goal = ankle;
            goal.x += (point.x - support.x) * held;
            goal.z += (point.z - support.z) * held;
            // Keep a fast swing clear of the ground before it decelerates into contact.
            let clearance = if locked {
                0.0
            } else {
                let (slow, fast) = ((speed * 0.75).max(0.8), (speed * 1.5).max(1.4));
                0.045 * smoothstep(slow, fast, support_speed)
            };
            let up = lift.max(clearance) * (1.0 - idle * crouch);
            goal.y = (ground.height(goal) + sole + pivot_lift + up) as f32;
            let offset = goal - ankle;
            // Follow a planted toe quickly; ease released feet back to the authored
            // swing, no further in one pose than a man posed seldom can hide.
            let step = if locked {
                dt * mix(4.0, 6.0, diagonal)
            } else {
                (dt * mix(3.0, 1.2, crouch)).min(0.08)
            };
            let now = c.offsets[side];
            let across = level(now).move_toward(level(offset), step as f32);
            let up = now.lerp(offset, follow as f32).y;
            c.offsets[side] = Vector3::new(across.x, up, across.y);
            let mut goal = ankle + c.offsets[side];
            // Ground clearance remains a hard constraint, unlike the contact weight.
            goal.y = goal.y.max((ground.height(goal) + sole) as f32);
            let slope = c.normals[side];
            let to = ground.normal(goal);
            c.normals[side] = turned(
                slerp(Joint::NONE.turn, arc(slope, to), follow as f32),
                slope,
            )
            .try_normalized()
            .unwrap_or(Vector3::UP);
            let length = leg - 0.004;
            let away = level(goal - thigh).length_squared() as f64;
            let reach = (length * length - away).max(0.01).sqrt();
            lower = lower.max((thigh.y - goal.y) as f64 - reach);
            goals[side] = goal;
            poles[side] = if crouch > 0.0 {
                let out = if side == 0 { -0.15 } else { 0.15 };
                self.man.basis * Vector3::new(out, 0.0, -1.0)
            } else {
                shin - thigh
            };
        }
        let c = &mut self.contacts;
        c.pelvis = if crouch > 0.5 {
            toward(c.pelvis, lower.min(0.25), dt * 0.4)
        } else {
            mix(c.pelvis, lower.min(0.25), follow)
        };
        self.sink(self.contacts.pelvis);
        // A stopped crouch plants both soles instead of freezing a lifted swing foot.
        let flat = (idle * crouch) as f32;
        for side in 0..2 {
            let [_, _, foot, toe] = LEG[side].map(|j| self.named[j]);
            let before = self.world(foot);
            self.solve_limb(LEG[side], goals[side], poles[side]);
            let mut ankle = self.world(foot);
            // Apply the slope to the authored toe-off rotation, not a replacement
            // rest pose. Fade it through the contact phase rather than flipping it.
            let tilt = slerp(
                Joint::NONE.turn,
                arc(Vector3::UP, self.contacts.normals[side]),
                self.contacts.down[side] as f32,
            );
            let level = self.man_turn() * self.flat[side].unwrap_or(Joint::NONE.turn);
            ankle.turn = tilt * slerp(before.turn, level, flat);
            self.set_world(foot, ankle);
            self.pose[toe].turn = slerp(self.pose[toe].turn, self.rests[toe].turn, flat);
            let c = &mut self.contacts;
            let correction = ankle.at - before.at;
            if c.sampled {
                let change = correction.distance_to(c.corrections[side]) as f64;
                c.most_change = c.most_change.max(change);
            }
            c.corrections[side] = correction;
        }
        self.contacts.sampled = true;
    }
}
