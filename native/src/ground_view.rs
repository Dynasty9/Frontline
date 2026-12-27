use godot::prelude::*;

use crate::nav_cells::NavCells;

// as TerrainMap's kinds
const ROAD: u8 = 1;
const WOODS: u8 = 2;
const MUD: u8 = 3;
const CRATER: u8 = 4;
const RUBBLE: u8 = 5;
const TRENCH: u8 = 6;
const WATER: u8 = 7;
const SHALLOW: u8 = 8;
const RIPRAP: u8 = 9;
const FORD: u8 = 10;

/// Where a held array's elements are, and how many. `as_slice` asks Godot
/// three times for it (empty? where? how long?), and a man's step read eight
/// arrays: two dozen calls into the engine a step, a fifth of the step's time.
/// The view takes each array's place once, as it holds the array.
struct Span<T> {
    at: *const T,
    len: usize,
}

impl<T> Default for Span<T> {
    fn default() -> Self {
        Self {
            at: std::ptr::null(),
            len: 0,
        }
    }
}

impl<T> Span<T> {
    fn of(a: &[T]) -> Self {
        Self {
            at: a.as_ptr(),
            len: a.len(),
        }
    }

    /// The elements, as `as_slice` gives them. Only for a span taken of an
    /// array the view still holds, unchanged: a packed array copies itself
    /// before it is written while another holder has it, so what the view
    /// holds stays where it was for as long as it holds it.
    #[inline(always)]
    fn get(&self) -> &[T] {
        if self.len == 0 {
            &[]
        } else {
            // SAFETY: see above; the view sets its spans as it takes its
            // arrays (hold, hold_heights) and empties them as it lets go.
            unsafe { std::slice::from_raw_parts(self.at, self.len) }
        }
    }
}

/// What the walking step reads of the ground: TerrainMap's cell arrays,
/// held for the soldiers' tick (World.bind_ground, then release once every
/// man has had his tick). A GDScript packed array is one array however many
/// script variables hold it, but a native holder has a copy: the scripts'
/// next write to it would copy the whole array for themselves and leave this
/// one behind. Nothing writes the ground while the men take their ticks; if
/// anything did, TerrainMap lets go of the view as it tells Nav of the cell
/// (_ground_changed), and the scripts walk the rest of that tick's steps.
/// Not held, it answers nothing (the scripts walk the step).
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct GroundView {
    base: Base<RefCounted>,
    held: bool,
    n: usize,
    h: f64,
    /// base, ford, trench, crater, rubble, riprap, woods
    cells: [PackedByteArray; 7],
    slopes: PackedFloat32Array,
    /// (where cells' and slopes' elements are: Span)
    cell_spans: [Span<u8>; 7],
    slope_span: Span<f32>,
    /// the map has a landform (Soldier._ground asks the ground every tick)
    hilly: bool,
    /// whether hold_heights has been called since the rest was held
    lent: bool,
    /// (hold_heights) TerrainMap.dh, `dn` across and `dres` a metre, and
    /// WaterMap.deck (empty: no water); no heights, not held
    heights: PackedFloat32Array,
    dn: i64,
    dres: f64,
    deck: PackedByteArray,
    /// (where heights' and deck's elements are: Span)
    height_span: Span<f32>,
    deck_span: Span<u8>,
    /// World._trench_hash: the trench works in each 16 m square
    trenches: VarDictionary,
    scell: f64,
    /// Nav's cells (Nav.step_cells)
    nav: Option<Gd<NavCells>>,
}

/// The ground under a point and a little ahead of it, as the walking step
/// needs it.
pub(crate) struct Look {
    /// a trench cell where he stands or 0.4 m on
    pub trench_near: bool,
    /// TerrainMap.speed_mul(p, false) (no trench under him)
    pub foot_mul: f64,
}

/// TerrainMap._surface_speed on foot, for any kind but a trench.
fn foot_speed(kind: u8) -> f64 {
    match kind {
        ROAD => 1.12,
        MUD => 0.82,
        WOODS => 0.9,
        CRATER => 0.85,
        RUBBLE => 0.85,
        RIPRAP => 0.68,
        SHALLOW => 0.5,
        FORD => 0.66,
        _ => 1.0,
    }
}

