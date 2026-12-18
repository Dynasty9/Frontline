use godot::prelude::*;
use std::collections::HashMap;
use std::sync::atomic::{AtomicUsize, Ordering};

/// HNav._pair_costs for every cluster of a map at once: what walking between
/// each pair of a cluster's entrances costs, searched over the cluster's own
/// cells. The search is Godot's AStarGrid2D._solve as HNav sets its grids up
/// (diagonals only between open cells, octile costs and estimates, f32 scores,
/// its heap and the order it tries a cell's neighbours in), so it takes the
/// same way through to the cell, ties and all; the way's cost is then summed
/// as HNav._local_cost sums it, in doubles. A map's routes come out the same
/// to the bit with or without this extension.
///
/// Nothing of Godot's is touched while searching, so the clusters are shared
/// out among threads of this call's own.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct ClusterCosts {
    base: Base<RefCounted>,
    known: HashMap<Vec<u8>, usize>, // a cluster's cells and entrances -> its table, in `tables`
    tables: Vec<Vec<f64>>,
    grid: Option<Grid>, // (costs_between's, kept from one call to the next)
    repairs: HashMap<(usize, usize), Repaired>, // (costs_between's: each cluster's, by its first cell)
    remembered: usize,                          // pairs kept in `repairs`, all told
    leg_grid: Option<Grid>,                     // (leg's)
}

/// What costs_between last saw of a cluster, and the pairs it searched there
/// that its ground hasn't changed under since: each pair's cost and the cells
/// its search read. A search reads nothing but those cells' ground, so while
/// none of them has changed it would go the same way again, to the bit.
struct Repaired {
    solid: Vec<bool>,
    weight: Vec<f32>,
    pairs: HashMap<(u16, u16), Searched>,
}

/// A pair's cost, and the cells (a bit each) its search read.
type Searched = (f64, Box<[u64]>);

/// The most pairs costs_between keeps, all clusters told, before it forgets
/// them all and starts again (a few megabytes on the biggest maps).
const REMEMBER: usize = 60_000;

const UNKNOWN: f64 = -2.0; // (HNav.UNKNOWN: a cost not worked out)
const NO_WAY: f64 = -1.0;

/// A cluster's cells and the search's scratch, kept from one search to the next.
struct Grid {
    c: usize,
    xs: Vec<i32>, // each cell's column and row (no dividing while searching)
    ys: Vec<i32>,
    solid: Vec<bool>,
    weight: Vec<f32>,
    g: Vec<f32>,
    f: Vec<f32>,
    prev: Vec<u16>,
    opened: Vec<u32>,
    closed: Vec<u32>,
    pass: u32,
    open: Vec<u16>,
    slot: Vec<u16>, // where in `open` each cell on it is (Godot looks for it; the same place, found at once)
    path: Vec<u16>,
    read: Vec<u64>, // the last search's cells whose ground it looked at (a bit each), when `watch` is on
    watch: bool,
}

/// (heuristic_octile: Godot works F out in doubles and keeps it as a float)
#[inline(always)]
fn octile(ax: i32, ay: i32, bx: i32, by: i32) -> f32 {
    let dx = (bx - ax).abs() as f32;
    let dy = (by - ay).abs() as f32;
    let f = (std::f64::consts::SQRT_2 - 1.0) as f32;
    if dx < dy {
        f * dx + dy
    } else {
        f * dy + dx
    }
}

impl Grid {
    fn new(c: usize) -> Self {
        let n = c * c;
        Grid {
            c,
            xs: (0..n).map(|i| (i % c) as i32).collect(),
            ys: (0..n).map(|i| (i / c) as i32).collect(),
            solid: vec![false; n],
            weight: vec![1.0; n],
            g: vec![0.0; n],
            f: vec![0.0; n],
            prev: vec![0; n],
            opened: vec![0; n],
            closed: vec![0; n],
            pass: 0,
            open: Vec::with_capacity(n),
            slot: vec![0; n],
            path: Vec::with_capacity(n),
            read: vec![0; n.div_ceil(64)],
            watch: false,
        }
    }

