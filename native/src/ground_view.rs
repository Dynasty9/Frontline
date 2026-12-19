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
    /// the map has a landform (Soldier._ground asks the ground every tick)
    hilly: bool,
    /// (hold_heights) TerrainMap.dh, `dn` across and `dres` a metre, and
    /// WaterMap.deck (empty: no water); no heights, not held
    heights: PackedFloat32Array,
    dn: i64,
    dres: f64,
    deck: PackedByteArray,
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

/// TerrainMap's heights, two samples a metre, as TerrainMap.deform_at reads
/// them (`dn` across, `h` metres from the map's middle to its edge).
struct Heights<'a> {
    dh: &'a [f32],
    dn: i64,
    h: f64,
    dres: f64,
}

impl Heights<'_> {
    /// TerrainMap.deform_at, sum for sum (GDScript's floats are doubles).
    #[inline(always)]
    fn at(&self, p: Vector3) -> f64 {
        let fx = (f64::from(p.x) + self.h) * self.dres - 0.5;
        let fz = (f64::from(p.z) + self.h) * self.dres - 0.5;
        let x0 = (fx.floor() as i64).clamp(0, self.dn - 2);
        let z0 = (fz.floor() as i64).clamp(0, self.dn - 2);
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

    /// World.ground_y(p), where it's the open ground's height: None on a
    /// bridge's deck or by trench works (the scripts decide those), or with
    /// no heights held.
    pub(crate) fn height(&self, p: Vector3) -> Option<f64> {
        if !self.held || self.heights.is_empty() || self.trench_works(p) {
            return None;
        }
        let deck = self.deck.as_slice();
        if !deck.is_empty() && deck[self.idx(p)] == 1 {
            return None;
        }
        Some(
            Heights {
                dh: self.heights.as_slice(),
                dn: self.dn,
                h: self.h,
                dres: self.dres,
            }
            .at(p),
        )
    }

    /// Nav's cells, while held.
    pub(crate) fn nav(&self) -> Option<Gd<NavCells>> {
        if self.held {
            self.nav.clone()
        } else {
            None
        }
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
            &self.cells[0],
            &self.cells[1],
            &self.cells[2],
            &self.cells[3],
            &self.cells[4],
            &self.cells[5],
            &self.cells[6],
        ]
        .map(|x| x.as_slice());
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
        let slopes = self.slopes.as_slice();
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

    /// Where the line from `a` to `b` goes into the ground, and which way the
    /// ground faces there (TerrainMap.ray_ground's walk, a metre at a time,
    /// then halved in on): [place, normal], or nothing if it never does. The
    /// ground in a trench is the world's to say (World.ground_y), so it is
    /// asked there. Arrays not the map's size: nothing.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn line_hits(
        a: Vector3,
        b: Vector3,
        dh: PackedFloat32Array,
        dn: i64,
        dres: f64,
        trench: PackedByteArray,
        n: i64,
        h: f64,
        mut world: Option<Gd<Object>>,
    ) -> PackedVector3Array {
        let mut out = PackedVector3Array::new();
        let trench = trench.as_slice();
        if dn < 2 || n < 1 || dh.len() as i64 != dn * dn || trench.len() as i64 != n * n {
            return out;
        }
        let ground = Heights {
            dh: dh.as_slice(),
            dn,
            h,
            dres,
        };
        let cell = |v: f32| ((f64::from(v) + h).floor() as i64).clamp(0, n - 1);
        // (TerrainMap._ray_height)
        let mut height = |p: Vector3| {
            if trench[(cell(p.z) * n + cell(p.x)) as usize] > 0 {
                (world.as_mut())
                    .and_then(|w| w.call("ground_y", &[p.to_variant()]).try_to::<f64>().ok())
                    .unwrap_or_else(|| ground.at(p))
            } else {
                ground.at(p)
            }
        };
        let to = b - a;
        let count = (f64::from((to.x * to.x + to.z * to.z).sqrt()).ceil() as i64).max(1);
        let mut previous = 0.0;
        for i in 1..=count {
            let t = i as f64 / count as f64;
            let p = along(a, b, t);
            if f64::from(p.x.abs()) <= h && f64::from(p.z.abs()) <= h && f64::from(p.y) < height(p)
            {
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
        if self.held
            && dn >= 2
            && dh.len() as i64 == dn * dn
            && (deck.is_empty() || deck.len() == self.n * self.n)
        {
            self.heights = dh;
            self.dn = dn;
            self.dres = dres;
            self.deck = deck;
        }
    }

    /// Lets go of the arrays (nothing answered till held again).
    #[func]
    fn release(&mut self) {
        self.held = false;
        self.cells = Default::default();
        self.slopes = PackedFloat32Array::new();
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

    /// The same for what hold_heights was given.
    #[func]
    fn still_the_heights(&self, dh: PackedFloat32Array, deck: PackedByteArray) -> bool {
        self.heights.is_empty()
            || dh.as_slice().as_ptr() == self.heights.as_slice().as_ptr()
                && (deck.is_empty() && self.deck.is_empty()
                    || deck.as_slice().as_ptr() == self.deck.as_slice().as_ptr())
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