/// `v.floor() as i64`. The oldest processors the game runs on have no floor
/// of their own, so f64::floor calls a library: four times a step of a line.
#[inline(always)]
pub(crate) fn whole(v: f64) -> i64 {
    let cut = v as i64;
    cut.saturating_sub(i64::from(cut as f64 > v))
}

/// TerrainMap's heights, two samples a metre, as TerrainMap.deform_at reads
/// them (`dn` across, `h` metres from the map's middle to its edge).
pub(crate) struct Heights<'a> {
    pub dh: &'a [f32],
    pub dn: i64,
    pub h: f64,
    pub dres: f64,
}

impl Heights<'_> {
    /// TerrainMap.deform_at, sum for sum (GDScript's floats are doubles).
    #[inline(always)]
    pub(crate) fn at(&self, p: Vector3) -> f64 {
        let fx = (f64::from(p.x) + self.h) * self.dres - 0.5;
        let fz = (f64::from(p.z) + self.h) * self.dres - 0.5;
        let x0 = whole(fx).clamp(0, self.dn - 2);
        let z0 = whole(fz).clamp(0, self.dn - 2);
        let tx = (fx - x0 as f64).clamp(0.0, 1.0);
        let tz = (fz - z0 as f64).clamp(0.0, 1.0);
        let i = (z0 * self.dn + x0) as usize;
        let g = |k: usize| f64::from(self.dh[k]);
        let below = i + self.dn as usize;
        let a = g(i) + (g(i + 1) - g(i)) * tx;
        let b = g(below) + (g(below + 1) - g(below)) * tx;
        a + (b - a) * tz
    }
}

/// The ground a line is walked over: the heights, and the trench cells (`n`
/// across the map), whose floor is the world's to say.
pub(crate) struct Lie<'a> {
    pub heights: Heights<'a>,
    pub trench: &'a [u8],
    pub n: i64,
}

impl Lie<'_> {
    /// The row or column of the map's cells a place is in (TerrainMap.idx_of).
    #[inline(always)]
    fn along(&self, v: f32) -> i64 {
        whole(f64::from(v) + self.heights.h).clamp(0, self.n - 1)
    }

    #[inline(always)]
    pub(crate) fn dug(&self, p: Vector3) -> bool {
        self.trench[(self.along(p.z) * self.n + self.along(p.x)) as usize] > 0
    }

    #[inline(always)]
    pub(crate) fn on_map(&self, p: Vector3) -> bool {
        let h = self.heights.h;
        f64::from(p.x.abs()) <= h && f64::from(p.z.abs()) <= h
    }
}

/// How many cells (metres) of the map are in a square of HighGround, a side.
const SQUARE: i64 = 8;

/// The highest the ground gets in each 8 m square of the map (TerrainMap.high),
/// so that a line passing over all of it needn't ask how high it is anywhere
/// in it. The heights of a 2 km map are 64 MB, a row of them 16 KB, and a line
/// walked over them mostly waited for memory, a step at a time; these are 256
/// KB, and most steps of most lines need nothing else.
///
/// A square is worked out when a line first comes to it, and kept until the
/// ground there is raised or dug (forget). Ground that has only been lowered
/// since is still under what's kept.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct HighGround {
    base: Base<RefCounted>,
    /// squares across the map
    across: i64,
    /// no number: not worked out. Endless: a trench is dug in it, whose floor
    /// is the world's to say.
    top: Vec<f32>,
}

impl HighGround {
    /// Whether `p`, on the map, is surely above the ground and over no trench.
    #[inline(always)]
    pub(crate) fn clears(&mut self, p: Vector3, lie: &Lie) -> bool {
        let across = (lie.n + SQUARE - 1) / SQUARE;
        if self.across != across {
            self.across = across;
            self.top = vec![f32::NAN; (across * across) as usize];
        }
        let (x, z) = (lie.along(p.x) / SQUARE, lie.along(p.z) / SQUARE);
        let k = (z * across + x) as usize;
        if self.top[k].is_nan() {
            self.top[k] = Self::highest(x, z, lie);
        }
        p.y >= self.top[k]
    }