    #[inline(always)]
    fn mark(&mut self, i: usize) {
        self.read[i >> 6] |= 1u64 << (i & 63);
    }

    /// SortPoints: whether a is worse than b (a dearer way, or as dear and
    /// less far along).
    #[inline(always)]
    fn worse(&self, a: u16, b: u16) -> bool {
        let (a, b) = (a as usize, b as usize);
        if self.f[a] > self.f[b] {
            true
        } else if self.f[a] < self.f[b] {
            false
        } else {
            self.g[a] < self.g[b]
        }
    }

    /// SortArray::push_heap with p_first and p_top_index 0.
    fn push_heap(&mut self, mut hole: usize, top: usize, value: u16) {
        while hole > top {
            let parent = (hole - 1) / 2;
            if !self.worse(self.open[parent], value) {
                break;
            }
            let moved = self.open[parent];
            self.open[hole] = moved;
            self.slot[moved as usize] = hole as u16;
            hole = parent;
        }
        self.open[hole] = value;
        self.slot[value as usize] = hole as u16;
    }

    /// SortArray::pop_heap over the whole open list, then dropping its last.
    fn pop_heap(&mut self) {
        let last = self.open.len() - 1;
        let value = self.open[last];
        self.open[last] = self.open[0];
        let len = last;
        let mut hole = 0usize;
        let mut second = 2usize;
        while second < len {
            if self.worse(self.open[second], self.open[second - 1]) {
                second -= 1;
            }
            let moved = self.open[second];
            self.open[hole] = moved;
            self.slot[moved as usize] = hole as u16;
            hole = second;
            second = 2 * (second + 1);
        }
        if second == len {
            let moved = self.open[second - 1];
            self.open[hole] = moved;
            self.slot[moved as usize] = hole as u16;
            hole = second - 1;
        }
        self.push_heap(hole, 0, value);
        self.open.pop();
    }

    /// The cost of the way AStarGrid2D finds from a to b (cells of this
    /// cluster, numbered row by row), or NO_WAY.
    fn cost(&mut self, a: usize, b: usize) -> f64 {
        if self.watch {
            self.read.fill(0);
            self.mark(a);
            self.mark(b);
        }
        if a == b {
            return 0.0;
        }
        if self.solid[a] || self.solid[b] {
            return NO_WAY;
        }
        if !self.solve(a, b) {
            return NO_WAY;
        }
        self.cost_of_way(a, b)
    }

