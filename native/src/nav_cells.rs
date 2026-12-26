use godot::prelude::*;

/// What Nav.can_step looks up of each 1 m cell, kept beside Nav's own
/// arrays: whether men, wheels and tracks find it blocked (Nav.ikind, vkind
/// and tkind are SOLID there) and whether the ground under it is water or
/// shallows (TerrainMap.base). Nav sets it whenever it works a cell out
/// (Nav._recompute, and all of them at once after recompute_all), so it is
/// what Nav has, cell for cell.
///
/// `step` answers the common cases by itself: a short step over open dry
/// ground, and any other whose line keeps to open dry cells, or (a vehicle's)
/// runs into a blocked one. The rest (water on the line, a man up against a
/// wall) it leaves to the scripts, which decide it as before. So the answer
/// is always the one Nav.can_step gives.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NavCells {
    base: Base<RefCounted>,
    n: usize,
    h: f64,
    cells: Vec<u8>, // a cell's flags, below
    /// Nav.ikind, cell for cell (the walking step reads it: Nav.kind_at)
    ik: Vec<u8>,
}

const INF_SOLID: u8 = 1;
const VEH_SOLID: u8 = 2;
const TRACK_SOLID: u8 = 4;
const WET: u8 = 8;
// (for `line`: a cell not FREE to men, wheels or tracks, and one a fire heats)
const INF_UNFREE: u8 = 16;
const VEH_UNFREE: u8 = 32;
const TRACK_UNFREE: u8 = 64;
const HOT: u8 = 128;

const FREE: u8 = 0; // (Nav.FREE)
const SOLID: u8 = 3; // (Nav.SOLID)
const WATER: u8 = 7; // (TerrainMap.WATER and SHALLOW)
const SHALLOW: u8 = 8;

/// step's answers.
pub(crate) const BLOCKED: i32 = 0;
pub(crate) const CLEAR: i32 = 1;
pub(crate) const ASK_SCRIPTS: i32 = 2;

/// The most cells across a step whose whole box is looked at first (a man's
/// step is a cell or two). A longer one, a vehicle's look ahead say, is walked.
const MOST: usize = 6;

