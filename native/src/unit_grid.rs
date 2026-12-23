use std::collections::{HashMap, HashSet};
use std::hash::{BuildHasherDefault, Hasher};

use godot::classes::Node3D;
use godot::prelude::*;
use godot::sys;

use crate::soldier_body::{
    neighbour, row_of, skips_round, squad_row, Row, LIFE_ALIVE, LIFE_DEAD, LIFE_HIDDEN,
};
use crate::structure_grid::StructureGrid;

/// Hashes an instance id: they're the engine's own, so nothing like the
/// standard hasher's guard against chosen keys is called for.
#[derive(Default)]
struct IdHasher(u64);

impl Hasher for IdHasher {
    fn finish(&self) -> u64 {
        self.0
    }
    fn write(&mut self, bytes: &[u8]) {
        for &b in bytes {
            self.write_i64(i64::from(b));
        }
    }
    fn write_i64(&mut self, id: i64) {
        // (the table picks its slot by the low bits: the mixed ones come down)
        self.0 = (self.0 ^ id as u64)
            .wrapping_mul(0x9E37_79B9_7F4A_7C15)
            .rotate_left(26);
    }
}

/// A unit, and a soldier's row in SoldierBody's table.
#[derive(Clone)]
struct Unit {
    node: Gd<Node3D>,
    // the unit as the scripts gave it: what a list hands back to them (making
    // one from the node looks it up in the engine again)
    given: Variant,
    row: Option<Row>,
}

/// Reads where a unit stands. A big fight asks thousands of times a tick, and
/// before each call the bindings look the unit up in the engine's list of
/// everything alive, a good part of what a search costs. A soldier's row
/// says as much for less: it's freed with him, and what was held of it no
/// longer fits (`neighbour`). So a man whose row still stands has his position
/// read straight from the engine. Anyone else goes through the bindings, which
/// check him as they always did.
#[derive(Clone, Copy)]
struct Whereabouts {
    get_position: sys::GDExtensionMethodBindPtr,
    call: unsafe extern "C" fn(
        sys::GDExtensionMethodBindPtr,
        sys::GDExtensionObjectPtr,
        *const sys::GDExtensionConstTypePtr,
        sys::GDExtensionTypePtr,
    ),
}

impl Whereabouts {
    /// None if the engine doesn't know Node3D.get_position by its hash.
    fn find() -> Option<Whereabouts> {
        let class = StringName::from("Node3D");
        let method = StringName::from("get_position");
        // SAFETY: the engine is up (a func of a registered class is running),
        // and both names are live StringNames.
        let get_position = unsafe {
            sys::interface_fn!(classdb_get_method_bind)(
                class.string_sys(),
                method.string_sys(),
                3360562783,
            )
        };
        (!get_position.is_null()).then(|| Whereabouts {
            get_position,
            call: sys::interface_fn!(object_method_bind_ptrcall),
        })
    }
}

impl Unit {
    fn position(&self, ask: Option<Whereabouts>) -> Vector3 {
        let there = self.row.is_some_and(|row| neighbour(row).is_some());
        let Some(ask) = ask.filter(|_| there) else {
            return self.node.get_position();
        };
        let mut at = Vector3::ZERO;
        // SAFETY: the node is a Node3D (checked when it was met) and alive:
        // his row is freed with the soldier who owns it, and it hasn't been.
        // get_position takes nothing and answers with a Vector3.
        unsafe {
            (ask.call)(
                ask.get_position,
                self.node.obj_sys(),
                std::ptr::null(),
                &mut at as *mut Vector3 as sys::GDExtensionTypePtr,
            );
        }
        at
    }
}

/// Every soldier (not hidden) and vehicle, filed in square cells by where it
/// stood at the start of a tick: what World asks "who is near here" of all
/// through the tick. It answers with the units themselves, in the order the
/// world's own cell lookups gave (cells by x then z, and within a cell in the
/// order the units came), each measured from where it stands now, as the
/// world measured them (a man who has moved since is found in the cell he
/// started the tick in, as he was in the world's cells). A unit the world
/// takes off the field during the tick is forgotten and never touched again.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct UnitGrid {
    base: Base<RefCounted>,
    cell: f64,
    units: Vec<Option<Unit>>,
    // (each one's instance id, 0 for none: most stand at the same place in
    // the list from one tick to the next, and are left as they are)
    ids: Vec<i64>,
    // every unit met so far, by instance id: when one leaves the list those
    // after it move up, and each is checked to be a Node3D only the first time
    known: HashMap<i64, Unit, BuildHasherDefault<IdHasher>>,
    team: Vec<i32>,
    soldier: Vec<bool>,
    // the cells over the units' bounding box, x-major: cell i holds
    // items[start[i]..start[i + 1]]
    cx0: i64,
    cz0: i64,
    w: i64,
    h: i64,
    start: Vec<u32>,
    items: Vec<i32>,
    keys: Vec<Option<(i64, i64)>>,
    // (the names enemy_squads reads off each soldier, made once)
    names: Option<(StringName, StringName)>,
    // (how a man's position is read: found with the first units filed)
    ask: Option<Whereabouts>,
}