    /// AStarGrid2D._solve from a to b (a != b, both open): whether it
    /// reaches b, the way back from it in `prev`.
    fn solve(&mut self, a: usize, b: usize) -> bool {
        let c = self.c as i32;
        let (bx, by) = (self.xs[b], self.ys[b]);
        self.pass += 1;
        let pass = self.pass;
        self.open.clear();
        self.g[a] = 0.0;
        self.f[a] = octile(self.xs[a], self.ys[a], bx, by);
        self.open.push(a as u16);
        let mut found = false;
        let mut nbors = [0usize; 8];
        while !self.open.is_empty() {
            let p = self.open[0] as usize;
            if p == b {
                found = true;
                break;
            }
            self.pop_heap();
            self.closed[p] = pass;
            let (px, py) = (self.xs[p], self.ys[p]);
            if self.watch {
                // (all the ground of p's neighbours is looked at from here, if any)
                for y in (py - 1).max(0)..=(py + 1).min(c - 1) {
                    for x in (px - 1).max(0)..=(px + 1).min(c - 1) {
                        self.mark((y * c + x) as usize);
                    }
                }
            }
            // (_get_nbors: up, right, down, left, then the corners between
            // each two of those that are open)
            let mut count = 0;
            let open_at = |x: i32, y: i32, solid: &Vec<bool>| -> bool {
                x >= 0 && y >= 0 && x < c && y < c && !solid[(y * c + x) as usize]
            };
            let up = open_at(px, py - 1, &self.solid);
            let right = open_at(px + 1, py, &self.solid);
            let down = open_at(px, py + 1, &self.solid);
            let left = open_at(px - 1, py, &self.solid);
            if up {
                nbors[count] = p - self.c;
                count += 1;
            }
            if right {
                nbors[count] = p + 1;
                count += 1;
            }
            if down {
                nbors[count] = p + self.c;
                count += 1;
            }
            if left {
                nbors[count] = p - 1;
                count += 1;
            }
            if left && up && open_at(px - 1, py - 1, &self.solid) {
                nbors[count] = p - self.c - 1;
                count += 1;
            }
            if up && right && open_at(px + 1, py - 1, &self.solid) {
                nbors[count] = p - self.c + 1;
                count += 1;
            }
            if right && down && open_at(px + 1, py + 1, &self.solid) {
                nbors[count] = p + self.c + 1;
                count += 1;
            }
            if down && left && open_at(px - 1, py + 1, &self.solid) {
                nbors[count] = p + self.c - 1;
                count += 1;
            }
            for &e in &nbors[..count] {
                if self.closed[e] == pass {
                    continue;
                }
                let (ex, ey) = (self.xs[e], self.ys[e]);
                let tentative = self.g[p] + octile(px, py, ex, ey) * self.weight[e];
                let fresh = self.opened[e] != pass;
                if fresh {
                    self.opened[e] = pass;
                    self.open.push(e as u16);
                } else if tentative >= self.g[e] {
                    continue;
                }
                self.prev[e] = p as u16;
                self.g[e] = tentative;
                self.f[e] = tentative + octile(ex, ey, bx, by);
                let at = if fresh {
                    self.open.len() - 1
                } else {
                    self.slot[e] as usize
                };
                self.push_heap(at, 0, e as u16);
            }
        }
        found
    }

    /// The cost of the way solve found from a to b.
    fn cost_of_way(&mut self, a: usize, b: usize) -> f64 {
        // (HNav._local_cost: each step from the first cell on, 1.4142 times
        // the cell's weight when it's a diagonal one, summed in doubles)
        self.path.clear();
        let mut q = b;
        while q != a {
            self.path.push(q as u16);
            q = self.prev[q] as usize;
        }
        let mut total = 0.0f64;
        let mut from = a;
        for &step in self.path.iter().rev() {
            let to = step as usize;
            let diagonal = self.xs[from] != self.xs[to] && self.ys[from] != self.ys[to];
            // 1.4142, not SQRT_2: HNav's GDScript walk sums the same figure, and the
            // two must give the same total to the last bit
            #[allow(clippy::approx_constant)]
            let step_len = if diagonal { 1.4142 } else { 1.0 };
            total += step_len * self.weight[to] as f64;
            from = to;
        }
        total
    }
}

