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
    repairs: HashMap<(i64, usize, usize), Repaired>, // (costs_between's: each graph's clusters, by their first cells)
    remembered: usize,                               // pairs kept in `repairs`, all told
    leg_grid: Option<Grid>,                          // (leg's)
}

/// What costs_between last saw of a cluster, and the pairs it searched there
/// that its ground hasn't changed under since: each pair's cost and the cells
/// its search read. A search reads nothing but those cells' ground, so while
/// none of them has changed it would go the same way again, to the bit.
struct Repaired {
    ground: Vec<(bool, u32)>, // (as `Grid` numbers the cells: solid, and the weight's bits)
    pairs: HashMap<(u32, u32), Searched>,
}

/// A pair's cost, and the cells (a bit each) its search read.
type Searched = (f64, Box<[u64]>);

/// The most pairs costs_between keeps, all clusters told, before it forgets
/// them all and starts again (a few megabytes on the biggest maps).
const REMEMBER: usize = 60_000;

const UNKNOWN: f64 = -2.0; // (HNav.UNKNOWN: a cost not worked out)
const NO_WAY: f64 = -1.0;

/// What a cell's `g` says before the search has reached it, and once it has
/// closed it: no way there is worse than the first or better than the second,
/// so whether a way is worth taking is one question of every cell.
const UNREACHED: f32 = f32::INFINITY;
const CLOSED: f32 = f32::NEG_INFINITY;

/// A cell's neighbours in the order Godot tries them (_get_nbors): up, right,
/// down, left, then the corners between each two of those.
const AROUND: [(i32, i32); 8] = [
    (0, -1),
    (1, 0),
    (0, 1),
    (-1, 0),
    (-1, -1),
    (1, -1),
    (1, 1),
    (-1, 1),
];

/// A cell on the open list, with the scores it's ordered by.
#[derive(Clone, Copy)]
struct Open {
    rank: u64,
    cell: u32,
}

impl Open {
    /// SortPoints in one number, higher for worse: a dearer way (`f`), or as
    /// dear and less far along (`g`). Neither is ever below nought, and such
    /// floats' bits sort as they do. With no `if`s in it, picking the better of
    /// two cells is a sum, not a guess the processor gets wrong half the time.
    #[inline(always)]
    fn new(f: f32, g: f32, cell: u32) -> Self {
        Open {
            rank: (u64::from(f.to_bits()) << 32) | u64::from(!g.to_bits()),
            cell,
        }
    }
}

/// A cluster's cells and the search's scratch, kept from one search to the
/// next. The cells have a rim of solid ones round them, so a step over the
/// cluster's edge needs no check of its own: `wide` cells a row, the cluster's
/// own from (1, 1) (see `at`). Each thing known of a cell has a list of its
/// own, so the eight round a cell are read side by side.
struct Grid {
    c: usize,
    wide: usize,
    weight: Vec<f32>,
    solid: Vec<bool>,
    ways: Vec<u8>, // the neighbours it can be left for (a bit each, as AROUND lists them)
    g: Vec<f32>,   // the cost of the way found here so far (or UNREACHED, or CLOSED)
    prev: Vec<u32>,
    slot: Vec<u32>, // where in `open` it is (Godot looks for it; the same place, found at once)
    open: Vec<Open>,
    path: Vec<u32>,
    read: Vec<u64>, // the last search's cells whose ground it looked at (a bit each), when `watch` is on
    spread: Vec<u64>, // (looked_at's)
    watch: bool,
}

/// (heuristic_octile: Godot works F out in doubles and keeps it as a float)
const OCTILE: f32 = (std::f64::consts::SQRT_2 - 1.0) as f32;

/// `bits` ORed with itself moved `by` places up and down.
fn spread_bits(bits: &[u64], out: &mut [u64], by: usize) {
    let (words, rest) = (by / 64, by % 64);
    let n = bits.len();
    let word = |i: Option<usize>| i.and_then(|i| bits.get(i)).copied().unwrap_or(0);
    for (i, to) in out.iter_mut().enumerate().take(n) {
        let mut up = word(i.checked_sub(words)) << rest;
        let mut down = word(Some(i + words)) >> rest;
        if rest > 0 {
            up |= word(i.checked_sub(words + 1)) >> (64 - rest);
            down |= word(Some(i + words + 1)) << (64 - rest);
        }
        *to = bits[i] | up | down;
    }
}