impl UnitGrid {
    fn key(&self, v: f64) -> i64 {
        (v / self.cell).floor() as i64
    }

    fn cell_items(&self, cx: i64, cz: i64) -> &[i32] {
        if cx < self.cx0 || cz < self.cz0 || cx >= self.cx0 + self.w || cz >= self.cz0 + self.h {
            return &[];
        }
        let i = ((cx - self.cx0) * self.h + (cz - self.cz0)) as usize;
        &self.items[self.start[i] as usize..self.start[i + 1] as usize]
    }

    /// Small foot searches see the same cells in the same order as
    /// soldiers(), but need neither a list of men nor a second position
    /// read. Cell membership is fixed for the tick, positions are live.
    fn foot_cells(&self, p: Vector3, r: f64) -> impl Iterator<Item = (i64, &Unit)> {
        let (x, z) = (f64::from(p.x), f64::from(p.z));
        (self.key(x - r)..=self.key(x + r)).flat_map(move |cx| {
            (self.key(z - r)..=self.key(z + r)).flat_map(move |cz| {
                self.cell_items(cx, cz).iter().filter_map(|&i| {
                    let i = i as usize;
                    if !self.soldier[i] {
                        return None;
                    }
                    Some((self.ids[i], self.units[i].as_ref()?))
                })
            })
        })
    }

    /// The units in the cells round (x, z) out to r, not on `enemy_of`'s side
    /// nor on none when it is 0 or more, soldiers only if asked, standing
    /// within r of it now (the world's sum: dx * dx + dz * dz <= r * r, in
    /// doubles from the units' floats), and on another side than `not_team`
    /// and on a side when that is 0 or more: each handed to `f` in turn.
    #[allow(clippy::too_many_arguments)]
    fn near_each(
        &self,
        x: f64,
        z: f64,
        r: f64,
        enemy_of: i32,
        soldiers_only: bool,
        not_team: i32,
        mut f: impl FnMut(&Unit),
    ) {
        if self.start.is_empty() {
            return;
        }
        let r2 = r * r;
        for cx in self.key(x - r)..=self.key(x + r) {
            for cz in self.key(z - r)..=self.key(z + r) {
                for &i in self.cell_items(cx, cz) {
                    let u = i as usize;
                    if soldiers_only && !self.soldier[u] {
                        continue;
                    }
                    let t = self.team[u];
                    if enemy_of >= 0 && (t == enemy_of || t < 0) {
                        continue;
                    }
                    if not_team >= 0 && (t == not_team || t < 0) {
                        continue;
                    }
                    let Some(e) = &self.units[u] else { continue };
                    let p = e.position(self.ask);
                    let dx = p.x as f64 - x;
                    let dz = p.z as f64 - z;
                    if dx * dx + dz * dz <= r2 {
                        f(e);
                    }
                }
            }
        }
    }

    fn near_impl(
        &self,
        x: f64,
        z: f64,
        r: f64,
        enemy_of: i32,
        soldiers_only: bool,
        not_team: i32,
    ) -> VarArray {
        let mut out = VarArray::new();
        self.near_each(x, z, r, enemy_of, soldiers_only, not_team, |e| {
            out.push(&e.given)
        });
        out
    }

    /// The soldiers in the cells within w of the line a-b, as the world's own
    /// walk along it finds them, each handed to `f` in turn.
    fn line_each(&self, ax: f64, az: f64, bx: f64, bz: f64, w: f64, mut f: impl FnMut(&Unit)) {
        if self.start.is_empty() {
            return;
        }
        let pad = w + 0.01;
        let dx = bx - ax;
        for x in self.key(ax.min(bx) - pad)..=self.key(ax.max(bx) + pad) {
            let mut t0 = 0.0;
            let mut t1 = 1.0;
            if dx.abs() > 0.000001 {
                let u0 = (x as f64 * self.cell - pad - ax) / dx;
                let u1 = ((x + 1) as f64 * self.cell + pad - ax) / dx;
                t0 = f64::max(0.0, u0.min(u1));
                t1 = f64::min(1.0, u0.max(u1));
                if t0 > t1 {
                    continue;
                }
            }
            let za = az + (bz - az) * t0;
            let zb = az + (bz - az) * t1;
            for z in self.key(za.min(zb) - pad)..=self.key(za.max(zb) + pad) {
                for &i in self.cell_items(x, z) {
                    let u = i as usize;
                    if !self.soldier[u] {
                        continue;
                    }
                    if let Some(e) = &self.units[u] {
                        f(e);
                    }
                }
            }
        }
    }
}

