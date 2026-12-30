//! The distant men drawn: which shared pose each is in, one MultiMesh a pose
//! and a square of the map, and the shapes of men something may hide from the
//! camera (SoldierViewBatch, which makes the poses and the groups' nodes).

use std::collections::HashMap;

use godot::classes::{RenderingServer, Resource};
use godot::prelude::*;

use super::view::{this_frames_pass, Picture};
use super::{LIFE_ALIVE, LIFE_DEAD, LIFE_DOWNED, POST_PRONE, POST_STAND, TABLE};

/// as SoldierViewBatch.CELL: the side of the squares men are drawn by
const CELL: f32 = 64.0;
/// How much room a group's box is given round its men (metres), so that men on
/// the move don't need a new one every frame, and how much larger than them it
/// may be before it's drawn in again.
const BOX_ROOM: f32 = 1.0;
const BOX_SLACK: f32 = 6.0;
/// how often a man is looked round for something that hides him (s)
const HIDEABLE_EVERY: f64 = 0.4;
/// as UnitSilhouette.COMRADE_NEAR, HIDDEN_REACH
const COMRADE_NEAR: f32 = 3.0;
const HIDDEN_REACH: f64 = 24.0;
/// TerrainMap.cov where there's heavy cover (HEAVY + 1)
const COV_HEAVY: u8 = 3;
/// a walking man's drawn stride goes on so many poses a second
const STRIDE_RATE: f64 = 8.0;
/// numbers a man takes in a MultiMesh's buffer
const FLOATS: usize = 12;
/// a group of men themselves, rather than of shapes (see SoldierDraw.add)
const MEN: i32 = i32::MIN;

/// place()'s answer is what it lacks, four numbers each: this and a man's place
/// in the list, whose kind has no poses yet, or a group's square, pose and
/// whose it is (MEN, or as SoldierViewBatch.shape_groups' keys have it).
const LACKS_KIND: i32 = i32::MAX;

type Key = (i32, i32, i32, i32);

/// The men in one pose in one square, as one MultiMesh.
struct Group {
    key: Key,
    mm: Gd<Resource>,
    rid: Rid,
    origin: Vector3,
    /// how far a man's pose reaches from his feet
    reach: f32,
    /// the men's transforms as the renderer takes them, FLOATS a man, sent
    /// in one call a frame
    buf: PackedFloat32Array,
    count: usize,
    /// how many it was last told to draw
    shown: usize,
    last_used: f64,
    /// where this frame's men stand, and the box the renderer last had
    low: Vector3,
    high: Vector3,
    bounds: Aabb,
}

impl Group {
    /// A man, his transform as drawn, added to this frame's.
    fn add(&mut self, xf: &Transform3D) {
        let o = self.count * FLOATS;
        if o + FLOATS > self.buf.len() {
            let grown = (self.count * 2).max(16);
            self.mm.set("instance_count", &(grown as i32).to_variant());
            self.buf.resize(grown * FLOATS);
        }
        let p = xf.origin - self.origin;
        let man = &mut self.buf.as_mut_slice()[o..o + FLOATS];
        for ((row, to), at) in (xf.basis.rows.iter())
            .zip(man.chunks_exact_mut(4))
            .zip([p.x, p.y, p.z])
        {
            to.copy_from_slice(&[row.x, row.y, row.z, at]);
        }
        if self.count == 0 {
            (self.low, self.high) = (p, p);
        } else {
            self.low = self.low.coord_min(p);
            self.high = self.high.coord_max(p);
        }
        self.count += 1;
    }

    /// This frame's men handed to the renderer.
    fn send(&mut self, server: &mut Gd<RenderingServer>) {
        if self.count > 0 {
            server.multimesh_set_buffer(self.rid, &self.buf);
            if self.fit() {
                server.multimesh_set_custom_aabb(self.rid, self.bounds);
            }
        }
        if self.shown != self.count {
            self.shown = self.count;
            (self.mm).set("visible_instance_count", &(self.count as i32).to_variant());
        }
    }

