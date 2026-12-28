use godot::classes::Node3D;
use godot::prelude::*;

mod contacts;

/// A bone's place: its turn and where it is. The captured characters' bones
/// never stretch, so nothing here carries a scale.
#[derive(Clone, Copy)]
struct Joint {
    turn: Quaternion,
    at: Vector3,
}

impl Joint {
    const NONE: Joint = Joint {
        turn: Quaternion::IDENTITY,
        at: Vector3::ZERO,
    };

    fn of(xf: &Transform3D) -> Joint {
        Joint {
            turn: xf.basis.orthonormalized().get_quaternion(),
            at: xf.origin,
        }
    }

    fn place(self) -> Transform3D {
        Transform3D::new(Basis::from_quaternion(self.turn), self.at)
    }

    fn packed(self) -> Vector4 {
        let q = self.turn;
        Vector4::new(q.x, q.y, q.z, q.w)
    }

    /// `inner`, which is given in this one's space.
    fn then(self, inner: Joint) -> Joint {
        Joint {
            turn: (self.turn * inner.turn).normalized(),
            at: self.at + turned(self.turn, inner.at),
        }
    }

    /// `outer` as seen from this one.
    fn within(self, outer: Joint) -> Joint {
        let back = self.turn.inverse();
        Joint {
            turn: (back * outer.turn).normalized(),
            at: turned(back, outer.at - self.at),
        }
    }

    fn toward(self, to: Joint, weight: f32) -> Joint {
        Joint {
            turn: slerp(self.turn, to.turn, weight),
            at: self.at.lerp(to.at, weight),
        }
    }
}

fn turned(q: Quaternion, v: Vector3) -> Vector3 {
    let axis = Vector3::new(q.x, q.y, q.z);
    let twice = axis.cross(v) * 2.0;
    v + twice * q.w + axis.cross(twice)
}

/// The engine's Quaternion.slerp, the short way round.
fn slerp(a: Quaternion, b: Quaternion, weight: f32) -> Quaternion {
    let mut cosine = a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w;
    let b = if cosine < 0.0 {
        cosine = -cosine;
        Quaternion::new(-b.x, -b.y, -b.z, -b.w)
    } else {
        b
    };
    let (from, to) = if 1.0 - cosine > 0.00001 {
        let angle = cosine.acos();
        let sine = angle.sin();
        (
            ((1.0 - weight) * angle).sin() / sine,
            (weight * angle).sin() / sine,
        )
    } else {
        (1.0 - weight, weight)
    };
    Quaternion::new(
        a.x * from + b.x * to,
        a.y * from + b.y * to,
        a.z * from + b.z * to,
        a.w * from + b.w * to,
    )
    .normalized()
}

/// The shortest turn that takes one direction to another.
fn arc(from: Vector3, to: Vector3) -> Quaternion {
    let (Some(from), Some(to)) = (from.try_normalized(), to.try_normalized()) else {
        return Joint::NONE.turn;
    };
    Quaternion::from_rotation_arc(from, to)
}

fn smoothstep(from: f64, to: f64, x: f64) -> f64 {
    let s = ((x - from) / (to - from)).clamp(0.0, 1.0);
    s * s * (3.0 - 2.0 * s)
}

fn toward(from: f64, to: f64, step: f64) -> f64 {
    if (to - from).abs() <= step {
        to
    } else {
        from + (to - from).signum() * step
    }
}

/// Every bone's pose through one captured clip, 30 frames a second and the
/// clip's last instant, for one character model: made once and shared by every
/// man who wears it.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct PoseClip {
    base: Base<RefCounted>,
    #[var]
    length: f64,
    /// Intervals: it holds one more pose than this.
    #[var]
    frames: i32,
    #[var]
    bones: i32,
    poses: Vec<Joint>,
}