fn flags(ik: u8, vk: u8, tk: u8, base: u8, hot: bool) -> u8 {
    let mut f = 0;
    if ik != FREE {
        f |= INF_UNFREE;
    }
    if vk != FREE {
        f |= VEH_UNFREE;
    }
    if tk != FREE {
        f |= TRACK_UNFREE;
    }
    if hot {
        f |= HOT;
    }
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

/// Nav.cell_of's column or row of x, on a map `n` cells across.
#[inline(always)]
fn cell(x: f64, n: usize, h: f64) -> usize {
    ((x + h).floor() as i64).clamp(0, n as i64 - 1) as usize
}

/// A cell's flags told apart from anywhere else that keeps them (RoutePlanner).
pub(crate) fn cell_flags(ik: u8, vk: u8, tk: u8, base: u8, hot: bool) -> u8 {
    flags(ik, vk, tk, base, hot)
}

pub(crate) fn is_hot(f: u8) -> bool {
    f & HOT != 0
}

/// The walk of `NavCells::line` over any table of cells' flags.
#[allow(clippy::too_many_arguments)]
pub(crate) fn line_on(
    cells: &[u8],
    n: usize,
    h: f64,
    a: Vector3,
    b: Vector3,
    vehicle: bool,
    tracks: bool,
    mind_fire: bool,
) -> i32 {
    let unfree = if tracks {
        TRACK_UNFREE
    } else if vehicle {
        VEH_UNFREE
    } else {
        INF_UNFREE
    };
    let d = (b.x - a.x, b.y - a.y, b.z - a.z);
    let length: f32 = (d.0 * d.0 + d.1 * d.1 + d.2 * d.2).sqrt();
    let steps = (length as f64 / 0.5) as i64 + 1;
    let (mut px, mut pz) = (cell(a.x as f64, n, h), cell(a.z as f64, n, h));
    let (mut ppx, mut ppz) = (a.x, a.z);
    let mut wet = false;
    for s in 1..=steps {
        let (x, z) = if s == steps {
            (b.x, b.z)
        } else {
            let t = (s as f64 / steps as f64) as f32;
            (a.x + d.0 * t, a.z + d.2 * t)
        };
        let (cx, cz) = (cell(x as f64, n, h), cell(z as f64, n, h));
        if cx != px && cz != pz {
            let side = corner_side(h, (ppx, ppz), (x, z), (px, pz), (cx, cz));
            if side != 1 && cells[pz * n + cx] & unfree != 0 {
                return BLOCKED;
            }
            if side != 0 && cells[cz * n + px] & unfree != 0 {
                return BLOCKED;
            }
        }
        if s == steps {
            break;
        }
        px = cx;
        pz = cz;
        ppx = x;
        ppz = z;
        let f = cells[cz * n + cx];
        if f & unfree != 0 || (mind_fire && f & HOT != 0) {
            return BLOCKED;
        }
        if f & WET != 0 {
            wet = true;
        }
    }
    if wet {
        ASK_SCRIPTS
    } else {
        CLEAR
    }
}

/// Nav._corner_side: which side cell the line from p0 (in cell a) to p1
/// (in its diagonal neighbour b) crosses the corner through.
fn corner_side(
    h: f64,
    p0: (f32, f32),
    p1: (f32, f32),
    a: (usize, usize),
    b: (usize, usize),
) -> i32 {
    let tx = (a.0.max(b.0) as f64 - h - p0.0 as f64) / (p1.0 as f64 - p0.0 as f64);
    let tz = (a.1.max(b.1) as f64 - h - p0.1 as f64) / (p1.1 as f64 - p0.1 as f64);
    if (tx - tz).abs() < 0.0001 {
        2
    } else if tx < tz {
        0
    } else {
        1
    }
}

impl NavCells {
    /// Nav.cell_of's column or row of x.
    #[inline(always)]
    fn cell(&self, x: f64) -> usize {
        cell(x, self.n, self.h)
    }

    /// Whether the table is set (empty: everything goes to the scripts).
    pub(crate) fn ready(&self) -> bool {
        self.n > 0
    }

    /// Nav._sweep(a, b, vehicle, tracks), walked the same way, half a metre at
    /// a time with the same sums in the same precision (the points single, as
    /// Vector3 is; the rest double, as GDScript's floats are). ASK_SCRIPTS as
    /// soon as it comes to a wet cell, or a man to a blocked one: how deep the
    /// water is, and how near a wall he may stand, are the scripts' to say.
    fn sweep(&self, a: Vector3, b: Vector3, vehicle: bool, shut: u8) -> i32 {
        let n = self.n;
        let (dx, dz) = (b.x - a.x, b.z - a.z);
        let length = (dx * dx + dz * dz).sqrt();
        let steps = ((length as f64 * 2.0).ceil() as i64).max(1);
        let (mut px, mut pz) = (self.cell(a.x as f64), self.cell(a.z as f64));
        let (mut ppx, mut ppz) = (a.x, a.z);
        for s in 1..=steps {
            let t = (s as f64 / steps as f64) as f32;
            let (x, z) = (a.x + dx * t, a.z + dz * t);
            let (cx, cz) = (self.cell(x as f64), self.cell(z as f64));
            let f = self.cells[cz * n + cx];
            if f & WET != 0 {
                return ASK_SCRIPTS;
            }
            if f & shut != 0 {
                return if vehicle { BLOCKED } else { ASK_SCRIPTS };
            }
            if cx != px && cz != pz {
                let (side_x, side_z) = (self.cells[pz * n + cx], self.cells[cz * n + px]);
                if !vehicle {
                    // (the scripts ask about the point he crosses at, which is
                    // in one of the two: both open and dry, and it's clear)
                    if (side_x | side_z) & (shut | WET) != 0 {
                        return ASK_SCRIPTS;
                    }
                } else if (side_x | side_z) & shut != 0 {
                    let side = corner_side(self.h, (ppx, ppz), (x, z), (px, pz), (cx, cz));
                    if (side != 1 && side_x & shut != 0) || (side != 0 && side_z & shut != 0) {
                        return BLOCKED;
                    }
                }
            }
            (px, pz, ppx, ppz) = (cx, cz, x, z);
        }
        CLEAR
    }

    /// Whether Nav.vkind_at(p, tracks) is SOLID (the table set).
    pub(crate) fn shut_to_vehicles(&self, p: Vector3, tracks: bool) -> bool {
        let f = self.cells[self.cell(f64::from(p.z)) * self.n + self.cell(f64::from(p.x))];
        f & if tracks { TRACK_SOLID } else { VEH_SOLID } != 0
    }

    /// Nav.kind_at(p) (the table set).
    pub(crate) fn kind_at(&self, p: Vector3) -> u8 {
        self.ik[self.cell(p.z as f64) * self.n + self.cell(p.x as f64)]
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
        heat: PackedByteArray,
    ) {
        let n = n.max(0) as usize;
        let size = n * n;
        self.n = 0;
        self.cells.clear();
        self.ik.clear();
        if ikind.len() != size
            || vkind.len() != size
            || tkind.len() != size
            || !(base.is_empty() || base.len() == size)
            || !(heat.is_empty() || heat.len() == size)
        {
            return; // (left empty: every step goes to the scripts)
        }
        let (ik, vk, tk, base, heat) = (
            ikind.as_slice(),
            vkind.as_slice(),
            tkind.as_slice(),
            base.as_slice(),
            heat.as_slice(),
        );
        self.cells = (0..size)
            .map(|i| {
                flags(
                    ik[i],
                    vk[i],
                    tk[i],
                    if base.is_empty() { 0 } else { base[i] },
                    !heat.is_empty() && heat[i] > 0,
                )
            })
            .collect();
        self.ik = ik.to_vec();
        self.n = n;
        self.h = h;
    }

    /// One cell, as Nav._recompute has just worked it out (`base` the
    /// ground's kind there, or -1 with no ground; `hot`: a fire heats it).
    #[func]
    fn set_cell(&mut self, idx: i64, ik: i64, vk: i64, tk: i64, base: i64, hot: bool) {
        if idx >= 0 && (idx as usize) < self.cells.len() {
            self.cells[idx as usize] = flags(ik as u8, vk as u8, tk as u8, base.max(0) as u8, hot);
            self.ik[idx as usize] = ik as u8;
        }
    }

    /// Nav.can_step(a, b, vehicle, tracks) where that is plain: BLOCKED (0)
    /// for a step off the map, CLEAR (1) when every cell a short step's line
    /// can touch (the box round it, a little wider) is open to the mover and
    /// dry: every point and corner can_step checks lies in that box, and on
    /// open dry ground each of its checks passes. Otherwise the line itself is
    /// walked (`sweep`), which may still be the scripts' to answer (2).
    #[func]
    pub(crate) fn step(&self, a: Vector3, b: Vector3, vehicle: bool, tracks: bool) -> i32 {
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
        let shut = if !vehicle {
            INF_SOLID
        } else if tracks {
            TRACK_SOLID
        } else {
            VEH_SOLID
        };
        let open = x1 - x0 < MOST
            && z1 - z0 < MOST
            && (z0..=z1).all(|z| {
                let row = &self.cells[z * self.n + x0..=z * self.n + x1];
                row.iter().all(|&f| f & (shut | WET) == 0)
            });
        if open {
            CLEAR
        } else {
            self.sweep(a, b, vehicle, shut)
        }
    }

    /// Nav._line_free(a, b, vehicle, tracks) where the scripts need not be
    /// asked: walked the same way, half a metre at a time and the same
    /// sums in the same precision (the points in single precision, as
    /// Vector3 is; the rest in double, as GDScript's floats are). BLOCKED
    /// (0) where a cell on the line, or a side cell at a corner it crosses,
    /// isn't FREE to the mover, or (`mind_fire`) a fire heats one; CLEAR (1)
    /// where none is and none is wet; otherwise ASK_SCRIPTS (2), as only the
    /// scripts know how deep the water is there. (A trench the line keeps
    /// to is the scripts' to check: they don't ask then.)
    #[func]
    fn line(&self, a: Vector3, b: Vector3, vehicle: bool, tracks: bool, mind_fire: bool) -> i32 {
        if self.n == 0 {
            return ASK_SCRIPTS;
        }
        line_on(
            &self.cells,
            self.n,
            self.h,
            a,
            b,
            vehicle,
            tracks,
            mind_fire,
        )
    }

    /// Which cells of the square round `c` a man could be placed on in a squad
    /// put down there: within `radius` of it, ground he can stand on, and a
    /// straight walk from it (Nav.walkable and _line_free of each cell's
    /// middle). The square is the cells up to `radius` (rounded up) either way,
    /// cut off at the map's edge, row by row: BLOCKED, CLEAR, or ASK_SCRIPTS
    /// where there is water to weigh. Empty with no table.
    #[func]
    fn places_round(&self, c: Vector3, radius: f64) -> PackedByteArray {
        if self.n == 0 {
            return PackedByteArray::new();
        }
        let n = self.n;
        let reach = radius.ceil().max(0.0) as usize;
        let (cx, cz) = (self.cell(c.x as f64), self.cell(c.z as f64));
        let (x0, x1) = (cx.saturating_sub(reach), (cx + reach).min(n - 1));
        let (z0, z1) = (cz.saturating_sub(reach), (cz + reach).min(n - 1));
        // (a man in a fire already may walk through it: that's the way out)
        let mind_fire = self.cells[cz * n + cx] & HOT == 0;
        let mut out = Vec::with_capacity((x1 - x0 + 1) * (z1 - z0 + 1));
        for z in z0..=z1 {
            for x in x0..=x1 {
                let q = Vector3::new(
                    (x as f64 - self.h + 0.5) as f32,
                    0.0,
                    (z as f64 - self.h + 0.5) as f32,
                );
                let (dx, dz) = (q.x - c.x, q.z - c.z);
                let f = self.cells[z * n + x];
                let answer = if (dx * dx + dz * dz) as f64 > radius * radius || f & INF_SOLID != 0 {
                    BLOCKED
                } else {
                    match self.line(c, q, false, false, mind_fire) {
                        CLEAR if f & WET != 0 => ASK_SCRIPTS,
                        plain => plain,
                    }
                };
                out.push(answer as u8);
            }
        }
        PackedByteArray::from(out)
    }
}