    /// Keeps the box close round the men (BOX_SLACK). The renderer takes one level of detail for the whole group,
    /// from the box's nearest point: with a box the size of the square, three
    /// men at its far side were drawn as finely as if they stood 70 m nearer.
    /// And a box at a fixed height missed men up on a hill altogether.
    /// Returns whether it's a new one.
    fn fit(&mut self) -> bool {
        let reach = Vector3::splat(self.reach);
        let (low, high) = (self.low - reach, self.high + reach);
        let (from, to) = (
            self.bounds.position,
            self.bounds.position + self.bounds.size,
        );
        let spare = self.bounds.size - (high - low);
        if spare.x < BOX_SLACK
            && spare.y < BOX_SLACK
            && spare.z < BOX_SLACK
            && from.coord_min(low) == from
            && to.coord_max(high) == to
        {
            return false;
        }
        let room = Vector3::splat(BOX_ROOM);
        self.bounds = Aabb::new(low - room, high - low + room * 2.0);
        true
    }
}

/// The ground as the look for something hiding a man reads it.
struct Hides<'a> {
    /// everything hides everyone (UnitSilhouette.everyone, or no ground)
    all: bool,
    woods: &'a [u8],
    solid: &'a [u8],
    cover: &'a [u8],
    /// TerrainMap.N and H
    n: i64,
    half: f64,
}

impl Hides<'_> {
    fn cell(&self, p: Vector3) -> usize {
        let along = |v: f32| ((v as f64 + self.half).floor() as i64).clamp(0, self.n - 1);
        (along(p.z) * self.n + along(p.x)) as usize
    }

    /// Whether a building or the trees may stand between a man at `at` and
    /// the camera at `eye` (as UnitSilhouette.may_be_hidden).
    fn man(&self, at: Vector3, eye: Vector3) -> bool {
        if self.all || !eye.is_finite() {
            return true;
        }
        let mut toward = Vector3::new(eye.x - at.x, 0.0, eye.z - at.z);
        toward = if toward.length_squared() > 0.01 {
            toward.normalized()
        } else {
            Vector3::ZERO
        };
        let mut d = 0.0;
        while d <= HIDDEN_REACH {
            let i = self.cell(at + toward * d as f32);
            if self.woods[i] > 0 || self.solid[i] > 0 || self.cover[i] == COV_HEAVY {
                return true;
            }
            d += 1.5;
        }
        false
    }
}

/// Where the men stood a moment ago, by COMRADE_NEAR squares: who has another
/// close in front of him. (World.soldiers_near only knows on the host.)
#[derive(Default)]
struct Places {
    /// the world time they were taken at
    at: Option<f64>,
    men: HashMap<(i32, i32), Vec<Vector3>>,
}

impl Places {
    fn square(p: Vector3) -> (i32, i32) {
        (
            (p.x / COMRADE_NEAR).floor() as i32,
            (p.z / COMRADE_NEAR).floor() as i32,
        )
    }

    fn take(&mut self, slots: &[i32], time: f64) {
        if self
            .at
            .is_some_and(|at| (time - at).abs() <= HIDEABLE_EVERY)
        {
            return;
        }
        self.at = Some(time);
        self.men.clear();
        for &slot in slots {
            let Some(me) = TABLE.with_borrow(|t| {
                let m = &t.men[slot as usize];
                (!m.gone && !m.riding).then(|| m.me.clone()).flatten()
            }) else {
                continue;
            };
            if me.is_instance_valid() && me.is_visible() {
                let p = me.get_position();
                self.men.entry(Self::square(p)).or_default().push(p);
            }
        }
    }

    /// Whether another stands close by between a man at `at` and the camera.
    fn in_front(&self, at: Vector3, eye: Vector3) -> bool {
        if !eye.is_finite() {
            return false;
        }
        let toward = Vector3::new(eye.x - at.x, 0.0, eye.z - at.z);
        let (x, z) = Self::square(at);
        (x - 1..=x + 1)
            .flat_map(|x| (z - 1..=z + 1).map(move |z| (x, z)))
            .filter_map(|square| self.men.get(&square))
            .flatten()
            .any(|p| {
                let gap = Vector3::new(p.x - at.x, 0.0, p.z - at.z);
                let d2 = gap.length_squared();
                // (over a hand's breadth: not the man himself, moved a little since)
                d2 < COMRADE_NEAR * COMRADE_NEAR && d2 > 0.09 && gap.dot(toward) > 0.0
            })
    }
}