#[godot_api]
impl PoseClip {
    /// The skeleton as it stands now is the clip's next frame.
    #[func]
    fn add_frame(&mut self, mut skeleton: Gd<Node3D>) {
        self.poses.extend(read(&mut skeleton, self.bones as usize));
    }

    /// The bones' places, frame after frame.
    #[func]
    fn positions(&self) -> PackedVector3Array {
        self.poses.iter().map(|joint| joint.at).collect()
    }

    /// The bones' turns, frame after frame.
    #[func]
    fn turns(&self) -> PackedVector4Array {
        self.poses.iter().map(|joint| joint.packed()).collect()
    }
}

impl PoseClip {
    /// The frame a time falls in and how far it is to the next (kept inside the clip).
    fn frame_of(&self, seconds: f64) -> (usize, f32) {
        if self.length <= 0.0 {
            return (0, 0.0);
        }
        let most = self.frames as f64;
        let at = ((seconds / self.length).clamp(0.0, 1.0) * most).min(most - 0.0001);
        (at as usize, at.fract() as f32)
    }

    fn whole(&self) -> bool {
        self.bones > 0 && self.poses.len() == ((self.frames + 1) * self.bones) as usize
    }

    fn sample(&self, (frame, part): (usize, f32), bone: usize) -> Joint {
        let bones = self.bones as usize;
        let a = frame * bones + bone;
        self.poses[a].toward(self.poses[a + bones], part)
    }
}

fn read(skeleton: &mut Gd<Node3D>, bones: usize) -> Vec<Joint> {
    let get = StringName::from("get_bone_pose");
    (0..bones as i32)
        .map(|i| Joint::of(&skeleton.call(&get, &[i.to_variant()]).to::<Transform3D>()))
        .collect()
}

/// One of the captured gaits, and what lines it up with the others.
struct Gait {
    clip: Gd<PoseClip>,
    offset: f64,
    /// where both ankles and both toes go through its cycle, 64 steps of four
    path: Vec<Vector3>,
}

const PATH: usize = 64;

/// The joints that are asked for by name, in the order `JOINTS` names them.
const HIPS: usize = 0;
const SPINE: usize = 1;
const LEG: [[usize; 4]; 2] = [[2, 3, 4, 5], [6, 7, 8, 9]];
const ARM: [[usize; 4]; 2] = [[10, 11, 12, 13], [14, 15, 16, 17]];
const JOINTS: [&str; 18] = [
    "Hips",
    "Spine",
    "LeftUpLeg",
    "LeftLeg",
    "LeftFoot",
    "LeftToeBase",
    "RightUpLeg",
    "RightLeg",
    "RightFoot",
    "RightToeBase",
    "LeftArm",
    "LeftForeArm",
    "LeftHand",
    "LeftHandMiddle1",
    "RightArm",
    "RightForeArm",
    "RightHand",
    "RightHandMiddle1",
];

/// One close-up man's captured rifle pose, worked out away from his skeleton:
/// the clips mixed, his feet set on the ground and his hands on the rifle.
/// rifle_animation_controller.gd says what he is doing and calls these in
/// turn; `begin` takes where he is, and `positions`
/// and `turns` are the result.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct ManPose {
    base: Base<RefCounted>,
    parents: Vec<i32>,
    rests: Vec<Joint>,
    upper: Vec<bool>,
    named: [usize; JOINTS.len()],
    // each foot's and toe's height over the ground at rest, and each foot's turn
    soles: [[f64; 2]; 2],
    flat: [Option<Quaternion>; 2],
    gaits: Vec<Gait>,
    crouches: Vec<Gait>,
    pose: Vec<Joint>,
    crouch: Vec<Joint>,
    stance: Vec<Joint>,
    // where he and his skeleton are
    man: Transform3D,
    man_turn: Option<Quaternion>,
    skeleton: Transform3D,
    skeleton_back: Transform3D,
    skeleton_turn: Option<Quaternion>,
    contacts: contacts::Contacts,
}

