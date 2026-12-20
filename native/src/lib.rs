use godot::prelude::*;
use std::collections::HashMap;

mod formation_ground;
mod route_graph;
mod terrain_ray;
mod visibility;

struct FrontlineSimulation;
#[gdextension]
unsafe impl ExtensionLibrary for FrontlineSimulation {}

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

// Reuse the buckets from the last snapshot without keeping a key for
// every cell ever visited. Only lookup order is observable by gameplay.
struct Grid<T> {
    cells: HashMap<(i32, i32), Vec<T>>,
    spare: Vec<Vec<T>>,
}

impl<T> Default for Grid<T> {
    fn default() -> Self {
        Self {
            cells: HashMap::new(),
            spare: Vec::new(),
        }
    }
}

impl<T> Grid<T> {
    fn clear(&mut self) {
        for (_, mut bucket) in self.cells.drain() {
            bucket.clear();
            self.spare.push(bucket);
        }
    }

    fn push(&mut self, cell: (i32, i32), item: T) {
        self.cells
            .entry(cell)
            .or_insert_with(|| self.spare.pop().unwrap_or_default())
            .push(item);
    }

    fn get(&self, cell: &(i32, i32)) -> Option<&Vec<T>> {
        self.cells.get(cell)
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct PerceptionSearch {
    base: Base<RefCounted>,
    cells: Grid<Contact>,
}

#[godot_api]
impl PerceptionSearch {
    /// A complete immutable tick snapshot: IDs, teams and kinds, then x/z/factor.
    /// No Godot objects, physics or gameplay randomness are accessed here.
    #[func]
    fn rebuild(&mut self, meta: PackedInt32Array, values: PackedFloat64Array) -> bool {
        self.cells.clear();
        let m = meta.as_slice();
        let v = values.as_slice();
        if m.len() % 3 != 0 || v.len() != m.len() {
            return false;
        }
        for (m, v) in m.chunks_exact(3).zip(v.chunks_exact(3)) {
            if !v.iter().all(|x| x.is_finite()) || v[2] <= 0.0 {
                continue;
            }
            let c = Contact {
                id: m[0],
                team: m[1],
                vehicle: m[2] != 0,
                x: v[0],
                z: v[1],
                factor: v[2],
            };
            self.cells.push(
                ((c.x / CELL).floor() as i32, (c.z / CELL).floor() as i32),
                c,
            );
        }
        true
    }

    #[func]
    fn nearest(&self, x: f64, z: f64, team: i32, sight: f64) -> PackedInt32Array {
        let mut best = [(0.0, 0); 7];
        let mut len = 0;
        let radius = sight.max(85.0);
        for cx in ((x - radius) / CELL).floor() as i32..=((x + radius) / CELL).floor() as i32 {
            for cz in ((z - radius) / CELL).floor() as i32..=((z + radius) / CELL).floor() as i32 {
                if let Some(contacts) = self.cells.get(&(cx, cz)) {
                    for c in contacts {
                        if c.team < 0 || c.team == team {
                            continue;
                        }
                        let d2 = (c.x - x).powi(2) + (c.z - z).powi(2);
                        let range = if c.vehicle { radius } else { sight } * c.factor;
                        if d2 > range * range {
                            continue;
                        }
                        let at = best[..len]
                            .partition_point(|&(d, id)| d < d2 || (d == d2 && id < c.id));
                        if at < best.len() {
                            len = (len + 1).min(best.len());
                            best.copy_within(at..len - 1, at + 1);
                            best[at] = (d2, c.id);
                        }
                    }
                }
            }
        }
        best[..len].iter().map(|&(_, id)| id).collect()
    }
}