#[godot_api]
impl ClusterCosts {
    /// AStarGrid2D.get_id_path(p, q) on a grid of the `c`-cell square at
    /// `corner` set up as HNav._local_from sets a cluster's (its cells as
    /// `solid` and `weight`, the whole map's, `side` across, have them): the
    /// same cells, ties and all, without making the grid. Empty where there's
    /// no way, p or q is solid, or either lies outside the square.
    #[func]
    fn leg(
        &mut self,
        solid: PackedByteArray,
        weight: PackedFloat32Array,
        side: i64,
        corner: Vector2i,
        c: i64,
        p: Vector2i,
        q: Vector2i,
    ) -> Array<Vector2i> {
        let mut out = Array::new();
        let (x0, z0) = (corner.x as i64, corner.y as i64);
        if side < 1
            || !(1..=255).contains(&c)
            || x0 < 0
            || z0 < 0
            || x0 + c > side
            || z0 + c > side
            || solid.len() != (side * side) as usize
            || weight.len() != (side * side) as usize
        {
            return out;
        }
        let inside = |v: Vector2i| -> Option<usize> {
            let (x, z) = (v.x as i64 - x0, v.y as i64 - z0);
            (x >= 0 && z >= 0 && x < c && z < c).then_some((z * c + x) as usize)
        };
        let (Some(a), Some(b)) = (inside(p), inside(q)) else {
            return out;
        };
        let (side, c, x0, z0) = (side as usize, c as usize, x0 as usize, z0 as usize);
        // (Godot's gives no way from or to a solid cell, not even the one cell)
        let cell = |v: Vector2i| v.y as usize * side + v.x as usize;
        if solid.as_slice()[cell(p)] != 0 || solid.as_slice()[cell(q)] != 0 {
            return out;
        }
        if a == b {
            out.push(p);
            return out;
        }
        if self.leg_grid.as_ref().is_none_or(|g| g.c != c) {
            self.leg_grid = Some(Grid::new(c));
        }
        let grid = self.leg_grid.as_mut().unwrap();
        let (solid, weight) = (solid.as_slice(), weight.as_slice());
        for z in 0..c {
            let row = (z0 + z) * side + x0;
            for x in 0..c {
                grid.solid[z * c + x] = solid[row + x] != 0;
                grid.weight[z * c + x] = weight[row + x];
            }
        }
        if !grid.solve(a, b) {
            return out;
        }
        grid.path.clear();
        let mut at = b;
        while at != a {
            grid.path.push(at as u16);
            at = grid.prev[at] as usize;
        }
        grid.path.push(a as u16);
        for &cell in grid.path.iter().rev() {
            let cell = cell as usize;
            out.push(Vector2i::new(
                (x0 + cell % c) as i32,
                (z0 + cell / c) as i32,
            ));
        }
        out
    }