impl ManPose {
    fn man_turn(&self) -> Quaternion {
        self.man_turn.unwrap_or(Joint::NONE.turn)
    }

    fn skeleton_turn(&self) -> Quaternion {
        self.skeleton_turn.unwrap_or(Joint::NONE.turn)
    }

    /// A bone's place in his skeleton.
    fn inner(&self, bone: usize) -> Joint {
        let mut joint = self.pose[bone];
        let mut parent = self.parents[bone];
        while parent >= 0 {
            joint = self.pose[parent as usize].then(joint);
            parent = self.parents[parent as usize];
        }
        joint
    }

    /// A bone's place in the world.
    fn world(&self, bone: usize) -> Joint {
        let inner = self.inner(bone);
        Joint {
            turn: (self.skeleton_turn() * inner.turn).normalized(),
            at: self.skeleton * inner.at,
        }
    }

    fn set_world(&mut self, bone: usize, to: Joint) {
        let inner = Joint {
            turn: (self.skeleton_turn().inverse() * to.turn).normalized(),
            at: self.skeleton_back * to.at,
        };
        let parent = self.parents[bone];
        self.pose[bone] = if parent < 0 {
            inner
        } else {
            self.inner(parent as usize).within(inner)
        };
    }

    /// SkinnedRifleman.solve_limb: the two bones keep their lengths and bend
    /// towards the pole, and the end keeps its turn.
    fn solve_limb(&mut self, [a, b, c, _]: [usize; 4], goal: Vector3, pole: Vector3) {
        let (ia, ib, ic) = (self.named[a], self.named[b], self.named[c]);
        let (mut pa, pb, pc) = (self.world(ia), self.world(ib), self.world(ic));
        let upper = pa.at.distance_to(pb.at) as f64;
        let lower = pb.at.distance_to(pc.at) as f64;
        let offset = goal - pa.at;
        let distance = (offset.length() as f64)
            .min(upper + lower - 0.001)
            .max((upper - lower).abs() + 0.001);
        let axis = offset.normalized_or_zero();
        let mut bend = pole - axis * pole.dot(axis);
        if bend.length_squared() < 0.001 {
            bend = Vector3::RIGHT - axis * axis.x;
        }
        let bend = bend.normalized_or_zero();
        let along = (upper * upper - lower * lower + distance * distance) / (2.0 * distance);
        let out = (upper * upper - along * along).max(0.0).sqrt();
        let elbow = pa.at + axis * along as f32 + bend * out as f32;
        pa.turn = arc(pb.at - pa.at, elbow - pa.at) * pa.turn;
        self.set_world(ia, pa);
        let mut pb = self.world(ib);
        let end = self.world(ic);
        pb.turn = arc(end.at - pb.at, goal - pb.at) * pb.turn;
        self.set_world(ib, pb);
        let mut end = self.world(ic);
        end.turn = pc.turn;
        self.set_world(ic, end);
    }

    /// Runs `change` over his hips and spine's bones without turning his aim.
    fn keeping_aim(&mut self, change: impl FnOnce(&mut Self)) {
        let (hips, spine) = (self.named[HIPS], self.named[SPINE]);
        let aim = self.pose[hips].turn * self.pose[spine].turn;
        change(self);
        self.pose[spine].turn = (self.pose[hips].turn.inverse() * aim).normalized();
    }
}