// As near_each: subtract in doubles before testing the radius.
fn in_reach(a: Vector3, b: Vector3, radius: f64) -> bool {
    let dx = f64::from(a.x) - f64::from(b.x);
    let dz = f64::from(a.z) - f64::from(b.z);
    dx * dx + dz * dz <= radius * radius
}

/// How far (x, z) is from the segment a-b on the ground, in doubles.
fn flat_dist_to_segment(x: f64, z: f64, ax: f64, az: f64, bx: f64, bz: f64) -> f64 {
    let (abx, abz) = (bx - ax, bz - az);
    let l2 = abx * abx + abz * abz;
    let t = if l2 > 0.0 {
        (((x - ax) * abx + (z - az) * abz) / l2).clamp(0.0, 1.0)
    } else {
        0.0
    };
    let (qx, qz) = (ax + abx * t - x, az + abz * t - z);
    (qx * qx + qz * qz).sqrt()
}

#[godot_api]
impl UnitGrid {
    /// The units (soldiers and vehicles), their x and z in pairs, their
    /// sides, and whether each is a soldier (1) or not (0). False (and an
    /// empty grid) if the arrays don't agree; a unit that isn't a Node3D, or
    /// stands somewhere that isn't finite, is in no cell.
    #[func]
    fn rebuild(
        &mut self,
        cell: f64,
        units: AnyArray,
        xz: PackedFloat64Array,
        team: PackedInt32Array,
        soldier: PackedByteArray,
    ) -> bool {
        let xz = xz.as_slice();
        let team = team.as_slice();
        let soldier = soldier.as_slice();
        let n = team.len();
        self.start.clear();
        self.items.clear();
        self.team.clear();
        self.soldier.clear();
        if units.len() != n
            || xz.len() != n * 2
            || soldier.len() != n
            || cell.is_nan()
            || cell <= 0.0
        {
            self.units.clear();
            self.ids.clear();
            return false;
        }
        self.cell = cell;
        self.ask = self.ask.or_else(Whereabouts::find);
        self.team.extend_from_slice(team);
        self.soldier.extend(soldier.iter().map(|&s| s != 0));
        self.units.resize(n, None);
        self.ids.resize(n, 0);
        for (u, v) in units.iter_shared().enumerate() {
            let id = v.object_id_unchecked().map_or(0, |id| id.to_i64());
            if id != 0 && id == self.ids[u] {
                continue;
            }
            self.units[u] = match self.known.get(&id) {
                Some(e) => Some(e.clone()),
                None => v.try_to::<Gd<Node3D>>().ok().map(|node| {
                    let row = if self.soldier[u] { row_of(&node) } else { None };
                    let given = v.clone();
                    let e = Unit { node, given, row };
                    self.known.insert(id, e.clone());
                    e
                }),
            };
            self.ids[u] = if self.units[u].is_some() { id } else { 0 };
        }
        // (the units gone from the field: not kept past a few builds' worth)
        if self.known.len() > 2 * n + 64 {
            let here: HashSet<i64> = self.ids.iter().copied().collect();
            self.known.retain(|id, _| here.contains(id));
        }
        self.keys.clear();
        let (mut x0, mut z0, mut x1, mut z1) = (i64::MAX, i64::MAX, i64::MIN, i64::MIN);
        for u in 0..n {
            let (x, z) = (xz[u * 2], xz[u * 2 + 1]);
            if self.units[u].is_none() || !x.is_finite() || !z.is_finite() {
                self.keys.push(None);
                continue;
            }
            let k = (self.key(x), self.key(z));
            x0 = x0.min(k.0);
            z0 = z0.min(k.1);
            x1 = x1.max(k.0);
            z1 = z1.max(k.1);
            self.keys.push(Some(k));
        }
        if x0 > x1 {
            self.w = 0;
            self.h = 0;
            return true;
        }
        self.cx0 = x0;
        self.cz0 = z0;
        self.w = x1 - x0 + 1;
        self.h = z1 - z0 + 1;
        let cells = (self.w * self.h) as usize;
        // a count of each cell, then where each starts, then the units in the
        // order they came (a counting sort keeps that order within a cell)
        self.start.resize(cells + 1, 0);
        let index = |k: (i64, i64)| ((k.0 - x0) * (z1 - z0 + 1) + (k.1 - z0)) as usize;
        for k in self.keys.iter().flatten() {
            self.start[index(*k)] += 1;
        }
        crate::cell_ends(&mut self.start);
        self.items.resize(self.start[cells] as usize, 0);
        for (u, k) in self.keys.iter().enumerate().rev() {
            if let Some(k) = k {
                let c = index(*k);
                self.start[c] -= 1;
                self.items[self.start[c] as usize] = u as i32;
            }
        }
        true
    }