    /// `solid` and `weight` are the whole map's cells, `side` across;
    /// `corners` each cluster's first cell (x, then z), the clusters `c`
    /// cells across; `counts` how many entrances each cluster has and `cells`
    /// those entrances' cells in turn (x, then z), cluster after cluster.
    /// One of these costs a map's graphs one after another, and remembers
    /// what it has costed from one to the next.
    /// Returns every cluster's table one after another (count * count each,
    /// [i * count + j] worked out for i < j), or an empty array if the inputs
    /// don't fit together.
    #[func]
    fn pair_costs(
        &mut self,
        solid: PackedByteArray,
        weight: PackedFloat32Array,
        side: i64,
        c: i64,
        corners: PackedInt32Array,
        counts: PackedInt32Array,
        cells: PackedInt32Array,
    ) -> PackedFloat64Array {
        let clusters = counts.len();
        if side < 1 || !(1..=255).contains(&c) || corners.len() != clusters * 2 {
            return PackedFloat64Array::new();
        }
        let (side, c) = (side as usize, c as usize);
        if solid.len() != side * side || weight.len() != side * side {
            return PackedFloat64Array::new();
        }
        let solid = solid.as_slice();
        let weight = weight.as_slice();
        let corners = corners.as_slice();
        let counts = counts.as_slice();
        let cells = cells.as_slice();
        // where each cluster's entrances and its table begin
        let mut first = Vec::with_capacity(clusters);
        let mut table = Vec::with_capacity(clusters);
        let mut entrances = 0usize;
        let mut total = 0usize;
        for &count in counts {
            if count < 0 {
                return PackedFloat64Array::new();
            }
            first.push(entrances);
            table.push(total);
            entrances += count as usize;
            total += count as usize * count as usize;
        }
        if cells.len() != entrances * 2 {
            return PackedFloat64Array::new();
        }
        for ci in 0..clusters {
            let (x0, z0) = (corners[ci * 2], corners[ci * 2 + 1]);
            if x0 < 0 || z0 < 0 || x0 as usize + c > side || z0 as usize + c > side {
                return PackedFloat64Array::new();
            }
            for k in first[ci]..first[ci] + counts[ci] as usize {
                let (x, z) = (cells[k * 2] - x0, cells[k * 2 + 1] - z0);
                if x < 0 || z < 0 || x as usize >= c || z as usize >= c {
                    return PackedFloat64Array::new();
                }
            }
        }
        // Most clusters are much like others (open ground, its entrances in
        // the same places), in this graph or the ones costed before it: a
        // search hangs only on the cluster's cells and where in it its
        // entrances are, so those alike in all of that are costed once.
        let mut slots = vec![usize::MAX; clusters];
        let mut jobs: Vec<(usize, usize)> = Vec::new(); // (table, a cluster to cost it from)
        for ci in 0..clusters {
            let n = counts[ci] as usize;
            if n < 2 {
                continue;
            }
            let (x0, z0) = (corners[ci * 2] as usize, corners[ci * 2 + 1] as usize);
            let mut key = Vec::with_capacity(c * c * 5 + n * 2);
            for z in 0..c {
                let row = (z0 + z) * side + x0;
                key.extend_from_slice(&solid[row..row + c]);
                for x in 0..c {
                    key.extend_from_slice(&weight[row + x].to_bits().to_le_bytes());
                }
            }
            for k in first[ci]..first[ci] + n {
                let at = (cells[k * 2 + 1] as usize - z0) * c + cells[k * 2] as usize - x0;
                key.extend_from_slice(&(at as u16).to_le_bytes());
            }
            let fresh = self.tables.len();
            let slot = *self.known.entry(key).or_insert(fresh);
            if slot == fresh {
                self.tables.push(Vec::new());
                jobs.push((slot, ci));
            }
            slots[ci] = slot;
        }
        let next = AtomicUsize::new(0);
        let jobs = &jobs;
        let work = || -> Vec<(usize, Vec<f64>)> {
            let mut grid = Grid::new(c);
            let mut done = Vec::new();
            let mut at: Vec<usize> = Vec::new();
            loop {
                let job = next.fetch_add(1, Ordering::Relaxed);
                if job >= jobs.len() {
                    return done;
                }
                let (slot, ci) = jobs[job];
                let n = counts[ci] as usize;
                let mut out = vec![UNKNOWN; n * n];
                let (x0, z0) = (corners[ci * 2] as usize, corners[ci * 2 + 1] as usize);
                for z in 0..c {
                    let row = (z0 + z) * side + x0;
                    for x in 0..c {
                        grid.solid[z * c + x] = solid[row + x] != 0;
                        grid.weight[z * c + x] = weight[row + x];
                    }
                }
                at.clear();
                for k in first[ci]..first[ci] + n {
                    at.push((cells[k * 2 + 1] as usize - z0) * c + cells[k * 2] as usize - x0);
                }
                for i in 0..n {
                    for j in i + 1..n {
                        out[i * n + j] = grid.cost(at[i], at[j]);
                    }
                }
                done.push((slot, out));
            }
        };
        let threads = std::thread::available_parallelism()
            .map_or(1, |n| n.get())
            .min(jobs.len().max(1));
        let parts: Vec<Vec<(usize, Vec<f64>)>> = std::thread::scope(|scope| {
            let hands: Vec<_> = (1..threads).map(|_| scope.spawn(work)).collect();
            let mut parts = vec![work()];
            for hand in hands {
                parts.push(hand.join().unwrap_or_default());
            }
            parts
        });
        let mut filled = 0usize;
        for part in parts {
            for (slot, out) in part {
                self.tables[slot] = out;
                filled += 1;
            }
        }
        if filled != jobs.len() {
            // (a thread fell over: the scripts cost the map themselves)
            self.known.clear();
            self.tables.clear();
            return PackedFloat64Array::new();
        }
        let mut all = vec![UNKNOWN; total];
        for ci in 0..clusters {
            if slots[ci] != usize::MAX {
                let out = &self.tables[slots[ci]];
                all[table[ci]..table[ci] + out.len()].copy_from_slice(out);
            }
        }
        PackedFloat64Array::from(all.as_slice())
    }

