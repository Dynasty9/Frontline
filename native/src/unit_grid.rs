use godot::prelude::*;

/// Where every soldier (not hidden) and vehicle stood at the start of a tick,
/// in square cells: what World asks "who is near here" of all through the
/// tick. Built once a tick from flat arrays (no Godot objects), it names the
/// units that may be near, by their places in the list the world built it
/// from, in the order the world's own cell lookups gave (cells by x then z,
/// and within a cell in the order the units came); the world then measures
/// each from where it is now. A soldier who stood farther off than the
/// distance asked plus some slack is left out, so the world measures only
/// those who can be in reach.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct UnitGrid {
    base: Base<RefCounted>,
    cell: f64,
    x: Vec<f64>,
    z: Vec<f64>,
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

    /// The units the world's cells round (x, z) out to r hold, not on
    /// `enemy_of`'s side nor on none when it is 0 or more, soldiers only if
    /// asked: all the vehicles, and the soldiers who stood within r + slack
    /// when the grid was built (the world measures each from where he is now).
    fn near_impl(
        &self,
        x: f64,
        z: f64,
        r: f64,
        slack: f64,
        enemy_of: i32,
        soldiers_only: bool,
    ) -> Vec<i32> {
        let mut out = Vec::new();
        if self.start.is_empty() {
            return out;
        }
        let reach = r + slack;
        let reach2 = reach * reach;
        for cx in self.key(x - r)..=self.key(x + r) {
            for cz in self.key(z - r)..=self.key(z + r) {
                for &i in self.cell_items(cx, cz) {
                    let u = i as usize;
                    if soldiers_only && !self.soldier[u] {
                        continue;
                    }
                    if enemy_of >= 0 && (self.team[u] == enemy_of || self.team[u] < 0) {
                        continue;
                    }
                    if !self.soldier[u] {
                        out.push(i);
                        continue;
                    }
                    let dx = self.x[u] - x;
                    let dz = self.z[u] - z;
                    if dx * dx + dz * dz <= reach2 {
                        out.push(i);
                    }
                }
            }
        }
        out
    }
}

#[godot_api]
impl UnitGrid {
    /// The units' x and z in pairs, their sides, and whether each is a
    /// soldier (1) or not (0). False (and an empty grid) if the arrays don't
    /// agree; a unit at a position that isn't finite is left out of every cell.
    #[func]
    fn rebuild(
        &mut self,
        cell: f64,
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
        self.x.clear();
        self.z.clear();
        self.team.clear();
        self.soldier.clear();
        if xz.len() != n * 2 || soldier.len() != n || cell.is_nan() || cell <= 0.0 {
            return false;
        }
        self.cell = cell;
        self.x.extend(xz.iter().step_by(2));
        self.z.extend(xz.iter().skip(1).step_by(2));
        self.team.extend_from_slice(team);
        self.soldier.extend(soldier.iter().map(|&s| s != 0));
        let mut keys: Vec<Option<(i64, i64)>> = Vec::with_capacity(n);
        let (mut x0, mut z0, mut x1, mut z1) = (i64::MAX, i64::MAX, i64::MIN, i64::MIN);
        for u in 0..n {
            let (x, z) = (self.x[u], self.z[u]);
            if !x.is_finite() || !z.is_finite() {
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

    /// The units that may be within r of (x, z), not on `enemy_of`'s side
    /// nor on none when it's 0 or more (World.units_near).
    #[func]
    fn near(&self, x: f64, z: f64, r: f64, slack: f64, enemy_of: i32) -> PackedInt32Array {
        PackedInt32Array::from(self.near_impl(x, z, r, slack, enemy_of, false).as_slice())
    }

    /// The soldiers who may be within r of (x, z) (World.soldiers_near).
    #[func]
    fn soldiers(&self, x: f64, z: f64, r: f64, slack: f64) -> PackedInt32Array {
        PackedInt32Array::from(self.near_impl(x, z, r, slack, -1, true).as_slice())
    }

    /// The soldiers who may be within r of (x, z), on another side than
    /// `team` and on a side (World.enemy_squads_near).
    #[func]
    fn enemy_soldiers(&self, x: f64, z: f64, r: f64, slack: f64, team: i32) -> PackedInt32Array {
        let mut out = self.near_impl(x, z, r, slack, -1, true);
        out.retain(|&i| {
            let t = self.team[i as usize];
            t != team && t >= 0
        });
        PackedInt32Array::from(out.as_slice())
    }

    /// The soldiers in the cells within w of the line a-b (World.soldiers_by_line):
    /// the same cells, by the same sums, as the world's own walk along it.
    #[func]
    fn by_line(&self, ax: f64, az: f64, bx: f64, bz: f64, w: f64) -> PackedInt32Array {
        let mut out = Vec::new();
        if self.start.is_empty() {
            return PackedInt32Array::new();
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
                    if self.soldier[i as usize] {
                        out.push(i);
                    }
                }
            }
        }
        PackedInt32Array::from(out.as_slice())
    }
}
