use godot::prelude::*;

mod cell_pockets;
mod cluster_costs;
mod corner_weld;
mod formation_ground;
mod ground_view;
mod hull_step;
mod landform_erosion;
mod landform_reserve;
mod landform_rows;
mod man_pose;
mod nav_cells;
mod probe_voxels;
mod route_graph;
mod route_planner;
mod shade_cells;
mod side_intel;
mod side_sight;
mod sight_lines;
mod smoke_set;
mod snapshot;
mod soldier_body;
mod structure_grid;
mod track_pose;
mod unit_grid;

struct FrontlineSimulation;
#[gdextension]
unsafe impl ExtensionLibrary for FrontlineSimulation {
    fn on_stage_deinit(stage: InitStage) {
        if matches!(stage, InitStage::MainLoop | InitStage::Scene) {
            // (while the engine is still there to let them go)
            soldier_body::let_go_of_the_engine();
        }
    }
}

/// How many threads to share a job over. The browser build has only the one.
fn threads() -> usize {
    if cfg!(target_family = "wasm") {
        return 1;
    }
    std::thread::available_parallelism().map_or(1, |n| n.get())
}

#[derive(Clone, Copy)]
struct Contact {
    id: i32,
    team: i32,
    x: f64,
    z: f64,
    factor: f64,
    vehicle: bool,
}

const CELL: f64 = 24.0;
/// the most cells the contacts are filed in: spread wider than that (a plane
/// far off the map), they get bigger cells
const MOST_CELLS: f64 = 65536.0;

/// The contacts filed in square cells over their bounding box, x-major: cell
/// i holds contacts[start[i]..start[i + 1]], so a column's cells in a row of
/// z lie side by side.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct PerceptionSearch {
    base: Base<RefCounted>,
    cell: f64,
    // the first cell, and how many there are each way
    x0: f64,
    z0: f64,
    w: usize,
    h: usize,
    start: Vec<u32>,
    contacts: Vec<Contact>,
    // (rebuild's own, kept for their memory)
    unsorted: Vec<Contact>,
}

/// Convert cell counts to exclusive ends, including a final empty
/// sentinel. Filling backwards turns each end into the cell's start
/// without copying the offsets or reversing the order within a cell.
fn cell_ends(counts: &mut [u32]) {
    let mut end = 0;
    for count in counts {
        end += *count;
        *count = end;
    }
}

impl PerceptionSearch {
    /// Where v falls among `count` cells from `first`: before them all is the
    /// first, past them the last.
    #[inline(always)]
    fn place(&self, v: f64, first: f64, count: usize) -> usize {
        (((v / self.cell).floor() - first).max(0.0) as usize).min(count - 1)
    }
}

#[godot_api]
impl PerceptionSearch {
    /// A complete immutable tick snapshot: IDs, teams and kinds, then x/z/factor.
    /// No Godot objects, physics or gameplay randomness are accessed here.
    #[func]
    fn rebuild(&mut self, meta: PackedInt32Array, values: PackedFloat64Array) -> bool {
        self.contacts.clear();
        self.start.clear();
        self.unsorted.clear();
        let m = meta.as_slice();
        let v = values.as_slice();
        if !m.len().is_multiple_of(3) || v.len() != m.len() {
            return false;
        }
        let (mut lo, mut hi) = ([f64::INFINITY; 2], [f64::NEG_INFINITY; 2]);
        for (m, v) in m.chunks_exact(3).zip(v.chunks_exact(3)) {
            // (one on no side is nobody's enemy: never found)
            if !v.iter().all(|x| x.is_finite()) || v[2] <= 0.0 || m[1] < 0 {
                continue;
            }
            for k in 0..2 {
                lo[k] = lo[k].min(v[k]);
                hi[k] = hi[k].max(v[k]);
            }
            self.unsorted.push(Contact {
                id: m[0],
                team: m[1],
                vehicle: m[2] != 0,
                x: v[0],
                z: v[1],
                factor: v[2],
            });
        }
        if self.unsorted.is_empty() {
            return true;
        }
        self.cell = CELL;
        loop {
            let [x0, z0] = lo.map(|v| (v / self.cell).floor());
            let [x1, z1] = hi.map(|v| (v / self.cell).floor());
            let (w, h) = (x1 - x0 + 1.0, z1 - z0 + 1.0);
            if w * h <= MOST_CELLS {
                (self.x0, self.z0, self.w, self.h) = (x0, z0, w as usize, h as usize);
                break;
            }
            self.cell *= 2.0;
        }
        // a count of each cell, then where each starts, then the contacts
        let at = |s: &Self, c: &Contact| s.place(c.x, s.x0, s.w) * s.h + s.place(c.z, s.z0, s.h);
        self.start.resize(self.w * self.h + 1, 0);
        for k in 0..self.unsorted.len() {
            let i = at(self, &self.unsorted[k]);
            self.start[i] += 1;
        }
        cell_ends(&mut self.start);
        self.contacts.resize(self.unsorted.len(), self.unsorted[0]);
        for &c in self.unsorted.iter().rev() {
            let i = at(self, &c);
            self.start[i] -= 1;
            self.contacts[self.start[i] as usize] = c;
        }
        true
    }

    /// The (up to) seven nearest of the other sides' contacts that `team`
    /// could pick out from (x, z), nearest first, then by id.
    #[func]
    fn nearest(&self, x: f64, z: f64, team: i32, sight: f64) -> PackedInt32Array {
        if self.contacts.is_empty() {
            return PackedInt32Array::new();
        }
        let mut best = [(0.0, 0); 7];
        let mut len = 0;
        let radius = sight.max(85.0);
        let z_from = self.place(z - radius, self.z0, self.h);
        let z_to = self.place(z + radius, self.z0, self.h);
        for cx in self.place(x - radius, self.x0, self.w)..=self.place(x + radius, self.x0, self.w)
        {
            let column = cx * self.h;
            let (a, b) = (
                self.start[column + z_from] as usize,
                self.start[column + z_to + 1] as usize,
            );
            for c in &self.contacts[a..b] {
                if c.team == team {
                    continue;
                }
                let d2 = (c.x - x).powi(2) + (c.z - z).powi(2);
                let range = if c.vehicle { radius } else { sight } * c.factor;
                if d2 > range * range {
                    continue;
                }
                let candidate = (d2, c.id);
                if len == best.len() && candidate >= best[len - 1] {
                    continue;
                }
                let at = best[..len].partition_point(|&other| other < candidate);
                len = (len + 1).min(best.len());
                best.copy_within(at..len - 1, at + 1);
                best[at] = candidate;
            }
        }
        best[..len].iter().map(|&(_, id)| id).collect()
    }
}