/// Whether two sets of cells have none in common.
fn apart(a: &[u64], b: &[u64]) -> bool {
    a.iter().zip(b).all(|(a, b)| a & b == 0)
}

impl Grid {
    fn new(c: usize) -> Self {
        let wide = c + 2;
        let n = wide * wide;
        Grid {
            c,
            wide,
            weight: vec![1.0; n],
            solid: vec![true; n],
            ways: vec![0; n],
            g: vec![UNREACHED; n],
            prev: vec![0; n],
            slot: vec![0; n],
            open: Vec::with_capacity(n),
            path: Vec::with_capacity(n),
            read: vec![0; n.div_ceil(64)],
            spread: vec![0; n.div_ceil(64)],
            watch: false,
        }
    }

    /// Where the cluster's cell (x, z) is kept.
    #[inline(always)]
    fn at(&self, x: usize, z: usize) -> usize {
        (z + 1) * self.wide + x + 1
    }

    /// The column and row a cell is kept in.
    #[inline(always)]
    fn place(&self, i: usize) -> (i32, i32) {
        ((i % self.wide) as i32, (i / self.wide) as i32)
    }

    /// Takes the cluster's ground from the whole map's, `side` cells across.
    fn load(&mut self, solid: &[u8], weight: &[f32], side: usize, x0: usize, z0: usize) {
        for z in 0..self.c {
            let row = (z0 + z) * side + x0;
            let to = self.at(0, z);
            for (to, &from) in self.solid[to..].iter_mut().zip(&solid[row..row + self.c]) {
                *to = from != 0;
            }
            self.weight[to..to + self.c].copy_from_slice(&weight[row..row + self.c]);
        }
        // (a corner is open only between two open sides)
        let w = self.wide;
        for z in 0..self.c {
            let first = self.at(0, z);
            for p in first..first + self.c {
                let open = |i: usize| u8::from(!self.solid[i]);
                let (up, right, down, left) = (open(p - w), open(p + 1), open(p + w), open(p - 1));
                self.ways[p] = up
                    | right << 1
                    | down << 2
                    | left << 3
                    | (left & up & open(p - w - 1)) << 4
                    | (up & right & open(p - w + 1)) << 5
                    | (right & down & open(p + w + 1)) << 6
                    | (down & left & open(p + w - 1)) << 7;
            }
        }
    }

