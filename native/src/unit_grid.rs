use std::cell::RefCell;
use std::collections::{HashMap, HashSet};

use godot::classes::Node3D;
use godot::prelude::*;

use crate::soldier_body::{row_of, squad_if, Row};

/// A unit the grid has met, and (a Soldier) his row in SoldierBody's table.
#[derive(Clone)]
struct Known {
    unit: Gd<Node3D>,
    row: Option<Row>,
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
    // the last build's list, and each unit's instance id (0: none)
    units: Vec<Option<Known>>,
    ids: Vec<i64>,
    // every unit met so far, by instance id: most are the same from one tick
    // to the next, so each is checked to be a Node3D, and his row looked for,
    // only the first time
    known: HashMap<i64, Known>,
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
    // (the names enemy_squads reads off each soldier, made once)
    names: Option<(StringName, StringName)>,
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

    /// The units in the cells round (x, z) out to r, not on `enemy_of`'s side
    /// nor on none when it is 0 or more, soldiers only if asked, standing
    /// within r of it now (the world's sum: dx * dx + dz * dz <= r * r, in
    /// doubles from the units' floats), and on another side than `not_team`
    /// and on a side when that is 0 or more: each handed to `f` in turn, with
    /// its place in the list. `wanted` is asked before a unit is measured.
    #[allow(clippy::too_many_arguments)]
    fn near_each(
        &self,
        x: f64,
        z: f64,
        r: f64,
        enemy_of: i32,
        soldiers_only: bool,
        not_team: i32,
        wanted: impl Fn(usize) -> bool,
        mut f: impl FnMut(usize, &Gd<Node3D>),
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
                    if !wanted(u) {
                        continue;
                    }
                    let Some(Known { unit: e, .. }) = &self.units[u] else {
                        continue;
                    };
                    let p = e.get_position();
                    let dx = p.x as f64 - x;
                    let dz = p.z as f64 - z;
                    if dx * dx + dz * dz <= r2 {
                        f(u, e);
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
        self.near_each(
            x,
            z,
            r,
            enemy_of,
            soldiers_only,
            not_team,
            |_| true,
            |_, e| out.push(&e.to_variant()),
        );
        out
    }

    /// The soldiers in the cells within w of the line a-b, as the world's own
    /// walk along it finds them, each handed to `f` in turn.
    fn line_each(
        &self,
        ax: f64,
        az: f64,
        bx: f64,
        bz: f64,
        w: f64,
        mut f: impl FnMut(&Gd<Node3D>),
    ) {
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
                    if let Some(k) = &self.units[u] {
                        f(&k.unit);
                    }
                }
            }
        }
    }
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
        let mut last = std::mem::take(&mut self.units);
        let last_ids = std::mem::take(&mut self.ids);
        self.team.clear();
        self.soldier.clear();
        if units.len() != n
            || xz.len() != n * 2
            || soldier.len() != n
            || cell.is_nan()
            || cell <= 0.0
        {
            return false;
        }
        self.cell = cell;
        self.team.extend_from_slice(team);
        self.soldier.extend(soldier.iter().map(|&s| s != 0));
        self.units.reserve(n);
        self.ids.reserve(n);
        // (the list is the last one over again but for who has come, gone or
        // been hidden: each is looked for where the last one's left off, and
        // only if he isn't there among all those met)
        let mut next = 0;
        for (u, v) in units.iter_shared().enumerate() {
            let id = v.object_id_unchecked().map_or(0, |id| id.to_i64());
            self.ids.push(id);
            let ahead = last_ids.iter().skip(next).take(4);
            if let Some(past) = ahead.into_iter().position(|&i| i == id) {
                next += past + 1;
                if let Some(k) = last[next - 1].take() {
                    self.units.push(Some(k));
                    continue;
                }
            }
            let mut unit = self.known.get(&id).cloned();
            if unit.is_none() && id != 0 {
                unit = v.try_to::<Gd<Node3D>>().ok().map(|e| Known {
                    unit: e,
                    row: if self.soldier[u] { row_of(id) } else { None },
                });
                if let Some(k) = &unit {
                    self.known.insert(id, k.clone());
                }
            }
            self.units.push(unit);
        }
        // (the units gone from the field: not kept past a few builds' worth)
        if self.known.len() > 2 * n + 64 {
            let here: HashSet<i64> = self.ids.iter().copied().collect();
            self.known.retain(|id, _| here.contains(id));
        }
        let mut keys: Vec<Option<(i64, i64)>> = Vec::with_capacity(n);
        let (mut x0, mut z0, mut x1, mut z1) = (i64::MAX, i64::MAX, i64::MIN, i64::MIN);
        for u in 0..n {
            let (x, z) = (xz[u * 2], xz[u * 2 + 1]);
            if self.units[u].is_none() || !x.is_finite() || !z.is_finite() {
                keys.push(None);
                continue;
            }
            let k = (self.key(x), self.key(z));
            x0 = x0.min(k.0);
            z0 = z0.min(k.1);
            x1 = x1.max(k.0);
            z1 = z1.max(k.1);
            keys.push(Some(k));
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
        let mut start = vec![0u32; cells + 1];
        let index = |k: (i64, i64)| ((k.0 - x0) * (z1 - z0 + 1) + (k.1 - z0)) as usize;
        for k in keys.iter().flatten() {
            start[index(*k) + 1] += 1;
        }
        for i in 0..cells {
            start[i + 1] += start[i];
        }
        let mut fill = start.clone();
        self.items = vec![0; start[cells] as usize];
        for (u, k) in keys.iter().enumerate() {
            if let Some(k) = k {
                let c = index(*k);
                self.items[fill[c] as usize] = u as i32;
                fill[c] += 1;
            }
        }
        self.start = start;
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
        for (u, _) in self.ids.iter().enumerate().filter(|(_, &i)| i == id) {
            self.units[u] = None;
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

    /// The soldiers within r of (x, z) now, on another side than `team` and
    /// on a side (World.enemy_squads_near).
    #[func]
    fn enemy_soldiers(&self, x: f64, z: f64, r: f64, team: i32) -> VarArray {
        self.near_impl(x, z, r, -1, true, team)
    }

    /// The soldiers in the cells within w of the line a-b (World.soldiers_by_line):
    /// the same cells, by the same sums, as the world's own walk along it.
    #[func]
    fn by_line(&self, ax: f64, az: f64, bx: f64, bz: f64, w: f64) -> VarArray {
        let mut out = VarArray::new();
        self.line_each(ax, az, bx, bz, w, |e| out.push(&e.to_variant()));
        out
    }

    /// Those of by_line's soldiers, in its order, who stand within `reach`
    /// of the line a-b on the ground now (World.soldiers_near_line). Every
    /// man within reach of the line in the air is among them: seen from
    /// above, the gap between a point and a line only ever looks shorter.
    #[func]
    fn by_line_within(&self, ax: f64, az: f64, bx: f64, bz: f64, w: f64, reach: f64) -> VarArray {
        let mut out = VarArray::new();
        self.line_each(ax, az, bx, bz, w, |e| {
            let p = e.get_position();
            if flat_dist_to_segment(p.x as f64, p.z as f64, ax, az, bx, bz) <= reach {
                out.push(&e.to_variant());
            }
        });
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
        // (a man's row says whether he lives and which squad is his; most
        // are in one that's listed already, and needn't even be measured)
        let listed: RefCell<Vec<Row>> = RefCell::default();
        let row = |u: usize| self.units[u].as_ref().and_then(|k| k.row);
        let wanted = |u: usize| match row(u).and_then(|r| squad_if(r, alive)) {
            Some(Some(sq)) => !listed.borrow().contains(&sq),
            Some(None) => false,
            None => true, // (no row: ask him below)
        };
        let mut seen: Vec<InstanceId> = Vec::new();
        self.near_each(x, z, r, -1, true, team, wanted, |u, e| {
            let squad = row(u).and_then(|r| squad_if(r, alive)).flatten();
            let sq = e.get(&squad_n);
            let Some(id) = sq.object_id_unchecked() else {
                return;
            };
            if squad.is_none() && e.get(&life_n).try_to::<i32>().ok() != Some(alive) {
                return;
            }
            listed.borrow_mut().extend(squad);
            if seen.contains(&id) {
                return;
            }
            seen.push(id);
            out.push(&sq);
        });
        out
    }
}
