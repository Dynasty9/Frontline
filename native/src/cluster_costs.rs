use godot::prelude::*;
use std::collections::HashMap;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::mpsc;
use std::thread::JoinHandle;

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
    grid: Option<Grid>, // (fill_costs', kept from one call to the next)
    repairs: HashMap<Place, Repaired>, // (fill_costs': each graph's clusters, by their first cells)
    remembered: usize,  // pairs kept in `repairs`, all told
    leg_grid: Option<Grid>, // (leg's)
    ahead: Option<Ahead>, // (fill_costs': the pairs its next steps will ask for)
    waiting: HashMap<Place, Repaired>, // (what came back from there, not looked at yet)
}

/// What fill_costs last saw of a cluster, and the pairs it searched there
/// that its ground hasn't changed under since: each pair's cost and the cells
/// its search read. A search reads nothing but those cells' ground, so while
/// none of them has changed it would go the same way again, to the bit.
struct Repaired {
    ground: Vec<(bool, u32)>, // (as `Grid` numbers the cells: solid, and the weight's bits)
    pairs: HashMap<(u32, u32), Searched>,
}

/// A pair's cost, and the cells (a bit each) its search read.
type Searched = (f64, Box<[u64]>);

/// A cluster of one graph: which graph, and its first cell.
type Place = (i64, usize, usize);

/// A cluster's pairs to search: where it is, its ground and each pair's cells.
type Asked = (Place, Grid, Vec<(u32, u32)>);

/// Pairs searched on a thread of their own before they're asked for.
///
/// A repair costs a few pairs a tick, so what the next steps will want is
/// known a while before they want it. The searches are made on a copy of the
/// cluster's ground and only added to what is remembered (`Repaired`): an
/// answer is used only if none of the ground it read has changed since, and a
/// pair whose answer isn't back yet is searched there and then. So a repair
/// comes to the same costs on the same tick whether this is quick, slow or
/// not there at all.
struct Ahead {
    ask: Option<mpsc::Sender<Asked>>,
    answers: mpsc::Receiver<(Place, Repaired)>,
    hand: Option<JoinHandle<()>>,
}

impl Ahead {
    fn new() -> Option<Self> {
        if crate::threads() < 2 {
            return None;
        }
        let (ask, asked) = mpsc::channel::<Asked>();
        let (answer, answers) = mpsc::channel();
        let hand = std::thread::Builder::new()
            .name("repairs".into())
            .spawn(move || {
                for (place, mut grid, pairs) in asked {
                    grid.watch = true;
                    let pairs = pairs.into_iter().map(|p| {
                        let cost = grid.cost(p.0 as usize, p.1 as usize);
                        (p, (cost, grid.read.clone().into_boxed_slice()))
                    });
                    let pairs = pairs.collect();
                    let ground = grid.ground().collect();
                    if answer.send((place, Repaired { ground, pairs })).is_err() {
                        return;
                    }
                }
            })
            .ok()?;
        Some(Ahead {
            ask: Some(ask),
            answers,
            hand: Some(hand),
        })
    }
}

impl Drop for Ahead {
    fn drop(&mut self) {
        self.ask = None; // (no more to come: the thread ends)
        if let Some(hand) = self.hand.take() {
            let _ = hand.join();
        }
    }
}

/// The most pairs fill_costs keeps, all clusters told, before it forgets
/// them all and starts again (a few megabytes on the biggest maps).
const REMEMBER: usize = 60_000;