#[godot_api]
impl ManPose {
    /// Takes the skeleton he's posed on: `bones` are its bones by name, and
    /// `rests` where each rests in the man's own space.
    #[func]
    fn setup(
        &mut self,
        mut skeleton: Gd<Node3D>,
        bones: VarDictionary,
        rests: Array<Transform3D>,
    ) -> bool {
        let count = rests.len();
        for (place, name) in self.named.iter_mut().zip(JOINTS) {
            let Some(bone) = bones.get(name) else {
                godot_error!("ManPose: this character has no {name}");
                return false;
            };
            *place = bone.to::<i32>() as usize;
        }
        let of = |i: usize| [(i as i32).to_variant()];
        self.parents = (0..count)
            .map(|i| skeleton.call("get_bone_parent", &of(i)).to())
            .collect();
        self.rests = (0..count)
            .map(|i| Joint::of(&skeleton.call("get_bone_rest", &of(i)).to::<Transform3D>()))
            .collect();
        self.upper = (0..count)
            .map(|i| {
                let mut bone = i as i32;
                while bone >= 0 && bone as usize != self.named[SPINE] {
                    bone = self.parents[bone as usize];
                }
                bone >= 0
            })
            .collect();
        for (side, leg) in LEG.into_iter().enumerate() {
            let foot = rests.at(self.named[leg[2]]);
            let toe = rests.at(self.named[leg[3]]);
            self.soles[side] = [foot.origin.y as f64, toe.origin.y as f64];
            self.flat[side] = Some(Joint::of(&foot).turn);
        }
        self.pose = self.rests.clone();
        self.crouch = self.rests.clone();
        true
    }

    /// The next gait he can be mixed from, standing: `offset` lines its stride
    /// up with the others', `path` is where its feet go.
    #[func]
    fn add_gait(&mut self, clip: Gd<PoseClip>, offset: f64, path: PackedVector3Array) {
        assert!(clip.bind().whole() && path.len() == PATH * 4);
        let path = path.to_vec();
        self.gaits.push(Gait { clip, offset, path });
    }

    /// The next of the eight ways he can walk crouched.
    #[func]
    fn add_crouch(&mut self, clip: Gd<PoseClip>, offset: f64) {
        assert!(clip.bind().whole());
        let path = Vec::new();
        self.crouches.push(Gait { clip, offset, path });
    }

    /// Where he and his skeleton stand in the world for what follows.
    #[func]
    fn begin(&mut self, man: Transform3D, skeleton: Transform3D) {
        self.man = man;
        self.man_turn = Some(Joint::of(&man).turn);
        self.skeleton = skeleton;
        self.skeleton_back = skeleton.affine_inverse();
        self.skeleton_turn = Some(Joint::of(&skeleton).turn);
    }

    /// Where every bone is on its parent, for his skeleton to be given. (The
    /// script gives it: its calls to a skeleton take a fifth of the time they
    /// would from here.)
    #[func]
    fn positions(&self) -> PackedVector3Array {
        self.pose.iter().map(|joint| joint.at).collect()
    }

    /// How every bone is turned on its parent.
    #[func]
    fn turns(&self) -> PackedVector4Array {
        self.pose.iter().map(|joint| joint.packed()).collect()
    }

    /// Takes every bone's pose as his skeleton has it.
    #[func]
    fn take(&mut self, positions: PackedVector3Array, turns: PackedVector4Array) {
        assert!(positions.len() == self.rests.len() && turns.len() == positions.len());
        self.pose = std::iter::zip(positions.as_slice(), turns.as_slice())
            .map(|(&at, q)| Joint {
                turn: Quaternion::new(q.x, q.y, q.z, q.w),
                at,
            })
            .collect();
    }

    #[func]
    fn joint(&self, bone: i32) -> Transform3D {
        self.world(bone as usize).place()
    }

    #[func]
    fn set_joint(&mut self, bone: i32, to: Transform3D) {
        self.set_world(bone as usize, Joint::of(&to));
    }

    /// Turns a bone where it is, in its parent's space, by part of `by`.
    #[func]
    fn turn(&mut self, bone: i32, by: Quaternion, weight: f64) {
        let joint = &mut self.pose[bone as usize];
        joint.turn = (joint.turn * slerp(Joint::NONE.turn, by, weight as f32)).normalized();
    }