    /// This unit has left the field: it is never named or touched again
    /// (nothing, if it wasn't in the list the grid was last built from).
    #[func]
    fn forget(&mut self, unit: Variant) {
        let Some(id) = unit.object_id_unchecked() else {
            return;
        };
        let id = id.to_i64();
        self.known.remove(&id);
        if let Some(u) = self.ids.iter().position(|&i| i == id) {
            self.units[u] = None;
            self.ids[u] = 0;
        }
    }

    /// The units within r of (x, z) now, not on `enemy_of`'s side nor on
    /// none when it's 0 or more (World.units_near).
    #[func]
    fn near(&self, x: f64, z: f64, r: f64, enemy_of: i32) -> VarArray {
        self.near_impl(x, z, r, enemy_of, false, -1)
    }

    /// The soldiers within r of (x, z) now (World.soldiers_near).
    #[func]
    fn soldiers(&self, x: f64, z: f64, r: f64) -> VarArray {
        self.near_impl(x, z, r, -1, true, -1)
    }

    /// Of the units in `who`, each last heard of at the time beside it in
    /// `seen`, those heard of in the last `max_age` seconds and standing on a
    /// house's floor now: where each is in the list, and what
    /// `StructureGrid.floor_at` says of him, by turns, in the list's order. The
    /// fallen may be left out, and one since freed always is.
    /// (Squad.building_contacts)
    #[func]
    fn housed(
        &self,
        houses: Gd<StructureGrid>,
        who: AnyArray,
        seen: PackedFloat64Array,
        now: f64,
        max_age: f64,
        side: f64,
    ) -> VarArray {
        let houses = houses.bind();
        let mut out = VarArray::new();
        for (i, (given, &t)) in who.iter_shared().zip(seen.as_slice()).enumerate() {
            if now - t > max_age {
                continue;
            }
            // (a man met before whose row still stands is alive in the engine
            // and can be asked straight away, see Whereabouts)
            let met = given
                .object_id_unchecked()
                .and_then(|id| self.known.get(&id.to_i64()));
            let row = met.and_then(|unit| unit.row).and_then(neighbour);
            let at = match (met, row) {
                (Some(_), Some((_, life))) if life != LIFE_ALIVE => continue,
                (Some(unit), Some(_)) => unit.position(self.ask),
                _ => match given.try_to::<Gd<Node3D>>() {
                    Ok(node) => node.get_position(),
                    Err(_) => continue,
                },
            };
            let floor = houses.on_floor(at, side);
            if !floor.is_nil() {
                out.push(&(i as i64).to_variant());
                out.push(&floor);
            }
        }
        out
    }

    /// The soldiers within r of (x, z) now, on another side than `team` and
    /// on a side (World.enemy_squads_near).
    #[func]
    fn enemy_soldiers(&self, x: f64, z: f64, r: f64, team: i32) -> VarArray {
        self.near_impl(x, z, r, -1, true, team)
    }

    /// The first opponent within arm's reach. The script checks whether
    /// he is being flung and continues the search itself in that rare case.
    #[func]
    fn melee_candidate(&self, p: Vector3, team: i32, radius: f64) -> Option<Gd<Node3D>> {
        if self.start.is_empty() {
            return None;
        }
        for (_, unit) in self.foot_cells(p, radius) {
            if unit
                .row
                .and_then(neighbour)
                .is_some_and(|(side, life)| side < 0 || side == team || life != LIFE_ALIVE)
            {
                continue;
            }
            let at = unit.position(self.ask);
            if in_reach(p, at, radius) {
                return Some(unit.node.clone());
            }
        }
        None
    }