/// Whether a square of the map may be in the picture. A full neighbouring
/// square is kept for edge shadows, but men across the rest of the map aren't
/// uploaded merely for the renderer to discard them.
fn square_seen(picture: &Picture, (x, z): (i32, i32)) -> bool {
    let center = Vector3::new((x as f32 + 0.5) * CELL, 0.0, (z as f32 + 0.5) * CELL);
    picture.may_hold(center, Vector3::new(CELL * 1.5, 64.0, CELL * 1.5))
}

/// The groups the distant men and the shapes are drawn by, and what's sent
/// of them each frame. SoldierViewBatch owns it, and makes and frees the
/// groups' nodes.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct SoldierDraw {
    base: Base<RefCounted>,
    groups: Vec<Option<Group>>,
    free: Vec<usize>,
    by_key: HashMap<Key, usize>,
    /// the groups with men this frame, in the order they were first needed,
    /// and those that had some the last
    active: Vec<usize>,
    before: Vec<usize>,
    /// poses known to be ready
    ready: Vec<bool>,
    places: Places,
}

impl SoldierDraw {
    /// Whether a pose is ready to draw: once it is, it stays so.
    fn is_ready(&mut self, pose: i32, poses: &VarDictionary) -> bool {
        let i = pose as usize;
        if self.ready.get(i).copied().unwrap_or(false) {
            return true;
        }
        if !poses.contains_key(pose) {
            return false;
        }
        if self.ready.len() <= i {
            self.ready.resize(i + 1, false);
        }
        self.ready[i] = true;
        true
    }

    /// Puts a man in his group; false if there's none yet.
    fn put(&mut self, key: Key, xf: &Transform3D, time: f64) -> bool {
        let Some(&id) = self.by_key.get(&key) else {
            return false;
        };
        let Some(group) = &mut self.groups[id] else {
            return false;
        };
        if group.count == 0 {
            group.last_used = time;
            self.active.push(id);
        }
        group.add(xf);
        true
    }

    fn group(&self, id: i32) -> Option<&Group> {
        self.groups.get(id as usize)?.as_ref()
    }
}

