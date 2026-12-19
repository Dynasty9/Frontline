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

    /// Lets go of the arrays (nothing answered till held again).
    #[func]
    fn release(&mut self) {
        self.held = false;
        self.cells = Default::default();
        self.slopes = PackedFloat32Array::new();
        self.trenches = VarDictionary::new();
        self.nav = None;
    }

    /// TerrainMap.conceal_contacts over the map's arrays (`n` cells across,
    /// `h` from its middle to its edge): `values` with each man's factor
    /// multiplied by how well the ground he stands on hides him. The arrays
    /// are only read, and let go of on return.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn conceal(
        meta: PackedInt32Array,
        mut values: PackedFloat64Array,
        n: i64,
        h: f64,
        base: PackedByteArray,
        netted: PackedByteArray,
        trench: PackedByteArray,
        crater: PackedByteArray,
        rubble: PackedByteArray,
        woods: PackedByteArray,
    ) -> PackedFloat64Array {
        let size = (n.max(0) * n.max(0)) as usize;
        let cells = [&base, &netted, &trench, &crater, &rubble, &woods];
        if n <= 0 || meta.len() != values.len() || cells.iter().any(|a| a.len() != size) {
            godot_error!("GroundView.conceal: arrays that don't agree");
            return values;
        }
        let [base, netted, trench, crater, rubble, woods] = cells.map(|a| a.as_slice());
        let cell = |v: f64| ((v + h).floor() as i64).clamp(0, n - 1);
        for (m, v) in meta
            .as_slice()
            .chunks_exact(3)
            .zip(values.as_mut_slice().chunks_exact_mut(3))
        {
            if m[2] != 0 {
                continue; // (a vehicle)
            }
            let i = (cell(v[1]) * n + cell(v[0])) as usize;
            let net = if netted[i] > 0 { 0.5 } else { 1.0 };
            let c = if trench[i] > 0 {
                0.7 * net
            } else if base[i] >= WATER {
                net
            } else if crater[i] > 0 {
                0.85 * net
            } else if rubble[i] == 0 && woods[i] > 0 && base[i] != ROAD {
                0.6 * net
            } else {
                net
            };
            v[2] *= c;
        }
        values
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