    /// Soldier._compute_sep_work. Men standing on top of each other pick
    /// a direction with the battle's dice. Leave that whole search to the
    /// script so the draws and the vector additions keep their order.
    #[func]
    fn separation(&self, p: Vector3, own_id: i64, radius: f64) -> Vector3 {
        let mut push = Vector3::ZERO;
        if self.start.is_empty() {
            return push;
        }
        for (id, unit) in self.foot_cells(p, radius) {
            if id == own_id {
                continue;
            }
            let at = unit.position(self.ask);
            if !in_reach(p, at, radius) {
                continue;
            }
            let Some((_, life)) = unit.row.and_then(neighbour) else {
                return Vector3::INF;
            };
            if life == LIFE_HIDDEN || life == LIFE_DEAD {
                continue;
            }
            let d = Vector3::new(p.x - at.x, 0.0, p.z - at.z);
            let len = d.length();
            if f64::from(len) < 0.01 {
                return Vector3::INF;
            }
            push += (d / len) * (radius - f64::from(len)) as f32;
        }
        push
    }

    /// The soldiers in the cells within w of the line a-b (World.soldiers_by_line):
    /// the same cells, by the same sums, as the world's own walk along it.
    #[func]
    fn by_line(&self, ax: f64, az: f64, bx: f64, bz: f64, w: f64) -> VarArray {
        let mut out = VarArray::new();
        self.line_each(ax, az, bx, bz, w, |e| out.push(&e.given));
        out
    }

    /// Those of by_line's soldiers, in its order, who stand within `reach`
    /// of the line a-b on the ground now (World.soldiers_near_line). Every
    /// man within reach of the line in the air is among them: seen from
    /// above, the gap between a point and a line only ever looks shorter.
    #[func]
    fn by_line_within(&self, ax: f64, az: f64, bx: f64, bz: f64, w: f64, reach: f64) -> VarArray {
        let mut out = VarArray::new();
        self.line_each(ax, az, bx, bz, w, |unit| {
            let p = unit.position(self.ask);
            if flat_dist_to_segment(p.x as f64, p.z as f64, ax, az, bx, bz) <= reach {
                out.push(&unit.given);
            }
        });
        out
    }

    /// Combat._suppress needs both the man and how closely the round
    /// passed him. Walk the cells once, in firing order, measuring only
    /// those who can be shaken. Keep Defs.dist_point_segment's float
    /// vectors and double division, including for a shot of zero length.
    #[func]
    fn near_misses(&self, a: Vector3, b: Vector3, radius: f64, team: i32) -> VarArray {
        let mut out = VarArray::new();
        let ab = b - a;
        let l2 = f64::from(ab.length_squared());
        self.line_each(
            a.x.into(),
            a.z.into(),
            b.x.into(),
            b.z.into(),
            radius,
            |unit| {
                if unit.row.is_some_and(|row| skips_round(row, team)) {
                    return;
                }
                let p = unit.position(self.ask) + Vector3::UP;
                let closest = if l2 < 0.0001 {
                    a
                } else {
                    let t = (f64::from((p - a).dot(ab)) / l2).clamp(0.0, 1.0);
                    a + ab * t as f32
                };
                let d = f64::from(p.distance_to(closest));
                if d < radius {
                    out.push(&unit.given);
                    out.push(&d.to_variant());
                }
            },
        );
        out
    }

    /// The squads, each once and in the order their men come, of the soldiers
    /// within r of (x, z) now on another side than `team` and on a side, who
    /// are in a squad and whose life is `alive` (World.enemy_squads_near).
    #[func]
    fn enemy_squads(&mut self, x: f64, z: f64, r: f64, team: i32, alive: i32) -> VarArray {
        let (squad_n, life_n) = self
            .names
            .get_or_insert_with(|| (StringName::from("squad"), StringName::from("life")))
            .clone();
        let mut out = VarArray::new();
        let mut seen: Vec<InstanceId> = Vec::new();
        let mut seen_rows: Vec<Row> = Vec::new();
        self.near_each(x, z, r, -1, true, team, |e| {
            // (his row knows his squad and his life: only the first man of
            // each squad is asked for it)
            let known = e.row.and_then(|r| squad_row(r, alive).ok());
            if let Some(squad) = known {
                match squad {
                    Some(row) if !seen_rows.contains(&row) => {
                        seen_rows.push(row);
                        out.push(&e.node.get(&squad_n));
                    }
                    _ => {}
                }
                return;
            }
            let sq = e.node.get(&squad_n);
            let Some(id) = sq.object_id_unchecked() else {
                return;
            };
            if e.node.get(&life_n).try_to::<i32>().ok() != Some(alive) || seen.contains(&id) {
                return;
            }
            seen.push(id);
            out.push(&sq);
        });
        out
    }
}
