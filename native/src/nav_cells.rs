use godot::prelude::*;

/// What Nav.can_step looks up of each 1 m cell, kept beside Nav's own
/// arrays: whether men, wheels and tracks find it blocked (Nav.ikind, vkind
/// and tkind are SOLID there) and whether the ground under it is water or
/// shallows (TerrainMap.base). Nav sets it whenever it works a cell out
/// (Nav._recompute, and all of them at once after recompute_all), so it is
/// what Nav has, cell for cell.
///
/// `step` answers the common case, a short step over open dry ground, by
/// itself; anything else (a blocked or wet cell anywhere near the step, a
/// long step) it leaves to the scripts, which decide it as before. So the
/// answer is always the one Nav.can_step gives.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NavCells {
    base: Base<RefCounted>,
    n: usize,
    h: f64,
    cells: Vec<u8>, // a cell's flags, below
}

const INF_SOLID: u8 = 1;
const VEH_SOLID: u8 = 2;
const TRACK_SOLID: u8 = 4;
const WET: u8 = 8;

const SOLID: u8 = 3; // (Nav.SOLID)
const WATER: u8 = 7; // (TerrainMap.WATER and SHALLOW)
const SHALLOW: u8 = 8;

/// step's answers.
const BLOCKED: i32 = 0;
const CLEAR: i32 = 1;
const ASK_SCRIPTS: i32 = 2;

/// The most cells across a step step looks at itself (a man's step is a
/// cell or two; a vehicle's look ahead can be longer, and goes to the scripts).
const MOST: usize = 6;

fn flags(ik: u8, vk: u8, tk: u8, base: u8) -> u8 {
    let mut f = 0;
    if ik == SOLID {
        f |= INF_SOLID;
    }
    if vk == SOLID {
        f |= VEH_SOLID;
    }
    if tk == SOLID {
        f |= TRACK_SOLID;
    }
    if base == WATER || base == SHALLOW {
        f |= WET;
    }
    f
}

impl NavCells {
    /// Nav.cell_of's column or row of x.
    #[inline(always)]
    fn cell(&self, x: f64) -> usize {
        ((x + self.h).floor() as i64).clamp(0, self.n as i64 - 1) as usize
    }
}

#[godot_api]
impl NavCells {
    /// Every cell, from Nav's three arrays and the ground's kinds (`base`
    /// empty: no ground, so nothing is wet), `n` cells across a map `h` from
    /// its middle to its edge.
    #[func]
    fn reset(
        &mut self,
        n: i64,
        h: f64,
        ikind: PackedByteArray,
        vkind: PackedByteArray,
        tkind: PackedByteArray,
        base: PackedByteArray,
    ) {
        let n = n.max(0) as usize;
        let size = n * n;
        self.n = 0;
        self.cells.clear();
        if ikind.len() != size
            || vkind.len() != size
            || tkind.len() != size
            || !(base.is_empty() || base.len() == size)
        {
            return; // (left empty: every step goes to the scripts)
        }
        let (ik, vk, tk, base) = (
            ikind.as_slice(),
            vkind.as_slice(),
            tkind.as_slice(),
            base.as_slice(),
        );
        self.cells = (0..size)
            .map(|i| {
                flags(
                    ik[i],
                    vk[i],
                    tk[i],
                    if base.is_empty() { 0 } else { base[i] },
                )
            })
            .collect();
        self.n = n;
        self.h = h;
    }

    /// One cell, as Nav._recompute has just worked it out (`base` the
    /// ground's kind there, or -1 with no ground).
    #[func]
    fn set_cell(&mut self, idx: i64, ik: i64, vk: i64, tk: i64, base: i64) {
        if idx >= 0 && (idx as usize) < self.cells.len() {
            self.cells[idx as usize] = flags(ik as u8, vk as u8, tk as u8, base.max(0) as u8);
        }
    }

    /// Nav.can_step(a, b, vehicle, tracks) where that is plain: BLOCKED (0)
    /// for a step off the map, CLEAR (1) when every cell the step's line can
    /// touch (the box round it, a little wider) is open to the mover and dry,
    /// otherwise ASK_SCRIPTS (2). Every point and corner can_step checks lies
    /// in that box, and on open dry ground each of its checks passes.
    #[func]
    fn step(&self, a: Vector3, b: Vector3, vehicle: bool, tracks: bool) -> i32 {
        if (b.x as f64).abs() >= self.h || (b.z as f64).abs() >= self.h {
            return BLOCKED;
        }
        if self.n == 0 {
            return ASK_SCRIPTS;
        }
        const WIDER: f64 = 0.01;
        let (ax, az, bx, bz) = (a.x as f64, a.z as f64, b.x as f64, b.z as f64);
        let (x0, x1) = (self.cell(ax.min(bx) - WIDER), self.cell(ax.max(bx) + WIDER));
        let (z0, z1) = (self.cell(az.min(bz) - WIDER), self.cell(az.max(bz) + WIDER));
        if x1 - x0 >= MOST || z1 - z0 >= MOST {
            return ASK_SCRIPTS;
        }
        let shut = WET
            | if !vehicle {
                INF_SOLID
            } else if tracks {
                TRACK_SOLID
            } else {
                VEH_SOLID
            };
        for z in z0..=z1 {
            let row = &self.cells[z * self.n + x0..=z * self.n + x1];
            if row.iter().any(|&f| f & shut != 0) {
                return ASK_SCRIPTS;
            }
        }
        CLEAR
    }
}