    /// The gaits mixed by their weights, each eased back to its first frame
    /// over the last tenth of its cycle, so that the loop closes without a pop.
    /// Several are mixed as offsets from the bind pose, one after another.
    #[func]
    fn walk(&mut self, weights: PackedFloat64Array, phase: f64, elapsed: f64) {
        let mixed = weights.as_slice();
        let count = mixed.iter().filter(|&&w| w > 0.0001).count();
        if count == 0 || mixed.len() != self.gaits.len() {
            return;
        }
        let total: f64 = mixed.iter().filter(|&&w| w > 0.0001).sum();
        let mut sum = vec![Joint::NONE; if count > 1 { self.pose.len() } else { 0 }];
        for (i, gait) in self.gaits.iter().enumerate() {
            if mixed[i] <= 0.0001 {
                continue;
            }
            let clip = gait.clip.bind();
            let (seconds, seam) = if i == 0 {
                (elapsed.rem_euclid(clip.length), 0.0)
            } else {
                let cycle = (phase + gait.offset).rem_euclid(1.0);
                (cycle * clip.length, smoothstep(0.9, 1.0, cycle))
            };
            let at = clip.frame_of(seconds);
            if count == 1 {
                for (bone, pose) in self.pose.iter_mut().enumerate() {
                    let sample = clip.sample(at, bone);
                    *pose = if seam > 0.0 {
                        sample.toward(clip.poses[bone], seam as f32)
                    } else {
                        sample
                    };
                }
                return;
            }
            let share = mixed[i] / total;
            for (at, weight) in [(at, share * (1.0 - seam)), ((0, 0.0), share * seam)] {
                if weight <= 0.0 {
                    continue;
                }
                let weight = weight as f32;
                for (bone, sum) in sum.iter_mut().enumerate() {
                    let (sample, rest) = (clip.sample(at, bone), self.rests[bone]);
                    sum.at += (sample.at - rest.at) * weight;
                    let off = rest.turn.inverse() * sample.turn;
                    sum.turn = (sum.turn * slerp(Joint::NONE.turn, off, weight)).normalized();
                }
            }
        }
        for (bone, pose) in self.pose.iter_mut().enumerate() {
            let rest = self.rests[bone];
            *pose = Joint {
                turn: (rest.turn * sum[bone].turn).normalized(),
                at: rest.at + sum[bone].at,
            };
        }
    }

    /// Blended joint turns can let a diagonal swing sink towards the floor: his
    /// feet follow the gaits' own paths, mixed, by `weight`.
    #[func]
    fn follow_paths(&mut self, weights: PackedFloat64Array, phase: f64, elapsed: f64, weight: f64) {
        let mut goals = [Vector3::ZERO; 4];
        for (i, (gait, &share)) in self.gaits.iter().zip(weights.as_slice()).enumerate() {
            if share <= 0.0001 {
                continue;
            }
            let cycle = if i == 0 {
                (elapsed / gait.clip.bind().length).rem_euclid(1.0)
            } else {
                (phase + gait.offset).rem_euclid(1.0)
            };
            let at = cycle * PATH as f64;
            let frame = (at as usize).min(PATH - 1);
            for (k, goal) in goals.iter_mut().enumerate() {
                let next = gait.path[(frame + 1) % PATH * 4 + k];
                let mut point = gait.path[frame * 4 + k].lerp(next, (at - frame as f64) as f32);
                if i != 0 {
                    point = point.lerp(gait.path[k], smoothstep(0.9, 1.0, cycle) as f32);
                }
                *goal += point * share as f32;
            }
        }
        let weight = weight as f32;
        for (side, leg) in LEG.into_iter().enumerate() {
            let [thigh, shin, foot, toe] = leg.map(|j| self.named[j]);
            let ankle = self.world(foot);
            let to_toe = self.world(toe).at - ankle.at;
            let pole = self.world(shin).at - self.world(thigh).at;
            let goal = ankle.at.lerp(self.man * goals[side], weight);
            self.solve_limb(leg, goal, pole);
            let along = self.man.basis * (goals[side + 2] - goals[side]);
            let turn = slerp(Joint::NONE.turn, arc(to_toe, along), weight);
            let mut planted = self.world(foot);
            planted.turn = turn * ankle.turn;
            self.set_world(foot, planted);
        }
    }