    /// No lower than Heights::at anywhere in square (x, z).
    #[cold]
    fn highest(x: i64, z: i64, lie: &Lie) -> f32 {
        let to = |v: i64| ((v + 1) * SQUARE).min(lie.n);
        for row in z * SQUARE..to(z) {
            let row = row * lie.n;
            let cells = (row + x * SQUARE) as usize..(row + to(x)) as usize;
            if lie.trench[cells].iter().any(|&t| t > 0) {
                return f32::INFINITY;
            }
        }
        // (a place takes its height from the samples either side of it, so
        // one more all round)
        let g = &lie.heights;
        let first = |v: i64| ((v * SQUARE) as f64 * g.dres - 0.5).floor() as i64;
        let last = |v: i64| (to(v) as f64 * g.dres - 0.5).floor() as i64 + 1;
        let on = |v: i64| v.clamp(0, g.dn - 1);
        let mut top = f32::NEG_INFINITY;
        for row in on(first(z))..=on(last(z)) {
            let row = row * g.dn;
            for &y in &g.dh[(row + on(first(x))) as usize..=(row + on(last(x))) as usize] {
                top = top.max(y);
            }
        }
        // (the sums between samples may round a hair over the higher one)
        top + 0.001
    }
}

#[godot_api]
impl HighGround {
    /// Where the line from `a` to `b` goes into the ground, and which way the
    /// ground faces there (TerrainMap.ray_ground's walk, a metre at a time,
    /// then halved in on): [place, normal], or nothing if it never does. The
    /// ground in a trench is the world's to say (World.ground_y), so it is
    /// asked there. Arrays not the map's size: nothing.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn line_hits(
        &mut self,
        a: Vector3,
        b: Vector3,
        dh: PackedFloat32Array,
        dn: i64,
        dres: f64,
        trench: PackedByteArray,
        n: i64,
        h: f64,
        world: Variant,
    ) -> PackedVector3Array {
        let mut out = PackedVector3Array::new();
        let trench = trench.as_slice();
        if dn < 2 || n < 1 || dh.len() as i64 != dn * dn || trench.len() as i64 != n * n {
            return out;
        }
        let lie = Lie {
            heights: Heights {
                dh: dh.as_slice(),
                dn,
                h,
                dres,
            },
            trench,
            n,
        };
        let ground = &lie.heights;
        // (TerrainMap._ray_height)
        let height = |p: Vector3| {
            if lie.dug(p) {
                (world.try_to::<Gd<Object>>().ok())
                    .and_then(|mut w| w.call("ground_y", &[p.to_variant()]).try_to::<f64>().ok())
                    .unwrap_or_else(|| ground.at(p))
            } else {
                ground.at(p)
            }
        };
        let line = Line::new(a, b);
        let mut previous = 0.0;
        for i in 1..=line.steps {
            let t = line.share(i);
            let p = line.at(i);
            if lie.on_map(p) && !self.clears(p, &lie) && f64::from(p.y) < height(p) {
                let mut lo = previous;
                let mut hi = t;
                for _ in 0..8 {
                    let mid = (lo + hi) * 0.5;
                    let q = along(a, b, mid);
                    if f64::from(q.y) < height(q) {
                        hi = mid;
                    } else {
                        lo = mid;
                    }
                }
                let p = along(a, b, hi);
                let (x, z) = (Vector3::RIGHT * 0.5, Vector3::BACK * 0.5);
                let dx = ground.at(p + x) - ground.at(p - x);
                let dz = ground.at(p + z) - ground.at(p - z);
                let up = Vector3::new(-dx as f32, 1.0, -dz as f32);
                let len = (up.x * up.x + up.y * up.y + up.z * up.z).sqrt();
                out.push(p);
                out.push(Vector3::new(up.x / len, up.y / len, up.z / len));
                return out;
            }
            previous = t;
        }
        out
    }

    /// The ground has been raised, or a trench dug, in the cells from
    /// (x0, z0) to (x1, z1): what's kept of the squares there is worked out
    /// again when next asked for.
    #[func]
    fn forget(&mut self, x0: i64, z0: i64, x1: i64, z1: i64) {
        // (a cell more all round: a square reads the samples just past it)
        let on = |v: i64| v.div_euclid(SQUARE).clamp(0, (self.across - 1).max(0));
        if self.top.is_empty() {
            return;
        }
        for z in on(z0 - 1)..=on(z1 + 1) {
            for x in on(x0 - 1)..=on(x1 + 1) {
                self.top[(z * self.across + x) as usize] = f32::NAN;
            }
        }
    }
}