    /// Every cell's ground, to be kept and compared.
    fn ground(&self) -> impl Iterator<Item = (bool, u32)> + '_ {
        self.solid
            .iter()
            .zip(&self.weight)
            .map(|(&solid, weight)| (solid, weight.to_bits()))
    }

    /// The cells (a bit each, as `read`) whose ground isn't what `was` has.
    fn unlike(&self, was: &[(bool, u32)]) -> Vec<u64> {
        let mut bits = vec![0u64; self.read.len()];
        for (i, (now, was)) in self.ground().zip(was).enumerate() {
            bits[i >> 6] |= u64::from(now != *was) << (i & 63);
        }
        bits
    }

    #[inline(always)]
    fn mark(&mut self, i: usize) {
        self.read[i >> 6] |= 1u64 << (i & 63);
    }

    #[inline(always)]
    fn put(&mut self, hole: usize, value: Open) {
        self.open[hole] = value;
        self.slot[value.cell as usize] = hole as u32;
    }

    /// SortArray::push_heap with p_first and p_top_index 0.
    #[inline(always)]
    fn push_heap(&mut self, mut hole: usize, value: Open) {
        while hole > 0 {
            let parent = (hole - 1) / 2;
            let above = self.open[parent];
            if above.rank <= value.rank {
                break;
            }
            self.put(hole, above);
            hole = parent;
        }
        self.put(hole, value);
    }

    /// SortArray::pop_heap over the whole open list, then dropping its last.
    #[inline(always)]
    fn pop_heap(&mut self) {
        let len = self.open.len() - 1;
        let value = self.open[len];
        let mut hole = 0usize;
        let mut second = 2usize;
        while second < len {
            let (left, right) = (self.open[second - 1], self.open[second]);
            second -= usize::from(right.rank > left.rank);
            self.put(hole, self.open[second]);
            hole = second;
            second = 2 * (second + 1);
        }
        if second == len {
            self.put(hole, self.open[second - 1]);
            hole = second - 1;
        }
        self.open.truncate(len);
        if len > 0 {
            self.push_heap(hole, value);
        }
    }

    /// The cost of the way AStarGrid2D finds from a to b (two of the
    /// cluster's cells, as `at` numbers them), or NO_WAY.
    fn cost(&mut self, a: usize, b: usize) -> f64 {
        if self.watch {
            self.read.fill(0);
        }
        let cost = if a == b {
            0.0
        } else if self.solid[a] || self.solid[b] {
            NO_WAY
        } else if self.solve(a, b) {
            self.cost_of_way(a, b)
        } else {
            NO_WAY
        };
        if self.watch {
            self.looked_at();
            self.mark(a);
            self.mark(b);
        }
        cost
    }

    /// With the cells the search closed marked in `read`: marks the eight
    /// round each too, as it looked at all their ground from there. (The rim
    /// keeps one row's bits from running into the next's.)
    fn looked_at(&mut self) {
        spread_bits(&self.read, &mut self.spread, 1);
        spread_bits(&self.spread, &mut self.read, self.wide);
    }

    /// AStarGrid2D._solve from a to b (a != b, both open): whether it
    /// reaches b, the way back from it in `prev`.
    fn solve(&mut self, a: usize, b: usize) -> bool {
        let w = self.wide;
        let (bx, by) = self.place(b);
        let left_from = |x: i32, y: i32| -> f32 {
            let dx = (bx - x).abs() as f32;
            let dy = (by - y).abs() as f32;
            OCTILE * dx.min(dy) + dx.max(dy)
        };
        // (where AROUND's cells are, from the first of the three rows they're in)
        let around = [1, w + 2, 2 * w + 1, w, 0, 2, 2 * w + 2, 2 * w];
        self.g.fill(UNREACHED);
        self.g[a] = 0.0;
        self.open.clear();
        let (ax, ay) = self.place(a);
        self.open.push(Open::new(left_from(ax, ay), 0.0, a as u32));
        while let Some(&Open { cell: p, .. }) = self.open.first() {
            let p = p as usize;
            if p == b {
                return true;
            }
            self.pop_heap();
            let g = self.g[p];
            self.g[p] = CLOSED;
            if self.watch {
                self.mark(p);
            }
            // The way on to all eight is weighed at once, open or not, with no
            // `if`s for the processor to guess wrong, and then only those it
            // can go to and that are better reached from here are looked at:
            // two of the eight, as a rule.
            let first = p - w - 1;
            let found = &self.g[first..first + 2 * w + 3];
            let weight = &self.weight[first..first + 2 * w + 3];
            let mut to = [0.0f32; 8];
            let mut better = 0u32;
            for (k, &e) in around.iter().enumerate() {
                let step = if k < 4 { 1.0 } else { OCTILE + 1.0 };
                to[k] = g + step * weight[e];
                better |= u32::from(to[k] < found[e]) << k;
            }
            better &= u32::from(self.ways[p]);
            if better == 0 {
                continue;
            }
            let (px, py) = self.place(p);
            while better != 0 {
                let k = better.trailing_zeros() as usize;
                better &= better - 1;
                let e = first + around[k];
                let (dx, dy) = AROUND[k];
                let value = Open::new(to[k] + left_from(px + dx, py + dy), to[k], e as u32);
                let mut at = self.slot[e] as usize;
                if self.g[e] == UNREACHED {
                    at = self.open.len();
                    self.open.push(value);
                }
                self.prev[e] = p as u32;
                self.g[e] = to[k];
                self.push_heap(at, value);
            }
        }
        false
    }

    /// The cost of the way solve found from a to b.
    fn cost_of_way(&mut self, a: usize, b: usize) -> f64 {
        // (HNav._local_cost: each step from the first cell on, 1.4142 times
        // the cell's weight when it's a diagonal one, summed in doubles)
        self.path.clear();
        let mut q = b;
        while q != a {
            self.path.push(q as u32);
            q = self.prev[q] as usize;
        }
        let mut total = 0.0f64;
        let mut from = a;
        for &step in self.path.iter().rev() {
            let to = step as usize;
            let moved = from.abs_diff(to);
            let diagonal = moved != 1 && moved != self.wide;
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
    /// Accumulate Rules._threat in sighting order. Positions and distances
    /// are vector precision, weights are summed in doubles and rounded back
    /// to the map after each contribution, just as in PackedFloat32Array.
    #[func]
    fn threat_map(&self, threats: PackedVector4Array, nc: i32, cs: f64, half: f64) -> VarArray {
        let mut result = VarArray::new();
        if nc <= 0 || cs <= 0.0 {
            return result;
        }
        let mut map = PackedFloat32Array::new();
        map.resize(nc as usize * nc as usize);
        let cells = map.as_mut_slice();
        let mut hot = Vec::new();
        let cell = |v: f64| ((v / cs).floor() as i32).clamp(0, nc - 1);
        let centre = |c: i32| (f64::from(c) * cs - half + cs * 0.5) as f32;
        for p in threats.as_slice() {
            let (x, z, r, w) = (
                f64::from(p.x) + half,
                f64::from(p.y) + half,
                f64::from(p.z),
                f64::from(p.w),
            );
            for cz in cell(z - r)..=cell(z + r) {
                let dz = centre(cz) - p.y;
                for cx in cell(x - r)..=cell(x + r) {
                    let dx = centre(cx) - p.x;
                    let d = f64::from((dx * dx + dz * dz).sqrt());
                    if d < r {
                        let i = cz * nc + cx;
                        let value = &mut cells[i as usize];
                        if *value == 0.0 {
                            hot.push(i);
                        }
                        *value = (f64::from(*value) + w * (1.0 - 0.5 * d / r)) as f32;
                    }
                }
            }
        }
        result.push(&map.to_variant());
        result.push(&PackedInt32Array::from(hot.as_slice()).to_variant());
        result
    }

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
        let inside = |v: Vector2i| -> Option<(usize, usize)> {
            let (x, z) = (v.x as i64 - x0, v.y as i64 - z0);
            (x >= 0 && z >= 0 && x < c && z < c).then_some((x as usize, z as usize))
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
        grid.load(solid.as_slice(), weight.as_slice(), side, x0, z0);
        let (a, b) = (grid.at(a.0, a.1), grid.at(b.0, b.1));
        if !grid.solve(a, b) {
            return out;
        }
        grid.path.clear();
        let mut at = b;
        while at != a {
            grid.path.push(at as u32);
            at = grid.prev[at] as usize;
        }
        grid.path.push(a as u32);
        for &cell in grid.path.iter().rev() {
            let (x, z) = grid.place(cell as usize);
            out.push(corner + Vector2i::new(x - 1, z - 1));
        }
        out
    }

    /// What walking from `from` to each of `cells` (x, then z) costs inside the
    /// `c`-cell square at `corner`, each as HNav._local_cost gives it: a
    /// route's end to every entrance of its square. Empty if the inputs don't
    /// fit together.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn costs_from(
        &mut self,
        solid: PackedByteArray,
        weight: PackedFloat32Array,
        side: i64,
        corner: Vector2i,
        c: i64,
        from: Vector2i,
        cells: PackedInt32Array,
    ) -> PackedFloat64Array {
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
            return PackedFloat64Array::new();
        }
        let c = c as usize;
        if self.leg_grid.as_ref().is_none_or(|g| g.c != c) {
            self.leg_grid = Some(Grid::new(c));
        }
        let grid = self.leg_grid.as_mut().unwrap();
        let inside = |x: i32, z: i32| -> Option<(usize, usize)> {
            let (x, z) = (x as i64 - x0, z as i64 - z0);
            (x >= 0 && z >= 0 && x < c as i64 && z < c as i64).then_some((x as usize, z as usize))
        };
        let Some(a) = inside(from.x, from.y).map(|(x, z)| grid.at(x, z)) else {
            return PackedFloat64Array::new();
        };
        let mut to = Vec::with_capacity(cells.len() / 2);
        for cell in cells.as_slice().chunks_exact(2) {
            let Some((x, z)) = inside(cell[0], cell[1]) else {
                return PackedFloat64Array::new();
            };
            to.push(grid.at(x, z));
        }
        grid.load(
            solid.as_slice(),
            weight.as_slice(),
            side as usize,
            x0 as usize,
            z0 as usize,
        );
        let out: Vec<f64> = to.iter().map(|&b| grid.cost(a, b)).collect();
        PackedFloat64Array::from(out.as_slice())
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
                grid.load(solid, weight, side, x0, z0);
                at.clear();
                for k in first[ci]..first[ci] + n {
                    at.push(grid.at(cells[k * 2] as usize - x0, cells[k * 2 + 1] as usize - z0));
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
    /// the same cost a search would find, to the bit.
    ///
    /// `graph` says whose ground it is: 0 or 1, for the two graphs one of
    /// these may serve. Wheels and tracks differ only where the ground is
    /// steep, and everything that changes it changes it for both, so what one
    /// has searched answers the other too, wherever the cells that search read
    /// are the same on both.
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
        graph: i64,
    ) -> PackedFloat64Array {
        let Some(at) = Patch::of(&solid, &weight, side, c, x0, z0, graph) else {
            return PackedFloat64Array::new();
        };
        let out = self.search_pairs(solid.as_slice(), weight.as_slice(), &at, pairs.as_slice());
        PackedFloat64Array::from(out.unwrap_or_default().as_slice())
    }

    /// HNav._relink's two looks over every pair of a cluster's entrances, and
    /// the searches between them, in one call: which costs aren't known yet
    /// (searched as costs_between does, at most `per_step` of them), and which
    /// pairs are to be linked again, and how.
    ///
    /// `nodes` are the entrances' ids as listed now, `cells` their cells (x,
    /// then z), `before` the ids as listed when the links were last worked
    /// out, `basis` the ids `costs` is a table by. `place` is the map's width,
    /// the cluster's, its first cell (x, z) and which of the two graphs this
    /// is; `step` whether its ground has changed since the links and since the
    /// costs were worked out (1 or 0 each), the most searches and links to
    /// make now, and the pair (i, j) to go on linking from.
    ///
    /// Returns nothing if the inputs don't fit together, else:
    /// 0. the costs, by `nodes` if 1. says so (else still by `basis`)
    /// 1. whether they are listed anew
    /// 2. how many were searched for
    /// 3. whether every cost needed is known (if not, nothing is linked yet)
    /// 4. the pairs to link, as places in `nodes` (i, then j)
    /// 5. each one's cost
    /// 6. and the weight its middle point takes for that (below nought: the
    ///    two are so close that they're joined directly)
    /// 7. where to go on from (i, j), empty if that was all
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn relink(
        &mut self,
        solid: PackedByteArray,
        weight: PackedFloat32Array,
        place: PackedInt64Array,
        nodes: PackedInt64Array,
        cells: PackedInt32Array,
        before: PackedInt64Array,
        basis: PackedInt64Array,
        costs: PackedFloat64Array,
        step: PackedInt64Array,
    ) -> VarArray {
        let mut result = VarArray::new();
        let &[side, c, x0, z0, graph] = place.as_slice() else {
            return result;
        };
        let &[regrid, stale, per_step, links_per_step, from_i, from_j] = step.as_slice() else {
            return result;
        };
        let Some(patch) = Patch::of(&solid, &weight, side, c, x0, z0, graph) else {
            return result;
        };
        let (nodes, cells, basis) = (nodes.as_slice(), cells.as_slice(), basis.as_slice());
        let n = nodes.len();
        if cells.len() != n * 2 || (stale == 0 && costs.len() != basis.len() * basis.len()) {
            return result;
        }
        let find = |list: &[i64], id: i64| list.iter().position(|&other| other == id);
        // each entrance's place in `before` (none: new, or the ground changed)
        let at: Vec<Option<usize>> = nodes
            .iter()
            .map(|&id| (regrid == 0 && stale == 0).then(|| find(before.as_slice(), id))?)
            .collect();
        // and in the table
        let mut bp: Vec<usize> = Vec::with_capacity(n);
        if stale == 0 {
            bp.extend(nodes.iter().map_while(|&id| find(basis, id)));
        }
        let fresh = stale != 0 || bp.len() < n;
        let mut wide = basis.len();
        let mut table;
        if fresh {
            // the ground changed, or there are new entrances: a new table, by
            // today's entrances, keeping what's still known
            table = vec![UNKNOWN; n * n];
            if stale == 0 {
                let was: Vec<Option<usize>> = nodes.iter().map(|&id| find(basis, id)).collect();
                for (i, a) in was.iter().enumerate() {
                    let Some(a) = a else { continue };
                    for (j, b) in was.iter().enumerate() {
                        if let Some(b) = b {
                            table[i * n + j] = costs.as_slice()[a * wide + b];
                        }
                    }
                }
            }
            bp = (0..n).collect();
            wide = n;
        } else {
            table = costs.to_vec();
        }
        // (a pair whose ends are both old keeps its link while it is still
        // costed the same way round, from the entrance listed first)
        let keeps = |i: usize, j: usize| at[i].is_some_and(|a| at[j].is_some_and(|b| b > a));
        let mut pairs = Vec::new();
        let mut known = Vec::new();
        let mut finished = true;
        'look: for i in 0..n {
            for j in i + 1..n {
                let to = bp[i] * wide + bp[j];
                if keeps(i, j) || table[to] != UNKNOWN {
                    continue;
                }
                if known.len() as i64 >= per_step {
                    finished = false;
                    break 'look;
                }
                pairs.extend_from_slice(&cells[i * 2..i * 2 + 2]);
                pairs.extend_from_slice(&cells[j * 2..j * 2 + 2]);
                known.push(to);
            }
        }
        if !known.is_empty() {
            let Some(got) = self.search_pairs(solid.as_slice(), weight.as_slice(), &patch, &pairs)
            else {
                return result;
            };
            for (&to, cost) in known.iter().zip(got) {
                table[to] = cost;
            }
        }
        let mut linked: Vec<i32> = Vec::new();
        let mut linked_costs = Vec::new();
        let mut weights = Vec::new();
        let mut next: Vec<i32> = Vec::new();
        if finished {
            'link: for i in from_i.max(0) as usize..n {
                let resumed = i as i64 == from_i && from_j > from_i;
                let first = if resumed { from_j as usize } else { i + 1 };
                for j in first..n {
                    if keeps(i, j) {
                        continue; // (linked at this cost already)
                    }
                    let cost = table[bp[i] * wide + bp[j]];
                    if at[i].is_some() && at[j].is_some() && cost == table[bp[j] * wide + bp[i]] {
                        continue; // (turned round, but linked at this cost the other way)
                    }
                    if linked_costs.len() as i64 >= links_per_step {
                        next = vec![i as i32, j as i32];
                        break 'link;
                    }
                    linked.extend([i as i32, j as i32]);
                    linked_costs.push(cost);
                    let dx = (cells[i * 2] - cells[j * 2]) as f32;
                    let dz = (cells[i * 2 + 1] - cells[j * 2 + 1]) as f32;
                    let length = f64::from((dx * dx + dz * dz).sqrt());
                    weights.push(if length < 0.5 {
                        -1.0
                    } else {
                        (2.0 * cost / length - 1.0).clamp(0.05, 60.0)
                    });
                }
            }
        }
        result.push(&PackedFloat64Array::from(table.as_slice()).to_variant());
        result.push(&fresh.to_variant());
        result.push(&(known.len() as i64).to_variant());
        result.push(&finished.to_variant());
        result.push(&PackedInt32Array::from(linked.as_slice()).to_variant());
        result.push(&PackedFloat64Array::from(linked_costs.as_slice()).to_variant());
        result.push(&PackedFloat64Array::from(weights.as_slice()).to_variant());
        result.push(&PackedInt32Array::from(next.as_slice()).to_variant());
        result
    }
}