    /// The crouched walks mixed by weight, which add up to about one.
    #[func]
    fn walk_crouched(&mut self, weights: PackedFloat64Array, phase: f64) {
        let mut total = 0.0;
        for (gait, &weight) in self.crouches.iter().zip(weights.as_slice()) {
            if weight < 0.0001 {
                continue;
            }
            total += weight;
            let clip = gait.clip.bind();
            let at = clip.frame_of((phase + gait.offset).rem_euclid(1.0) * clip.length);
            for (bone, pose) in self.crouch.iter_mut().enumerate() {
                if !self.upper[bone] {
                    let sample = clip.sample(at, bone);
                    *pose = if total == weight {
                        sample
                    } else {
                        pose.toward(sample, (weight / total) as f32)
                    };
                }
            }
        }
    }

    /// The skeleton's pose taken as his crouch (a character with no crouched walks).
    #[func]
    fn take_crouch(&mut self, mut skeleton: Gd<Node3D>) {
        let taken = read(&mut skeleton, self.rests.len());
        for (bone, joint) in taken.into_iter().enumerate() {
            if !self.upper[bone] {
                self.crouch[bone] = joint;
            }
        }
    }

    /// His legs and pelvis brought into the crouch by weight; he aims as he did.
    #[func]
    fn blend_crouch(&mut self, weight: f64) {
        self.keeping_aim(|man| {
            for bone in 0..man.pose.len() {
                if !man.upper[bone] {
                    man.pose[bone] = man.pose[bone].toward(man.crouch[bone], weight as f32);
                }
            }
        });
    }

    /// Remembers how his skeleton stands, to change stance from.
    #[func]
    fn hold_stance(&mut self, mut skeleton: Gd<Node3D>) {
        self.stance = read(&mut skeleton, self.rests.len());
    }

    /// Kneeling down or standing up, `seconds` into it; he aims as he did.
    #[func]
    fn change_stance(&mut self, clip: Gd<PoseClip>, seconds: f64, weight: f64) {
        let clip = clip.bind();
        let at = clip.frame_of(seconds.min(clip.length));
        let from = smoothstep(0.0, 0.12, seconds) as f32;
        let held = seconds < 0.12 && self.stance.len() == self.pose.len();
        self.keeping_aim(|man| {
            for bone in 0..man.pose.len() {
                if man.upper[bone] {
                    continue;
                }
                let mut sample = clip.sample(at, bone);
                if held {
                    sample = man.stance[bone].toward(sample, from);
                }
                man.pose[bone] = man.pose[bone].toward(sample, weight as f32);
            }
        });
    }

    /// Reloading, `seconds` in: his arms and back only, on the hips he has.
    #[func]
    fn reload(&mut self, clip: Gd<PoseClip>, seconds: f64, weight: f64) {
        let clip = clip.bind();
        let at = clip.frame_of(seconds);
        let (hips, spine) = (self.named[HIPS], self.named[SPINE]);
        let square = self.pose[hips].turn.inverse() * clip.sample(at, hips).turn;
        for bone in 0..self.pose.len() {
            if !self.upper[bone] {
                continue;
            }
            let mut sample = clip.sample(at, bone);
            if bone == spine {
                sample.turn = (square * sample.turn).normalized();
            }
            self.pose[bone] = self.pose[bone].toward(sample, weight as f32);
        }
    }