/// A line walked over the ground a metre at a time (TerrainMap.ray_ground).
pub(crate) struct Line {
    a: Vector3,
    b: Vector3,
    pub steps: i64,
}

impl Line {
    pub(crate) fn new(a: Vector3, b: Vector3) -> Self {
        let to = b - a;
        let steps = (f64::from((to.x * to.x + to.z * to.z).sqrt()).ceil() as i64).max(1);
        Line { a, b, steps }
    }

    /// How far along it step `i` is, 0 to 1.
    #[inline(always)]
    fn share(&self, i: i64) -> f64 {
        i as f64 / self.steps as f64
    }

    #[inline(always)]
    pub(crate) fn at(&self, i: i64) -> Vector3 {
        along(self.a, self.b, self.share(i))
    }
}

/// Vector3.lerp, in its single precision.
#[inline(always)]
fn along(a: Vector3, b: Vector3, t: f64) -> Vector3 {
    let t = t as f32;
    Vector3::new(
        a.x + (b.x - a.x) * t,
        a.y + (b.y - a.y) * t,
        a.z + (b.z - a.z) * t,
    )
}

impl GroundView {
    /// TerrainMap.idx_of
    #[inline(always)]
    fn idx(&self, p: Vector3) -> usize {
        let last = self.n as i64 - 1;
        let z = ((p.z as f64 + self.h).floor() as i64).clamp(0, last) as usize;
        let x = ((p.x as f64 + self.h).floor() as i64).clamp(0, last) as usize;
        z * self.n + x
    }

    pub(crate) fn hilly(&self) -> bool {
        self.hilly
    }

    /// Whether it has been given the heights, or tried (Soldier._lend_heights).
    pub(crate) fn lent(&self) -> bool {
        self.lent
    }

    /// World.ground_y(p), where it's the open ground's height: None on a
    /// bridge's deck or by trench works (the scripts decide those), or with
    /// no heights held.
    pub(crate) fn height(&self, p: Vector3) -> Option<f64> {
        if !self.held || self.height_span.len == 0 || self.trench_works(p) {
            return None;
        }
        let deck = self.deck_span.get();
        if !deck.is_empty() && deck[self.idx(p)] == 1 {
            return None;
        }
        Some(
            Heights {
                dh: self.height_span.get(),
                dn: self.dn,
                h: self.h,
                dres: self.dres,
            }
            .at(p),
        )
    }

    /// Nav's cells, while held. (Lent, not a handle of the caller's own: a
    /// new handle is two calls into the engine to count it and two more to
    /// drop it, and a man's step asks for them every tick.)
    pub(crate) fn nav(&self) -> Option<&Gd<NavCells>> {
        if self.held {
            self.nav.as_ref()
        } else {
            None
        }
    }

    /// Whether `p` is on a cell of water or shallows (Soldier._on_water_cell);
    /// None when unbound.
    pub(crate) fn wet(&self, p: Vector3) -> Option<bool> {
        self.held
            .then(|| matches!(self.cell_spans[0].get()[self.idx(p)], WATER | SHALLOW))
    }