    /// HNav._local_cost for a list of pairs in one cluster, as play repairs a
    /// cluster whose ground changed (HNav._relink): the same search as
    /// pair_costs, so the same costs to the bit, without a grid object for
    /// the cluster nor a trip into Godot for each pair. `solid` and `weight`
    /// are the whole map's cells, `side` across; the cluster is `c` cells
    /// across from (x0, z0); `pairs` is each pair's two cells (x, z, x, z) in
    /// map cells, the way searched from the first. Returns each pair's cost,
    /// or an empty array if the inputs don't fit together.
    ///
    /// A cluster is repaired again and again as fighting changes its ground,
    /// mostly a few cells at a time, and each time every pair of its
    /// entrances is asked for. So each pair searched is remembered with the
    /// cells its search read (see `Repaired`), and asked for again it is
    /// answered without searching unless one of those cells has changed:
    /// the same cost a search would find, to the bit. One of these should
    /// serve one graph's ground (HNav keeps its own).
    #[func]
    fn costs_between(
        &mut self,
        solid: PackedByteArray,
        weight: PackedFloat32Array,
        side: i64,
        c: i64,
        x0: i64,
        z0: i64,
        pairs: PackedInt32Array,
    ) -> PackedFloat64Array {
        if side < 1
            || !(1..=255).contains(&c)
            || x0 < 0
            || z0 < 0
            || x0 + c > side
            || z0 + c > side
            || !pairs.len().is_multiple_of(4)
        {
            return PackedFloat64Array::new();
        }
        let (side, c, x0, z0) = (side as usize, c as usize, x0 as usize, z0 as usize);
        if solid.len() != side * side || weight.len() != side * side {
            return PackedFloat64Array::new();
        }
        let pairs = pairs.as_slice();
        let local = |x: i32, z: i32| -> Option<usize> {
            let (x, z) = (x as i64 - x0 as i64, z as i64 - z0 as i64);
            if x < 0 || z < 0 || x as usize >= c || z as usize >= c {
                None
            } else {
                Some(z as usize * c + x as usize)
            }
        };
        let mut at = Vec::with_capacity(pairs.len() / 2);
        for q in pairs.chunks_exact(2) {
            match local(q[0], q[1]) {
                Some(i) => at.push(i),
                None => return PackedFloat64Array::new(),
            }
        }
        if self.grid.as_ref().is_none_or(|g| g.c != c) {
            self.grid = Some(Grid::new(c));
            self.repairs.clear();
            self.remembered = 0;
        }
        let grid = self.grid.as_mut().unwrap();
        let (solid, weight) = (solid.as_slice(), weight.as_slice());
        for z in 0..c {
            let row = (z0 + z) * side + x0;
            for x in 0..c {
                grid.solid[z * c + x] = solid[row + x] != 0;
                grid.weight[z * c + x] = weight[row + x];
            }
        }
        // What's known of this cluster from before, less the pairs whose
        // searches read ground that has changed since
        if self.remembered + at.len() / 2 > REMEMBER {
            self.repairs.clear();
            self.remembered = 0;
        }
        let known = self.repairs.entry((x0, z0)).or_insert_with(|| Repaired {
            solid: grid.solid.clone(),
            weight: grid.weight.clone(),
            pairs: HashMap::new(),
        });
        let mut changed = vec![0u64; grid.read.len()];
        let mut any = false;
        for i in 0..c * c {
            if known.solid[i] != grid.solid[i]
                || known.weight[i].to_bits() != grid.weight[i].to_bits()
            {
                changed[i >> 6] |= 1u64 << (i & 63);
                any = true;
            }
        }
        if any {
            let before = known.pairs.len();
            known
                .pairs
                .retain(|_, (_, read)| read.iter().zip(&changed).all(|(r, d)| r & d == 0));
            self.remembered -= before - known.pairs.len();
            known.solid.copy_from_slice(&grid.solid);
            known.weight.copy_from_slice(&grid.weight);
        }
        grid.watch = true;
        let mut out = Vec::with_capacity(at.len() / 2);
        for p in at.chunks_exact(2) {
            let key = (p[0] as u16, p[1] as u16);
            if let Some((cost, _)) = known.pairs.get(&key) {
                out.push(*cost);
                continue;
            }
            let cost = grid.cost(p[0], p[1]);
            known
                .pairs
                .insert(key, (cost, grid.read.clone().into_boxed_slice()));
            self.remembered += 1;
            out.push(cost);
        }
        grid.watch = false;
        PackedFloat64Array::from(out.as_slice())
    }
}