/// One cluster of a map, checked to lie on it: the map's width in cells, the
/// cluster's, its first cell, and which of two graphs' ground it is.
struct Patch {
    side: usize,
    c: usize,
    x0: usize,
    z0: usize,
    graph: i64,
}

impl Patch {
    fn of(
        solid: &PackedByteArray,
        weight: &PackedFloat32Array,
        side: i64,
        c: i64,
        x0: i64,
        z0: i64,
        graph: i64,
    ) -> Option<Patch> {
        let fits = side >= 1
            && (1..=255).contains(&c)
            && x0 >= 0
            && z0 >= 0
            && x0 + c <= side
            && z0 + c <= side
            && (0..=1).contains(&graph)
            && solid.len() == (side * side) as usize
            && weight.len() == (side * side) as usize;
        fits.then_some(Patch {
            side: side as usize,
            c: c as usize,
            x0: x0 as usize,
            z0: z0 as usize,
            graph,
        })
    }
}

impl ClusterCosts {
    /// costs_between, for a cluster known to lie on the map: none if one of
    /// `pairs` isn't in it.
    fn search_pairs(
        &mut self,
        solid: &[u8],
        weight: &[f32],
        patch: &Patch,
        pairs: &[i32],
    ) -> Option<Vec<f64>> {
        if !pairs.len().is_multiple_of(4) {
            return None;
        }
        let &Patch {
            side,
            c,
            x0,
            z0,
            graph,
        } = patch;
        if self.grid.as_ref().is_none_or(|g| g.c != c) {
            self.grid = Some(Grid::new(c));
            self.repairs.clear();
            self.remembered = 0;
        }
        let grid = self.grid.as_mut().unwrap();
        let mut at = Vec::with_capacity(pairs.len() / 2);
        for q in pairs.chunks_exact(2) {
            let (x, z) = (q[0] as i64 - x0 as i64, q[1] as i64 - z0 as i64);
            if x < 0 || z < 0 || x as usize >= c || z as usize >= c {
                return None;
            }
            at.push(grid.at(x as usize, z as usize));
        }
        grid.load(solid, weight, side, x0, z0);
        // What's known of this cluster from before, less the pairs whose
        // searches read ground that has changed since
        if self.remembered + at.len() / 2 > REMEMBER {
            self.repairs.clear();
            self.remembered = 0;
        }
        let mut known = self
            .repairs
            .remove(&(graph, x0, z0))
            .unwrap_or_else(|| Repaired {
                ground: grid.ground().collect(),
                pairs: HashMap::new(),
            });
        let changed = grid.unlike(&known.ground);
        if changed.iter().any(|&bits| bits != 0) {
            let before = known.pairs.len();
            known.pairs.retain(|_, (_, read)| apart(read, &changed));
            self.remembered -= before - known.pairs.len();
            known.ground.clear();
            known.ground.extend(grid.ground());
        }
        // and what's known of it on the other graph, whose ground may differ
        let other = self
            .repairs
            .get(&(1 - graph, x0, z0))
            .map(|r| (r, grid.unlike(&r.ground)));
        grid.watch = true;
        let mut out = Vec::with_capacity(at.len() / 2);
        for p in at.chunks_exact(2) {
            let key = (p[0] as u32, p[1] as u32);
            if let Some((cost, _)) = known.pairs.get(&key) {
                out.push(*cost);
                continue;
            }
            let theirs = other.as_ref().and_then(|(r, unlike)| {
                let found = r.pairs.get(&key)?;
                apart(&found.1, unlike).then(|| found.clone())
            });
            let found = theirs.unwrap_or_else(|| {
                let cost = grid.cost(p[0], p[1]);
                (cost, grid.read.clone().into_boxed_slice())
            });
            out.push(found.0);
            known.pairs.insert(key, found);
            self.remembered += 1;
        }
        grid.watch = false;
        self.repairs.insert((graph, x0, z0), known);
        Some(out)
    }
}