    /// Whether World.in_trench(p) has trench works to look at (any in p's
    /// square): the scripts decide those.
    pub(crate) fn trench_works(&self, p: Vector3) -> bool {
        let k = Vector2i::new(
            (p.x as f64 / self.scell).floor() as i32,
            (p.z as f64 / self.scell).floor() as i32,
        );
        self.trenches.contains_key(&k.to_variant())
    }

    /// The ground at `p`, and whether there's trench at `p` or `ahead`
    /// (TerrainMap.kind_at, slope_at and speed_mul). None when unbound.
    pub(crate) fn look(&self, p: Vector3, ahead: Vector3) -> Option<Look> {
        if !self.held {
            return None;
        }
        let [base, ford, trench, crater, rubble, riprap, woods] = [
            &self.cell_spans[0],
            &self.cell_spans[1],
            &self.cell_spans[2],
            &self.cell_spans[3],
            &self.cell_spans[4],
            &self.cell_spans[5],
            &self.cell_spans[6],
        ]
        .map(|x| x.get());
        let i = self.idx(p);
        if trench[i] > 0 || trench[self.idx(ahead)] > 0 {
            return Some(Look {
                trench_near: true,
                foot_mul: 0.0,
            });
        }
        // (kind_at, short of a trench)
        let b = base[i];
        let kind = if ford[i] > 0 {
            FORD
        } else if b >= WATER {
            b
        } else if crater[i] > 0 {
            CRATER
        } else if rubble[i] > 0 {
            RUBBLE
        } else if riprap[i] > 0 && b != ROAD {
            RIPRAP
        } else if woods[i] > 0 && b != ROAD {
            WOODS
        } else {
            b
        };
        debug_assert!(kind != TRENCH);
        let slopes = self.slope_span.get();
        let slope = if slopes.is_empty() {
            0.0
        } else {
            f64::from(slopes[i])
        };
        Some(Look {
            trench_near: false,
            foot_mul: foot_speed(kind) / (1.0 + slope * 1.3),
        })
    }
}