    /// Any other clip on his whole body, `seconds` in. His hips keep their
    /// place in a jump (`hips`: 1), whose height is his body's, or take only the
    /// clip's height as he lands (2).
    #[func]
    fn act(&mut self, clip: Gd<PoseClip>, seconds: f64, weight: f64, hips: i32) {
        let clip = clip.bind();
        let at = clip.frame_of(seconds);
        for bone in 0..self.pose.len() {
            let mut sample = clip.sample(at, bone);
            if hips != 0 && bone == self.named[HIPS] {
                let height = sample.at.y;
                sample.at = self.pose[bone].at;
                if hips == 2 {
                    sample.at.y = height;
                }
            }
            self.pose[bone] = self.pose[bone].toward(sample, weight as f32);
        }
    }

    /// The whole of him as he is in a clip, `seconds` in.
    #[func]
    fn play(&mut self, clip: Gd<PoseClip>, seconds: f64) {
        let clip = clip.bind();
        let at = clip.frame_of(seconds);
        self.pose = (0..self.rests.len())
            .map(|bone| clip.sample(at, bone))
            .collect();
    }

    /// Part of the way from an earlier pose to this one.
    #[func]
    fn blend_from(&mut self, earlier: Array<Transform3D>, weight: f64) {
        for (pose, from) in self.pose.iter_mut().zip(earlier.iter_shared()) {
            *pose = Joint::of(&from).toward(*pose, weight as f32);
        }
    }

    /// His hips let down, and everything on them.
    #[func]
    fn sink(&mut self, by: f64) {
        let hips = self.named[HIPS];
        let mut pelvis = self.world(hips);
        pelvis.at.y -= by as f32;
        self.set_world(hips, pelvis);
    }

    /// SkinnedRifleman.solve_limb, on an arm (0 the left, 1 the right).
    #[func]
    fn reach(&mut self, side: i32, goal: Vector3, pole: Vector3) {
        self.solve_limb(ARM[side as usize], goal, pole);
    }

    /// Both hands on his rifle, which is at `gun`: `socket` is where it sits in
    /// his right hand, `support` where his left palm goes on it and `grip` how
    /// that hand is turned. Returns where the rifle ends up.
    #[func]
    fn hold(
        &mut self,
        mut gun: Transform3D,
        socket: Transform3D,
        grip: Basis,
        support: Vector3,
        weight: f64,
    ) -> Transform3D {
        let [left_arm, left_elbow, left_hand, finger] = ARM[0].map(|j| self.named[j]);
        let right_hand = self.named[ARM[1][2]];
        let hand = self.world(left_hand);
        let palm = turned(hand.turn.inverse(), self.world(finger).at - hand.at) * 0.65;
        let grip = Transform3D::new(grip, support - grip * palm);
        if weight == 1.0 {
            // Blended shoulders can put the rifle beyond his arms' reach: the
            // rifle comes to him before either hand is placed.
            let to_hand = socket.affine_inverse();
            for _ in 0..3 {
                for (side, arm) in ARM.into_iter().enumerate() {
                    let [shoulder, elbow, wrist, _] = arm.map(|j| self.world(self.named[j]).at);
                    let reach = shoulder.distance_to(elbow) + elbow.distance_to(wrist) - 0.008;
                    let goal = (gun * if side == 0 { grip } else { to_hand }).origin;
                    let delta = goal - shoulder;
                    if delta.length() > reach {
                        gun.origin += shoulder + delta.normalized() * reach - goal;
                    }
                }
            }
            let goal = gun * to_hand;
            let pole = self.man.basis * Vector3::new(1.0, -0.5, 0.2);
            self.solve_limb(ARM[1], goal.origin, pole);
            gun = self.world(right_hand).place() * socket;
        }
        let hand = self.world(left_hand);
        let hold = hand.toward(Joint::of(&(gun * grip)), weight as f32);
        let pole = self.world(left_elbow).at - self.world(left_arm).at;
        self.solve_limb(ARM[0], hold.at, pole);
        let mut hand = self.world(left_hand);
        hand.turn = hold.turn;
        self.set_world(left_hand, hand);
        gun
    }
}