/// The most clusters whose answers wait to be looked at (most of them are asked
/// for within a few ticks) before they're all forgotten.
const MOST_WAITING: usize = 1024;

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
#[derive(Clone)]
pub(crate) struct Grid {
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
    pub(crate) fn new(c: usize) -> Self {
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
    pub(crate) fn at(&self, x: usize, z: usize) -> usize {
        (z + 1) * self.wide + x + 1
    }

    /// The column and row a cell is kept in.
    #[inline(always)]
    fn place(&self, i: usize) -> (i32, i32) {
        ((i % self.wide) as i32, (i / self.wide) as i32)
    }

    /// Takes the cluster's ground from the whole map's, `side` cells across.
    pub(crate) fn load(&mut self, solid: &[u8], weight: &[f32], side: usize, x0: usize, z0: usize) {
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
    pub(crate) fn cost(&mut self, a: usize, b: usize) -> f64 {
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

    /// The cells of the way from a to b (a != b, both open), as places in the
    /// cluster; none where there's no way.
    pub(crate) fn way(&mut self, a: usize, b: usize) -> impl Iterator<Item = (i32, i32)> + '_ {
        self.path.clear();
        if self.solve(a, b) {
            let mut at = b;
            while at != a {
                self.path.push(at as u32);
                at = self.prev[at] as usize;
            }
            self.path.push(a as u32);
        }
        self.path.iter().rev().map(|&cell| {
            let (x, z) = self.place(cell as usize);
            (x - 1, z - 1)
        })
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
        out.extend(grid.way(a, b).map(|(x, z)| corner + Vector2i::new(x, z)));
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
        let threads = crate::threads().min(jobs.len().max(1));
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

    /// HNav._relink's costs, as play repairs a cluster whose ground changed:
    /// the same search as pair_costs, so the same costs to the bit, without a
    /// grid object for the cluster nor a trip into Godot for each pair.
    /// `solid` and `weight` are the whole map's cells, `side` across; the
    /// cluster is `c` cells across from `corner`. Of its entrances (`cells`, x
    /// then z each, in map cells), the pairs that need a cost and have none in
    /// the table `cm` (`nbas` across, entrance i its row and column bp[i]) are
    /// costed, the first `limit` of them. `was` is each entrance's place in
    /// the old listing (-1: none): a pair still costed the way round it was
    /// needs nothing. Returns 1 if there were more than `limit` (0 if not),
    /// then each cost's place in `cm` and the cost; or an empty array if the
    /// inputs don't fit together. The pairs past `limit` are searched
    /// meanwhile, where there's a thread to do it (`Ahead`).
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
    #[allow(clippy::too_many_arguments)]
    fn fill_costs(
        &mut self,
        solid: PackedByteArray,
        weight: PackedFloat32Array,
        side: i64,
        c: i64,
        corner: Vector2i,
        cells: PackedInt32Array,
        was: PackedInt32Array,
        bp: PackedInt32Array,
        cm: PackedFloat64Array,
        nbas: i64,
        limit: i64,
        graph: i64,
    ) -> PackedFloat64Array {
        let none = PackedFloat64Array::new();
        let (x0, z0) = (i64::from(corner.x), i64::from(corner.y));
        let n = was.len();
        if side < 1
            || !(1..=255).contains(&c)
            || x0 < 0
            || z0 < 0
            || x0 + c > side
            || z0 + c > side
            || solid.len() != (side * side) as usize
            || weight.len() != (side * side) as usize
            || cells.len() != n * 2
            || bp.len() != n
            || nbas < 0
            || cm.len() != (nbas * nbas) as usize
            || limit < 1
            || !(0..=1).contains(&graph)
            || bp.as_slice().iter().any(|&b| b < 0 || i64::from(b) >= nbas)
        {
            return none;
        }
        let (side, c, nbas) = (side as usize, c as usize, nbas as usize);
        let place = (graph, x0 as usize, z0 as usize);
        if self.grid.as_ref().is_none_or(|g| g.c != c) {
            self.ahead = None; // (what it has yet to answer is of another map)
            self.waiting.clear();
            self.grid = Some(Grid::new(c));
            self.repairs.clear();
            self.remembered = 0;
        }
        let grid = self.grid.as_ref().unwrap();
        let mut at = Vec::with_capacity(n);
        for q in cells.as_slice().chunks_exact(2) {
            let (x, z) = (i64::from(q[0]) - x0, i64::from(q[1]) - z0);
            if x < 0 || z < 0 || x as usize >= c || z as usize >= c {
                return none;
            }
            at.push(grid.at(x as usize, z as usize));
        }
        let (was, bp, cm) = (was.as_slice(), bp.as_slice(), cm.as_slice());
        let mut to = Vec::new(); // each unknown pair's place in the table
        let mut pairs = Vec::new(); // and its two cells
        for i in 0..n {
            let row = bp[i] as usize * nbas;
            for j in i + 1..n {
                if was[i] >= 0 && was[j] > was[i] {
                    continue;
                }
                let k = row + bp[j] as usize;
                if cm[k] == UNKNOWN {
                    to.push(k);
                    pairs.extend([at[i], at[j]]);
                }
            }
        }
        let now = to.len().min(limit as usize);
        let mut out = vec![f64::from(u8::from(to.len() > now))];
        if now == 0 {
            return PackedFloat64Array::from(out.as_slice());
        }
        self.take_ahead();
        let ground = (solid.as_slice(), weight.as_slice());
        let costs = self.search_pairs(ground, side, place, &pairs[..now * 2]);
        for (&k, cost) in to.iter().zip(costs) {
            out.extend([k as f64, cost]);
        }
        self.search_ahead(place, &pairs[now * 2..]);
        PackedFloat64Array::from(out.as_slice())
    }

    /// A cluster's links will be costed again some ticks from now
    /// (HNav._look_ahead): every pair of its entrances (`cells`, x then z
    /// each) whose cost isn't still known is searched meanwhile, for
    /// fill_costs to find, both ways round, as a repair may list them in
    /// another order.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn look_ahead(
        &mut self,
        solid: PackedByteArray,
        weight: PackedFloat32Array,
        side: i64,
        c: i64,
        corner: Vector2i,
        cells: PackedInt32Array,
        graph: i64,
    ) {
        let (x0, z0) = (i64::from(corner.x), i64::from(corner.y));
        if side < 1
            || crate::threads() < 2
            || self.grid.as_ref().is_none_or(|g| g.c as i64 != c)
            || x0 < 0
            || z0 < 0
            || x0 + c > side
            || z0 + c > side
            || solid.len() != (side * side) as usize
            || weight.len() != (side * side) as usize
            || !(0..=1).contains(&graph)
        {
            return; // (or there's no thread for it, or nothing was ever repaired here)
        }
        let grid = self.grid.as_mut().unwrap();
        let mut at = Vec::with_capacity(cells.len() / 2);
        for q in cells.as_slice().chunks_exact(2) {
            let (x, z) = (i64::from(q[0]) - x0, i64::from(q[1]) - z0);
            if x < 0 || z < 0 || x >= c || z >= c {
                return;
            }
            at.push(grid.at(x as usize, z as usize));
        }
        let place = (graph, x0 as usize, z0 as usize);
        grid.load(
            solid.as_slice(),
            weight.as_slice(),
            side as usize,
            place.1,
            place.2,
        );
        let mut pairs = Vec::with_capacity(at.len() * at.len());
        for (i, &a) in at.iter().enumerate() {
            for &b in &at[i + 1..] {
                pairs.extend([a, b, b, a]);
            }
        }
        self.search_ahead(place, &pairs);
    }

    /// The pairs HNav._relink's loop links, from its (from_i, from_j) on:
    /// those not linked already at the cost the table `cm` has for them (as in
    /// fill_costs), `limit` at most. Returns where it stopped (the i and j
    /// of the next to link, or -1 and -1 at the end), then each pair's i, j
    /// and cost; or an empty array if a cost is missing or the inputs don't
    /// fit together.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn links_to_make(
        &self,
        was: PackedInt32Array,
        bp: PackedInt32Array,
        cm: PackedFloat64Array,
        nbas: i64,
        from_i: i64,
        from_j: i64,
        limit: i64,
    ) -> PackedFloat64Array {
        let n = was.len();
        if bp.len() != n
            || nbas < 0
            || cm.len() != (nbas * nbas) as usize
            || from_i < 0
            || bp.as_slice().iter().any(|&b| b < 0 || i64::from(b) >= nbas)
        {
            return PackedFloat64Array::new();
        }
        let (was, bp, cm) = (was.as_slice(), bp.as_slice(), cm.as_slice());
        let (nbas, from_i) = (nbas as usize, from_i as usize);
        let mut out = vec![-1.0, -1.0];
        let mut made = 0;
        for i in from_i..n {
            let row = bp[i] as usize;
            let mut first = i + 1;
            if i == from_i && from_j > i as i64 {
                first = from_j as usize;
            }
            for j in first..n {
                let (wi, wj, col) = (was[i], was[j], bp[j] as usize);
                if wi >= 0 && wj > wi {
                    continue; // (linked at this cost already)
                }
                let cost = cm[row * nbas + col];
                if cost == UNKNOWN {
                    return PackedFloat64Array::new();
                }
                if wi >= 0 && wj >= 0 && cost == cm[col * nbas + row] {
                    continue; // (turned round, but linked at this cost the other way)
                }
                if made >= limit {
                    out[0] = i as f64;
                    out[1] = j as f64;
                    return PackedFloat64Array::from(out.as_slice());
                }
                out.extend([i as f64, j as f64, cost]);
                made += 1;
            }
        }
        PackedFloat64Array::from(out.as_slice())
    }
}

impl ClusterCosts {
    /// The cost of each pair of cells (`at`, as the grid numbers them, two by
    /// two) of the cluster at `place`, on the map's `ground` (solid, weight).
    fn search_pairs(
        &mut self,
        ground: (&[u8], &[f32]),
        side: usize,
        place: Place,
        at: &[usize],
    ) -> Vec<f64> {
        let (graph, x0, z0) = place;
        let grid = self.grid.as_mut().unwrap();
        grid.load(ground.0, ground.1, side, x0, z0);
        // What's known of this cluster from before, less the pairs whose
        // searches read ground that has changed since
        if self.remembered + at.len() / 2 > REMEMBER {
            self.repairs.clear();
            self.remembered = 0;
        }
        let mut known = self.repairs.remove(&place).unwrap_or_else(|| Repaired {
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
        // and with what was searched ahead, but for those that read ground
        // that isn't as it was then
        if let Some(found) = self.waiting.remove(&place) {
            let unlike = grid.unlike(&found.ground);
            for (pair, searched) in found.pairs {
                if apart(&searched.1, &unlike) && known.pairs.insert(pair, searched).is_none() {
                    self.remembered += 1;
                }
            }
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
        self.repairs.insert(place, known);
        out
    }

    /// Takes in what has been searched ahead, for search_pairs to look at when
    /// its cluster's turn comes.
    fn take_ahead(&mut self) {
        let Some(ahead) = &self.ahead else {
            return;
        };
        if self.waiting.len() > MOST_WAITING {
            self.waiting.clear();
        }
        while let Ok((place, found)) = ahead.answers.try_recv() {
            match self.waiting.get_mut(&place) {
                Some(w) if w.ground == found.ground => w.pairs.extend(found.pairs),
                _ => {
                    self.waiting.insert(place, found); // (the later ground's)
                }
            }
        }
    }

    /// Has these pairs of the cluster whose ground is in the grid searched on
    /// the other thread, but for those whose cost is still known.
    fn search_ahead(&mut self, place: Place, at: &[usize]) {
        let Some(grid) = &self.grid else {
            return;
        };
        let known = self
            .repairs
            .get(&place)
            .map(|r| (r, grid.unlike(&r.ground)));
        let still = |p: &(u32, u32)| {
            let found = known.as_ref().and_then(|(r, unlike)| {
                let found = r.pairs.get(p)?;
                Some(apart(&found.1, unlike))
            });
            found == Some(true)
        };
        let pairs: Vec<(u32, u32)> = at
            .chunks_exact(2)
            .map(|p| (p[0] as u32, p[1] as u32))
            .filter(|p| !still(p))
            .collect();
        if pairs.is_empty() {
            return;
        }
        if self.ahead.is_none() {
            self.ahead = Ahead::new();
        }
        if let Some(ask) = self.ahead.as_ref().and_then(|a| a.ask.as_ref()) {
            let _ = ask.send((place, grid.clone(), pairs));
        }
    }
}