#[godot_api]
impl GroundView {
    /// TerrainMap.concealment of every man's ground, as conceal_contacts
    /// there asks it (`n` cells across, `h` from the map's middle to its
    /// edge): `values` holds x, z and a factor for each contact, `meta` its
    /// id, side and kind (0 a man), and each man's factor is multiplied by
    /// his ground's. Arrays that don't agree: `values` as they came.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn conceal_contacts(
        &self,
        n: i64,
        h: f64,
        netted: PackedByteArray,
        trench: PackedByteArray,
        base: PackedByteArray,
        crater: PackedByteArray,
        rubble: PackedByteArray,
        woods: PackedByteArray,
        meta: PackedInt32Array,
        mut values: PackedFloat64Array,
    ) -> PackedFloat64Array {
        let size = (n.max(0) * n.max(0)) as usize;
        let cells = [&netted, &trench, &base, &crater, &rubble, &woods].map(|a| a.as_slice());
        if size == 0 || cells.iter().any(|a| a.len() != size) || meta.len() != values.len() {
            return values;
        }
        let [netted, trench, base, crater, rubble, woods] = cells;
        let place = |v: f64| ((v + h).floor() as i64).clamp(0, n - 1);
        for (m, v) in
            (meta.as_slice().chunks_exact(3)).zip(values.as_mut_slice().chunks_exact_mut(3))
        {
            if m[2] != 0 {
                continue;
            }
            let i = (place(v[1]) * n + place(v[0])) as usize;
            let mut c = if netted[i] > 0 { 0.5 } else { 1.0 };
            if trench[i] > 0 {
                c *= 0.7;
            } else if base[i] >= WATER {
                // (nothing to hide in)
            } else if crater[i] > 0 {
                c *= 0.85;
            } else if rubble[i] == 0 && woods[i] > 0 && base[i] != ROAD {
                c *= 0.6;
            }
            v[2] *= c;
        }
        values
    }

    /// Holds the map's arrays as TerrainMap has them now (`n` cells
    /// across, `h` from its middle to its edge), whether it has a landform,
    /// the world's trench works by square (`scell` across) and Nav's cells.
    /// Arrays not the map's size: not held.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn hold(
        &mut self,
        n: i64,
        h: f64,
        base: PackedByteArray,
        ford: PackedByteArray,
        trench: PackedByteArray,
        crater: PackedByteArray,
        rubble: PackedByteArray,
        riprap: PackedByteArray,
        woods: PackedByteArray,
        slopes: PackedFloat32Array,
        hilly: bool,
        trenches: VarDictionary,
        scell: f64,
        nav: Gd<NavCells>,
    ) {
        self.release();
        let n = n.max(0) as usize;
        let size = n * n;
        let cells = [base, ford, trench, crater, rubble, riprap, woods];
        if n == 0
            || scell <= 0.0
            || cells.iter().any(|a| a.len() != size)
            || !(slopes.is_empty() || slopes.len() == size)
        {
            return;
        }
        self.n = n;
        self.h = h;
        self.cells = cells;
        self.slopes = slopes;
        self.cell_spans = std::array::from_fn(|k| Span::of(self.cells[k].as_slice()));
        self.slope_span = Span::of(self.slopes.as_slice());
        self.hilly = hilly;
        self.trenches = trenches;
        self.scell = scell;
        self.nav = Some(nav);
        self.held = true;
    }

    /// With the rest held (hold): the ground's heights as TerrainMap has them
    /// now (`dn` samples across, `dres` a metre) and the bridges' decks
    /// (WaterMap.deck; empty: none). Arrays not the map's size: not held.
    #[func]
    fn hold_heights(&mut self, dh: PackedFloat32Array, dn: i64, dres: f64, deck: PackedByteArray) {
        self.lent = true;
        if self.held
            && dn >= 2
            && dh.len() as i64 == dn * dn
            && (deck.is_empty() || deck.len() == self.n * self.n)
        {
            self.heights = dh;
            self.dn = dn;
            self.dres = dres;
            self.deck = deck;
            self.height_span = Span::of(self.heights.as_slice());
            self.deck_span = Span::of(self.deck.as_slice());
        }
    }

    /// Lets go of the arrays (nothing answered till held again).
    #[func]
    fn release(&mut self) {
        self.held = false;
        self.cell_spans = Default::default();
        self.slope_span = Span::default();
        self.height_span = Span::default();
        self.deck_span = Span::default();
        self.cells = Default::default();
        self.slopes = PackedFloat32Array::new();
        self.lent = false;
        self.heights = PackedFloat32Array::new();
        self.deck = PackedByteArray::new();
        self.trenches = VarDictionary::new();
        self.nav = None;
    }

    #[func]
    fn is_held(&self) -> bool {
        self.held
    }

    /// (FL_CHECK_GROUND) Whether the arrays held are still the map's own
    /// (none written since without letting go): the same arrays, in order.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn still_the_maps(
        &self,
        base: PackedByteArray,
        ford: PackedByteArray,
        trench: PackedByteArray,
        crater: PackedByteArray,
        rubble: PackedByteArray,
        riprap: PackedByteArray,
        woods: PackedByteArray,
        slopes: PackedFloat32Array,
    ) -> bool {
        !self.held
            || ([base, ford, trench, crater, rubble, riprap, woods].iter())
                .zip(self.cells.iter())
                .all(|(a, b)| a.as_slice().as_ptr() == b.as_slice().as_ptr())
                && slopes.as_slice().as_ptr() == self.slopes.as_slice().as_ptr()
    }

    /// (for the tests) World.ground_y(p) as the view has it, or infinity
    /// where it leaves it to the scripts.
    #[func]
    fn height_at(&self, p: Vector3) -> f64 {
        self.height(p).unwrap_or(f64::INFINITY)
    }

    /// (for the tests) TerrainMap.speed_mul(p, false) as the view has it,
    /// or -1 with trench at p (or unbound).
    #[func]
    fn foot_mul(&self, p: Vector3) -> f64 {
        match self.look(p, p) {
            Some(l) if !l.trench_near => l.foot_mul,
            _ => -1.0,
        }
    }
}