#[godot_api]
impl SoldierDraw {
    /// A new group, drawn by the MultiMesh `mm` (with room for so many men,
    /// and that box round them) round `origin`: the men of `pose` in the
    /// square `cell`, or with `shape`, the shapes of some of them (its own
    /// number for whom: SoldierViewBatch.shape_groups' keys). Returns its id.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn add(
        &mut self,
        mm: Gd<Resource>,
        room: i32,
        bounds: Aabb,
        origin: Vector3,
        reach: f64,
        cell: Vector2i,
        pose: i32,
        shape: bool,
        whose: i32,
        time: f64,
    ) -> i32 {
        let key = (cell.x, cell.y, pose, if shape { whose } else { MEN });
        let mut buf = PackedFloat32Array::new();
        buf.resize(room as usize * FLOATS);
        let group = Group {
            key,
            rid: mm.get_rid(),
            bounds,
            mm,
            origin,
            reach: reach as f32,
            buf,
            count: 0,
            shown: 0,
            last_used: time,
            low: Vector3::ZERO,
            high: Vector3::ZERO,
        };
        let id = self.free.pop().unwrap_or_else(|| {
            self.groups.push(None);
            self.groups.len() - 1
        });
        self.groups[id] = Some(group);
        self.by_key.insert(key, id);
        id as i32
    }

    /// Lets a group go (its node is freed).
    #[func]
    fn remove(&mut self, id: i32) {
        let id = id as usize;
        if let Some(group) = self.groups.get_mut(id).and_then(Option::take) {
            self.by_key.remove(&group.key);
            self.active.retain(|&a| a != id);
            self.before.retain(|&a| a != id);
            self.free.push(id);
        }
    }

    /// Begins a frame: nobody is placed yet.
    #[func]
    fn begin(&mut self) {
        self.before = std::mem::take(&mut self.active);
        for &id in &self.before {
            if let Some(group) = &mut self.groups[id] {
                group.count = 0;
            }
        }
    }

    /// Puts every man in these rows who is drawn as the distant figure, or as
    /// a shape, in his group for this frame. `planes` is the view camera's
    /// frustum (none: everywhere is looked at) and `eye` where it is (not
    /// finite: unknown); `shapes` whether men are drawn as shapes at all, and
    /// `everyone` whether they all are, `woods`, `solid` and `cover` being the
    /// ground's (TerrainMap's; empty: none); `poses` SoldierViewBatch's own,
    /// and `stand_in` its pose for a side whose man's isn't ready.
    ///
    /// Returns what it lacks (LACKS_KIND, or a group's square, pose and
    /// number), and then has placed nobody: SoldierViewBatch makes that and
    /// asks again. With `whatever` it places those it can.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn place(
        &mut self,
        slots: PackedInt32Array,
        time: f64,
        view_team: i32,
        planes: Array<Plane>,
        eye: Vector3,
        shapes: bool,
        everyone: bool,
        woods: PackedByteArray,
        solid: PackedByteArray,
        cover: PackedByteArray,
        poses: VarDictionary,
        stand_in: VarDictionary,
        whatever: bool,
    ) -> PackedInt32Array {
        let men = slots.as_slice();
        let cells = woods.len().min(solid.len()).min(cover.len());
        let n = (cells as f64).sqrt() as i64;
        let hides = Hides {
            all: everyone || cells == 0,
            woods: woods.as_slice(),
            solid: solid.as_slice(),
            cover: cover.as_slice(),
            n,
            half: n as f64 / 2.0,
        };
        let picture = (!planes.is_empty()).then(|| Picture::of(&planes));
        let mut squares: HashMap<(i32, i32), bool> = HashMap::new();
        let mut last: Option<((i32, i32), bool)> = None;
        let mut lacks: Vec<Key> = Vec::new();
        let mut lack = |key: Key| {
            if !lacks.contains(&key) {
                lacks.push(key);
            }
        };
        let walk_clock = (time * STRIDE_RATE) as i64;
        let pass = this_frames_pass();
        for (i, &slot) in men.iter().enumerate() {
            let slot = slot as usize;
            let Some((me, lod, shape, look, known)) = TABLE.with_borrow(|t| {
                let m = &t.men[slot];
                // (the man the player looks out of: the distant figure would
                // stand round the lens)
                if m.gone || m.view.inside {
                    return None;
                }
                // (a man riding is drawn sitting in his vehicle, and the dead lie as they fell)
                let may = shapes && m.life != LIFE_DEAD && !m.riding;
                let held = m.view.hide_look;
                // (the last look still holds for nearly every man)
                let look = may && (held == 0.0 || time >= held.abs() - 1.0);
                let shape = may && held > 0.0;
                if !(m.view.lod || look || shape) {
                    return None;
                }
                // (a distant figure this frame's view_men has just looked
                // at: shown, and where it left him)
                let known =
                    (m.view.lod && pass == Some(m.view.node_pass)).then_some(m.view.node_xf);
                let me = m.me.clone()?;
                Some((me, m.view.lod, shape, look, known))
            }) else {
                continue;
            };
            let xf = match known {
                Some(xf) => xf,
                None => {
                    if !me.is_instance_valid() || !me.is_visible() {
                        continue;
                    }
                    me.get_transform()
                }
            };
            let at = xf.origin;
            let mut shape = shape;
            if look {
                shape = hides.man(at, eye);
                let crowded = shape && {
                    self.places.take(men, time);
                    self.places.in_front(at, eye)
                };
                TABLE.with_borrow_mut(|t| {
                    let m = &mut t.men[slot];
                    // (spread out over the frames: not every man at once)
                    let later = 0.75 + 0.5 * m.eid.rem_euclid(8) as f64 / 8.0;
                    let again = time + HIDEABLE_EVERY * later + 1.0;
                    m.view.hide_look = if shape { again } else { -again };
                    m.view.crowded = crowded;
                });
            }
            if !lod && !shape {
                continue;
            }
            let cell = ((at.x / CELL).floor() as i32, (at.z / CELL).floor() as i32);
            if let Some(picture) = picture.as_ref().filter(|_| at.y.abs() < 60.0) {
                // (a squad stands together: most men are in the square of the man before)
                let seen = match last {
                    Some((square, seen)) if square == cell => seen,
                    _ => *(squares.entry(cell)).or_insert_with(|| square_seen(picture, cell)),
                };
                last = Some((cell, seen));
                if !seen {
                    continue;
                }
            }
            let (base, step, team, offset, crowded) = TABLE.with_borrow(|t| {
                let m = &t.men[slot];
                let posture = if m.life == LIFE_DEAD || m.life == LIFE_DOWNED {
                    POST_PRONE
                } else if m.posture_now > POST_PRONE {
                    POST_STAND
                } else {
                    m.posture_now
                };
                // By how he moves, not what he's doing: a man firing or reloading on
                // the move still strides, and one marked WALK while held at a door stands.
                let walking = m.life == LIFE_ALIVE && m.view.speed > 0.25;
                let stride = if walking {
                    (walk_clock + m.eid as i64).rem_euclid(4) as i32 + 1
                } else {
                    0
                };
                let known = m.view.pose >= 0 && m.view.pose_team == m.team;
                (
                    known.then_some(m.view.pose),
                    posture * 5 + stride,
                    m.team,
                    m.view.offset,
                    m.view.crowded,
                )
            });
            let Some(base) = base else {
                lack((LACKS_KIND, i as i32, 0, 0));
                continue;
            };
            let pose = if self.is_ready(base + step, &poses) {
                base + step
            } else if self.is_ready(base, &poses) {
                base
            } else if let Some(other) = stand_in.get(team) {
                other.to::<i32>()
            } else {
                continue;
            };
            let drawn = xf * offset;
            let key = (cell.0, cell.1, pose, MEN);
            if lod && !self.put(key, &drawn, time) {
                lack(key);
            }
            let key = (
                cell.0,
                cell.1,
                pose,
                view_team + if crowded { 10 } else { 0 },
            );
            if shape && !self.put(key, &drawn, time) {
                lack(key);
            }
        }
        if !lacks.is_empty() && !whatever {
            // (asked again from the start, once what's lacking is made)
            for id in self.active.drain(..) {
                if let Some(group) = &mut self.groups[id] {
                    group.count = 0;
                }
            }
        }
        lacks
            .iter()
            .flat_map(|&(a, b, c, d)| [a, b, c, d])
            .collect()
    }

    /// Hands this frame's men to the renderer, and empties the groups that
    /// had some the last frame and have none now.
    #[func]
    fn send(&mut self) {
        let mut server = RenderingServer::singleton();
        for id in std::mem::take(&mut self.before) {
            if let Some(group) = self.groups[id].as_mut().filter(|g| g.count == 0) {
                group.send(&mut server);
            }
        }
        for &id in &self.active {
            if let Some(group) = &mut self.groups[id] {
                group.send(&mut server);
            }
        }
    }

    /// The groups with men in them this frame.
    #[func]
    fn active(&self) -> PackedInt32Array {
        self.active.iter().map(|&id| id as i32).collect()
    }

    #[func]
    fn count(&self, id: i32) -> i32 {
        self.group(id).map_or(0, |g| g.count as i32)
    }

    #[func]
    fn last_used(&self, id: i32) -> f64 {
        self.group(id).map_or(0.0, |g| g.last_used)
    }

    /// The box round a group's men, and their transforms, as last sent.
    #[func]
    fn bounds(&self, id: i32) -> Aabb {
        self.group(id).map_or(Aabb::default(), |g| g.bounds)
    }

    #[func]
    fn buffer(&self, id: i32) -> PackedFloat32Array {
        self.group(id)
            .map_or_else(PackedFloat32Array::new, |g| g.buf.clone())
    }

    /// Whether men in a square of the map are drawn, seen through a camera with
    /// these planes (square_seen).
    #[func]
    fn sees_square(cell: Vector2i, planes: Array<Plane>) -> bool {
        square_seen(&Picture::of(&planes), (cell.x, cell.y))
    }

    /// What the last look round a man (his row) found: 0 nothing may hide
    /// him, 1 something may, 2 and another man stands in front of him.
    #[func]
    fn hidden(slot: i32) -> i32 {
        TABLE.with_borrow(|t| {
            let v = &t.men[slot as usize].view;
            if v.hide_look <= 0.0 {
                0
            } else {
                1 + v.crowded as i32
            }
        })
    }
}
